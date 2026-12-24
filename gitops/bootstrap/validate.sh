#!/usr/bin/env bash
# Check the OpenShift GitOps installation against Git. Read-only. Run it after bootstrap, a restart or an upgrade.
# Usage: ./gitops/bootstrap/validate.sh
# Reconciliation from Git is a separate check, because it writes: tests/functional.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
if (($#)); then echo "Usage: ${0##*/}" >&2; finished=true; exit 1; fi

unreadable() { stop PENDING "$1 could not be read" "Resolve access, then rerun."; }

echo "OpenShift GitOps validation · read-only"
guard

# ---- Desired state ----
{ render "$bootstrap/manifests/operator"; render "$bootstrap/manifests/instance"; } >"$work/want"
compare <"$work/want" >"$work/compared" || unreadable "The installation"
judge <"$work/compared" >"$work/states"
grep -qv '^absent ' "$work/states" || stop FAIL "OpenShift GitOps is not installed" "Run bootstrap.sh."
while read -r state kind name; do
    case "$state" in
        current) report PASS "$kind $name matches Git" ;;
        absent) report FAIL "$kind $name is missing" "Run bootstrap.sh." ;;
        foreign) report FAIL "$kind $name is not managed by this bootstrap" "Identify its owner before any change." ;;
        *) report FAIL "$kind $name differs from Git" "Find out what changed it, then rerun bootstrap.sh." ;;
    esac
done <"$work/states"

# ---- Operator ----
pin=$(jq -r 'select(.kind == "Subscription") | .spec.startingCSV' "$work/want")
installed=$(jq -r 'select(.want.kind == "Subscription") | .live.status.installedCSV // "nothing"' "$work/compared")
phase=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$pin" "$OPERATOR_NS" | jq -r '.status.phase // "absent"') || unreadable "The installed build"
if [[ $installed == "$pin" && $phase == Succeeded ]]; then
    report PASS "$pin is installed"
else
    report FAIL "Git pins $pin ($phase), and OLM reports $installed" "Continue the installation or upgrade with bootstrap.sh."
fi
updates=$(read_list InstallPlan.v1alpha1.operators.coreos.com "$OPERATOR_NS" |
    jq -r --arg pin "$pin" '[.items[] | select(.spec.approved | not) | .spec.clusterServiceVersionNames[] | select(. != $pin)] | unique | join(", ")') || updates=""
[[ -z $updates ]] || report INFO "Update available and not approved: $updates. Plan it under ADR 0015."

# ---- Argo CD ----
instances=$(read_list ArgoCD.v1beta1.argoproj.io | jq -r '.items | length') || instances=unknown
[[ $instances == 1 ]] || report FAIL "Expected one Argo CD instance on the cluster, found $instances" "Agree which instance owns the platform."
if phase=$(instance_phase) && [[ $phase == Available ]]; then
    report PASS "The Argo CD instance is Available"
else
    report PENDING "The Argo CD instance is ${phase:-unreadable}" "Allow a few minutes after a change or restart, then rerun."
fi
workloads=$(read_list Deployment.v1.apps,StatefulSet.v1.apps "$INSTANCE_NS") || unreadable "Argo CD workloads"
IFS=$'\t' read -r total unready < <(jq -r '[(.items | length),
    ([.items[] | select((.status.readyReplicas // 0) < (.spec.replicas // 1) or (.status.updatedReplicas // 0) < (.spec.replicas // 1)) | .metadata.name] | join(", "))] | @tsv' <<<"$workloads")
if ((total == 0)); then
    report PENDING "No Argo CD workloads exist yet" "Allow the Operator to create them, then rerun."
elif [[ -n $unready ]]; then
    report PENDING "Argo CD workloads are not ready: $unready" "Inspect: oc get pods -n $INSTANCE_NS"
else
    report PASS "All $total Argo CD workloads are ready"
fi
tracking=$(read_resource ConfigMap argocd-cm "$INSTANCE_NS" | jq -r '"\(.data["application.resourceTrackingMethod"] // "unset") \(.data.installationID // "unset")"') || unreadable "Argo CD settings"
if [[ $tracking == "annotation rhai-demo" ]]; then
    report PASS "Argo CD tracks resources by annotation, with installation ID rhai-demo"
else
    report PENDING "Argo CD does not use the tracking settings in Git yet ($tracking)" "Allow the Operator to apply them, then rerun."
fi

# ---- Web console ----
plugin=$(plugin_state) || unreadable "Console plugins"
case "$plugin" in
    enabled) report PASS "The console plugin $PLUGIN is enabled" ;;
    disabled) report FAIL "The console plugin $PLUGIN is disabled" "Rerun bootstrap.sh." ;;
    *) report PENDING "The Operator does not provide the console plugin $PLUGIN yet" "Allow a few minutes, then rerun." ;;
esac

# ---- Permissions ----
# The Operator’s own role covers the current needs. A broader grant needs its own review.
roles=$(read_list ClusterRoleBinding.v1.rbac.authorization.k8s.io | jq -r --arg ns "$INSTANCE_NS" '
    ["system:serviceaccounts", "system:serviceaccounts:\($ns)", "system:authenticated"] as $groups
    | [.items[] | select(any(.subjects[]?; (.kind == "ServiceAccount" and .namespace == $ns and .name == "\($ns)-argocd-application-controller")
        or (.kind == "Group" and (.name as $name | $groups | index($name))))) | .roleRef.name] | unique | join(" ")') || unreadable "Controller permissions"
if [[ " $roles " == *" cluster-admin "* ]]; then
    report FAIL "The Argo CD controller has cluster-admin" "Replace it with a role for the resources that Argo CD manages."
elif [[ $roles != *argocd-application-controller* ]]; then
    report FAIL "The Argo CD controller has no cluster role, so it is not cluster-scoped" "Check ARGOCD_CLUSTER_CONFIG_NAMESPACES on the Operator."
else
    report PASS "The Argo CD controller is cluster-scoped without cluster-admin"
fi

# ---- Applications ----
applications=$(read_list Application.v1alpha1.argoproj.io) || unreadable "Applications"
outside=$(jq -r '[.items[] | select(.spec.project != "rhai-demo") | .metadata.name] | join(", ")' <<<"$applications")
if [[ -n $outside ]]; then
    report PENDING "Applications outside the rhai-demo project: $outside" "Identify who registered them."
else
    report PASS "$(jq '.items | length' <<<"$applications") Applications registered, none outside the rhai-demo project"
fi
finish
