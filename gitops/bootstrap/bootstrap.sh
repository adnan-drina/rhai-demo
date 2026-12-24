#!/usr/bin/env bash
# Install OpenShift GitOps and configure its default Argo CD instance. See README.md.
# Usage: ./gitops/bootstrap/bootstrap.sh --environment rhdp-aws [--plan | --approve-install-plan <CSV name>]
#   --plan                  Show what would change. Writes nothing.
#   --approve-install-plan  Approve the pending InstallPlan, only if it installs exactly this build and Git pins the same one.
#
# Side effects: creates the Operator’s namespace, OperatorGroup and Subscription, then sets two fields on the default
# Argo CD instance, creates the rhai-demo AppProject and adds gitops-plugin to the web console’s enabled plugins. Never deletes, forces or adopts anything.
# Reruns are safe and continue an interrupted run. Exit codes: 0 ready, 1 failed, 2 waiting for a person or a rerun.
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

usage() { echo "Usage: ${0##*/} --environment <name> [--plan | --approve-install-plan <CSV name>]"; }
environment="" plan_only="" approve=""
while (($#)); do
    case "$1" in
        --environment) environment=${2:-}; shift ;;
        --approve-install-plan) approve=${2:-}; [[ -n $approve ]] || { usage >&2; finished=true; exit 1; }; shift ;;
        --plan) plan_only=true ;;
        -h | --help) usage; finished=true; exit 0 ;;
        *) usage >&2; finished=true; exit 1 ;;
    esac
    shift $(($# > 0 ? 1 : 0))
done
if [[ -z $environment || (-n $plan_only && -n $approve) ]]; then usage >&2; finished=true; exit 1; fi

# apply <rendered file>: server-side, so a field that another manager owns stops the run instead of being overwritten.
apply() {
    guard
    oc --request-timeout=30s apply --server-side --field-manager="$MARKER" -f - <"$1" >/dev/null 2>"$work/error" && return
    if grep -qi conflict "$work/error"; then
        stop FAIL "Another manager owns a field that bootstrap sets" "Find that writer with: oc get <resource> -o yaml --show-managed-fields. Bootstrap never forces a change."
    fi
    stop FAIL "The cluster rejected the ${2} resources" "Check permissions and the API, then rerun."
}

echo "OpenShift GitOps bootstrap · $environment${plan_only:+ · plan only}"
guard

# ---- Git: the manifests must match the approved target. ----
render "$bootstrap/manifests/operator" >"$work/operator" && render "$bootstrap/manifests/instance" >"$work/instance" ||
    stop FAIL "The bootstrap manifests did not render" "Run: oc kustomize gitops/bootstrap/manifests/operator"
IFS=$'\t' read -r channel pin approval < <(jq -r 'select(.kind == "Subscription") | [.spec.channel, .spec.startingCSV, .spec.installPlanApproval] | @tsv' "$work/operator")
IFS=$'\t' read -r version approved_channel < <(ruby -ryaml -e 'p = YAML.safe_load(File.read(ARGV[0]))["products"]["openshift-gitops"]; puts [p["version"], p["channel"]].join("\t")' "$root/versions.yaml")
if [[ $channel != "$approved_channel" || $pin != "$PACKAGE.v$version".* || $approval != Manual ]]; then
    stop FAIL "The Subscription in Git does not match versions.yaml with Manual approval" "Align them under ADR 0015."
fi
if [[ -n $approve && $approve != "$pin" ]]; then
    stop FAIL "Git pins $pin, not the build you approved" "Approve the pinned build, or change the pin first."
fi

# ---- Environment: only findings that affect bootstrap stop it. ----
code=0
"$root/deployment/scripts/preflight.sh" --environment "$environment" --for-bootstrap >"$work/preflight" 2>&1 || code=$?
if ((code)); then
    cat "$work/preflight"
    if ((code == 2)); then stop PENDING "Preflight has open findings for GitOps bootstrap" "Resolve the findings above, then rerun."; fi
    stop FAIL "Preflight blocks GitOps bootstrap" "Resolve the findings above, then rerun."
fi
report PASS "Preflight found nothing that blocks bootstrap"

# ---- Ownership: continue only with an absent installation or our own. ----
compare <"$work/operator" >"$work/compared" && compare <"$work/instance" >>"$work/compared" && judge <"$work/compared" >"$work/states" ||
    stop FAIL "Existing GitOps resources could not be read" "Resolve access, then rerun."
subscription=$(grep ' Subscription ' "$work/states")
while read -r state kind name; do
    [[ $state == foreign ]] || continue
    # The Operator creates the default instance after our Subscription, without our label. Another installation ID means another owner.
    if [[ $kind == ArgoCD && $subscription =~ ^(current|drifted) &&
        -z $(jq -r 'select(.want.kind == "ArgoCD") | .live.spec.installationID // ""' "$work/compared") ]]; then
        continue
    fi
    report FAIL "$kind $name exists, but this bootstrap did not create it" "Identify its owner and agree a handoff. Bootstrap adopts nothing."
done <"$work/states"
((failed == 0)) || finish

if [[ -n $plan_only ]]; then
    while read -r state kind name; do
        case "$state" in
            absent) if [[ $kind == ArgoCD ]]; then report INFO "Would configure ArgoCD $name after the Operator creates it"; else report INFO "Would create $kind $name"; fi ;;
            current) report INFO "Unchanged: $kind $name" ;;
            foreign) report INFO "Would configure $kind $name, which the Operator created" ;;
            *) report INFO "Would update $kind $name to match Git" ;;
        esac
    done <"$work/states"
    [[ $(plugin_state) == enabled ]] || report INFO "Would enable the console plugin $PLUGIN"
    report INFO "An InstallPlan for $pin needs approval if that build is not installed yet"
    finish
