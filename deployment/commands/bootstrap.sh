#!/usr/bin/env bash
# Install OpenShift GitOps and configure its default Argo CD instance. deploy.sh calls it. See deployment/bootstrap/README.md.
# Arguments: [--plan | --approve-install-plan <CSV name>]
#   --plan                  Show what would change. Writes nothing.
#   --approve-install-plan  Approve the pending InstallPlan, only if it installs exactly this build and Git pins the same one.
#
# Side effects: creates the Operator’s namespace, OperatorGroup and Subscription, then sets its own fields on the default Argo CD instance, creates the
#   rhai-demo AppProject and adds gitops-plugin to the web console’s enabled plugins. Never deletes, forces or adopts anything.
# Reruns are safe and continue an interrupted run. Exit codes: 0 ready, 1 failed, 2 waiting for a person or a rerun.
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/bootstrap.sh"
begin

plan_only="" approve=""
while (($#)); do
    case "$1" in
        --approve-install-plan) approve=${2:?}; shift ;;
        --plan) plan_only=true ;;
        *) bad_usage ;;
    esac
    shift
done
if [[ -n $plan_only && -n $approve ]]; then bad_usage; fi

echo "OpenShift GitOps bootstrap${plan_only:+ · plan only}"
# ---- Before the first write ----
# Bootstrap applies these files itself, so they must come from a commit that someone can review and return to.
changed=$(changed_since HEAD deployment versions.yaml)
[[ -z $changed ]] || if [[ -n $plan_only ]]; then report INFO "Not committed as shown here: $changed"; else
    stop FAIL "The bootstrap in this checkout is not committed: $changed" "Commit the reviewed change. Nothing was changed."; fi
render "$bootstrap/operator" >"$work/operator" && render "$bootstrap/instance" >"$work/instance" || stop FAIL "The bootstrap manifests did not render" "Run: oc kustomize deployment/bootstrap/operator"
pin=$(jq -r 'select(.kind == "Subscription") | .spec.startingCSV' "$work/operator")
# Preflight also refuses an Argo CD that this project did not install.
code=0
"$BASH" "$root/deployment/commands/preflight.sh" || code=$?
((code == 0)) || stop "$(if ((code == 2)); then echo PENDING; else echo FAIL; fi)" "The environment is not ready for the bootstrap" "Resolve the findings above, then rerun."

if [[ -n $plan_only ]]; then
    for part in operator instance; do
        code=0
        changed=$(differences "$work/$part") || code=$?
        while read -r name; do [[ -z $name ]] || report INFO "Would create or change $name"; done <<<"$changed"
        ((code < 2)) || report INFO "Would configure Argo CD after the Operator is installed"
    done
    report INFO "The InstallPlan for $pin needs approval if that build is not installed yet"
    [[ $(plugin_state) == enabled ]] || report INFO "Would enable the console plugin $PLUGIN"
    finish
fi

# ---- Operator. OLM waits for an approved InstallPlan. ----
apply "$work/operator" Operator
report PASS "The Operator’s Subscription matches Git"
wait_for operator_ready || stop FAIL "The Operator was not ready in time ($last)" "Check that the catalog offers the pinned build. Inspect: oc describe subscription $PACKAGE -n $OPERATOR_NS"
report PASS "$pin is installed"
# ---- Instance. The Operator creates it, then bootstrap sets its own fields. ----
available() { read_resource ArgoCD.v1beta1.argoproj.io "$INSTANCE_NS" "$INSTANCE_NS" | jq -e '.status.phase? == "Available"' >/dev/null; }
wait_for available || stop FAIL "The default Argo CD instance is not available" "Inspect: oc describe argocd -n $INSTANCE_NS"
apply "$work/instance" "Argo CD"
report PASS "The Argo CD instance and AppProject match Git"
enable_plugin

# Pods restart with the new settings, so validation can be pending for a while. A failure does not improve by waiting.
validated() {
    code=0
    "$BASH" "$root/deployment/commands/validate-bootstrap.sh" >"$work/validation" 2>&1 || code=$?
    ((code != 2))
}
wait_for validated || true
cat "$work/validation"
finished=true
exit "$code"
