#!/usr/bin/env bash
# Check the OpenShift GitOps installation against Git. Read-only. Run it after bootstrap, a restart or an upgrade.
# deploy.sh and apply.sh call it. Reconciliation from Git is a separate test, because it writes: ./deployment/deploy.sh test bootstrap.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../lib/bootstrap.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/bootstrap.sh"
begin
if (($#)); then bad_usage; fi
unreadable() { stop PENDING "$1 could not be read" "Resolve access, then rerun."; }

echo "OpenShift GitOps validation · read-only"
guard
subscription=$(read_resource Subscription.v1alpha1.operators.coreos.com "$PACKAGE" "$OPERATOR_NS") || unreadable "The Subscription"
[[ $subscription != null ]] || stop FAIL "OpenShift GitOps is not installed" "Run: ./deployment/deploy.sh bootstrap"
pin=$(render "$bootstrap/operator" | jq -r 'select(.kind == "Subscription") | .spec.startingCSV')
phase=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$pin" "$OPERATOR_NS" | jq -r '.status.phase // "absent"') || unreadable "The installed build"
if [[ $(jq -r .status.installedCSV <<<"$subscription") == "$pin" && $phase == Succeeded ]]; then report PASS "$pin is installed"; else
    report FAIL "Git pins $pin ($phase), and OLM reports another build" "Continue the installation or upgrade with: ./deployment/deploy.sh bootstrap"; fi

{ render "$bootstrap/operator"; render "$bootstrap/instance"; } >"$work/want"
code=0
changed=$(differences "$work/want") || code=$?
case $code in
    0) report PASS "The installation matches Git" ;;
    1) report FAIL "These resources differ from Git: $(paste -sd ' ' - <<<"$changed")" "Find out what changed them, then run: ./deployment/deploy.sh bootstrap" ;;
    *) report PENDING "The installation could not be compared with Git" "Resolve access, then rerun." ;;
esac
instances=$(read_list ArgoCD.v1beta1.argoproj.io) || unreadable "Argo CD"
[[ $(jq '.items | length' <<<"$instances") == 1 ]] || report FAIL "Expected one Argo CD instance on the cluster" "Agree which instance owns the platform."
# The Operator reports the state of each part.
waiting=$(jq -r --arg name "$INSTANCE_NS" '[.items[] | select(.metadata.name == $name) | .status
    | {phase, applicationController, applicationSetController, redis, repo, server} | to_entries[] | select(.value | IN("Available", "Running") | not) | "\(.key) \(.value)"] | join(", ")' <<<"$instances")
if [[ -z $waiting ]]; then report PASS "Argo CD is available"; else report PENDING "Argo CD is not available: $waiting" "Allow a few minutes after a change or restart, then rerun."; fi
check_plugin "./deployment/deploy.sh bootstrap"
# The Operator’s own role and controller-role.yaml cover the current needs. A broader grant needs its own review.
admins=$(read_list ClusterRoleBinding.v1.rbac.authorization.k8s.io | jq -r --arg ns "$INSTANCE_NS" '[.items[] | select(.roleRef.name == "cluster-admin" and any(.subjects[]?; .namespace == $ns)) | .metadata.name] | join(", ")') || unreadable "Permissions"
if [[ -z $admins ]]; then report PASS "Argo CD works without cluster-admin"; else report FAIL "Argo CD has cluster-admin through $admins" "Replace it with a role for the resources that Argo CD manages."; fi
finish