fi

# ---- Operator: install or continue. OLM waits for an approved InstallPlan. ----
apply "$work/operator" Operator
report PASS "The Operator’s Subscription matches Git"

operator_ready() {
    local installed phase plans plan offered
    installed=$(read_resource Subscription.v1alpha1.operators.coreos.com "$PACKAGE" "$OPERATOR_NS" | jq -r '.status.installedCSV // ""') || return 1
    phase=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$pin" "$OPERATOR_NS" | jq -r '.status.phase // ""') || return 1
    if [[ $installed == "$pin" && $phase == Succeeded ]]; then return 0; fi
    last="installed build: ${installed:-none}, pinned build: ${phase:-not present}"
    [[ $phase != Failed ]] || stop FAIL "$pin failed to install" "Inspect: oc describe csv $pin -n $OPERATOR_NS"
    plans=$(read_list InstallPlan.v1alpha1.operators.coreos.com "$OPERATOR_NS") || return 1
    plan=$(jq -r --arg pin "$pin" '[.items[] | select(.spec.approved | not) | select(.spec.clusterServiceVersionNames | index($pin))][0]
        | if . == null then "" elif .spec.clusterServiceVersionNames == [$pin] then .metadata.name else "mixed" end' <<<"$plans")
    [[ $plan != mixed ]] || stop FAIL "The InstallPlan for $pin also changes other Operators" "Review it. Bootstrap approves only a plan for its own build."
    if [[ -z $plan ]]; then
        offered=$(jq -r '[.items[] | select(.spec.approved | not) | .spec.clusterServiceVersionNames[]] | unique | join(", ")' <<<"$plans")
        [[ -z $offered ]] || last="$last, OLM offers: $offered"
        return 1
    fi
    if [[ -z $approve ]]; then
        stop PENDING "InstallPlan $plan waits for approval to install $pin" \
            "Review it, then rerun with: --approve-install-plan $pin"
    fi
    guard
    oc --request-timeout=15s patch installplan "$plan" -n "$OPERATOR_NS" --type merge -p '{"spec":{"approved":true}}' >/dev/null 2>"$work/error" ||
        stop FAIL "InstallPlan $plan could not be approved" "Check permissions, then rerun."
    report PASS "Approved InstallPlan $plan for $pin"
    return 1
}
last=""
wait_for operator_ready || stop FAIL "The Operator was not ready in time ($last)" "Check that the catalog offers the pinned build. Inspect: oc describe subscription $PACKAGE -n $OPERATOR_NS"
report PASS "$pin is installed"

# ---- Instance: the Operator creates it, then bootstrap sets its own fields. ----
wait_for instance_available || stop FAIL "The default Argo CD instance is $(instance_phase || echo unreadable)" "Inspect: oc describe argocd -n $INSTANCE_NS"
apply "$work/instance" "Argo CD"
report PASS "The Argo CD instance and AppProject match Git"

# ---- Console: append our plugin only. Other Operators keep their own entries in the same list. ----
wait_for plugin_offered || stop FAIL "The Operator did not provide the console plugin $PLUGIN" "Inspect: oc get pods -n $OPERATOR_NS"
if [[ $(plugin_state) == disabled ]]; then
    guard
    oc --request-timeout=15s patch consoles.operator.openshift.io cluster --type=json \
        -p '[{"op": "add", "path": "/spec/plugins/-", "value": "'"$PLUGIN"'"}]' >/dev/null 2>"$work/error" ||
        stop FAIL "The console plugin $PLUGIN could not be enabled" "Check permissions and spec.plugins of the console Operator, then rerun."
fi
report PASS "The console plugin $PLUGIN is enabled"

# Validation can report 2 while pods restart with the new settings. A failure does not improve by waiting.
validated() {
    code=0
    "$bootstrap/validate.sh" >"$work/validation" 2>&1 || code=$?
    ((code != 2))
}
wait_for validated || true
cat "$work/validation"
finished=true
exit "$code"
