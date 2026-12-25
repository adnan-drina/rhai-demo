#!/usr/bin/env bash
# Install OpenShift GitOps and configure its default Argo CD instance. deploy.sh calls it. See deployment/bootstrap/README.md.
# Arguments: --environment rhdp-aws [--plan | --approve-install-plan <CSV name>]
#   --plan                  Show what would change. Writes nothing.
#   --approve-install-plan  Approve the pending InstallPlan, only if it installs exactly this build and Git pins the same one.
#
# Side effects: creates the Operator’s namespace, OperatorGroup and Subscription, then sets two fields on the default
# Argo CD instance, creates the rhai-demo AppProject and adds gitops-plugin to the web console’s enabled plugins. Never deletes, forces or adopts anything.
# Reruns are safe and continue an interrupted run. Exit codes: 0 ready, 1 failed, 2 waiting for a person or a rerun.
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/bootstrap.sh"
begin

environment="" plan_only="" approve=""
while (($#)); do
    case "$1" in
        --environment) environment=${2:-}; shift ;;
        --approve-install-plan) approve=${2:-}; [[ -n $approve ]] || bad_usage; shift ;;
        --plan) plan_only=true ;;
        *) bad_usage ;;
    esac
    shift $(($# > 0 ? 1 : 0))
done
if [[ -z $environment || (-n $plan_only && -n $approve) ]]; then bad_usage; fi

echo "OpenShift GitOps bootstrap · $environment${plan_only:+ · plan only}"
guard

# ---- Git: the manifests must match the approved target. ----
render "$bootstrap/operator" >"$work/operator" && render "$bootstrap/instance" >"$work/instance" ||
    stop FAIL "The bootstrap manifests did not render" "Run: oc kustomize deployment/bootstrap/operator"
IFS=$'\t' read -r channel pin approval < <(jq -r 'select(.kind == "Subscription") | [.spec.channel, .spec.startingCSV, .spec.installPlanApproval] | @tsv' "$work/operator")
IFS=$'\t' read -r version approved_channel < <(ruby -ryaml -e 'p = YAML.safe_load(File.read(ARGV[0]))["products"]["openshift-gitops"]; puts [p["version"], p["channel"]].join("\t")' "$root/versions.yaml")
if [[ $channel != "$approved_channel" || $pin != "$PACKAGE.v$version".* || $approval != Manual ]]; then
    stop FAIL "The Subscription in Git does not match versions.yaml with Manual approval" "Align them under ADR 0015."
fi
if [[ -n $approve && $approve != "$pin" ]]; then
    stop FAIL "Git pins $pin, not the build you approved" "Approve the pinned build, or change the pin first."
fi

# ---- Git: bootstrap applies these files itself, so they must come from a commit that someone can review and return to. ----
# It may come before the publication, because an Application that follows main needs new permissions as soon as its commit arrives.
changed=$(unpublished HEAD deployment/bootstrap deployment/commands deployment/lib deployment/deploy.sh deployment/environments versions.yaml)
if [[ -n $changed && -n $plan_only ]]; then report INFO "The bootstrap is not committed as shown here: $changed"
elif [[ -n $changed ]]; then stop FAIL "The bootstrap in this checkout is not committed: $changed" "Commit the reviewed change or check out a commit. Nothing was changed."; fi
main=$(published refs/heads/main)
[[ -n $main ]] && git -C "$root" merge-base --is-ancestor HEAD "$main" 2>/dev/null || report INFO "This commit was not found on the published main"

# ---- Environment: only findings that affect bootstrap stop it. ----
code=0
"$BASH" "$root/deployment/commands/preflight.sh" --environment "$environment" --for-bootstrap >"$work/preflight" 2>&1 || code=$?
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
wait_for operator_ready || stop FAIL "The Operator was not ready in time ($last)" "Check that the catalog offers the pinned build. Inspect: oc describe subscription $PACKAGE -n $OPERATOR_NS"
report PASS "$pin is installed"

# ---- Instance: the Operator creates it, then bootstrap sets its own fields. ----
wait_for instance_available || stop FAIL "The default Argo CD instance is $(instance_phase || echo unreadable)" "Inspect: oc describe argocd -n $INSTANCE_NS"
apply "$work/instance" "Argo CD"
report PASS "The Argo CD instance and AppProject match Git"

# ---- Console ----
enable_plugin

# Validation can report 2 while pods restart with the new settings. A failure does not improve by waiting.
validated() {
    code=0
    "$BASH" "$root/deployment/commands/validate-bootstrap.sh" >"$work/validation" 2>&1 || code=$?
    ((code != 2))
}
wait_for validated || true
cat "$work/validation"
finished=true
exit "$code"
