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

# ---- Desired state ----
{ render "$bootstrap/operator"; render "$bootstrap/instance"; } >"$work/want"
compare <"$work/want" >"$work/compared" || unreadable "The installation"
judge <"$work/compared" >"$work/states"
grep -qv '^absent ' "$work/states" || stop FAIL "OpenShift GitOps is not installed" "Run: ./deployment/deploy.sh bootstrap"
while read -r state kind name; do
    case "$state" in
        current) report PASS "$kind $name matches Git" ;;
        absent) report FAIL "$kind $name is missing" "Run: ./deployment/deploy.sh bootstrap" ;;
        foreign) report FAIL "$kind $name is not managed by this bootstrap" "Identify its owner before any change." ;;
        *) report FAIL "$kind $name differs from Git" "Find out what changed it, then bootstrap again. It restores changed fields, but you have to remove added ones." ;;
    esac
done <"$work/states"

# ---- Operator ----
pin=$(jq -r 'select(.kind == "Subscription") | .spec.startingCSV' "$work/want")
installed=$(jq -r 'select(.want.kind == "Subscription") | .live.status.installedCSV // "nothing"' "$work/compared")
build=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$pin" "$OPERATOR_NS") || unreadable "The installed build"
phase=$(jq -r '.status.phase // "absent"' <<<"$build")
if [[ $installed == "$pin" && $phase == Succeeded ]]; then
    check_build "$build" "$OPERATOR_NS"
else
    report FAIL "Git pins $pin ($phase), and OLM reports $installed" "Continue the installation or upgrade with: ./deployment/deploy.sh bootstrap"
fi
updates=$(read_list InstallPlan.v1alpha1.operators.coreos.com "$OPERATOR_NS" |
    jq -r --arg pin "$pin" '[.items[] | select(.spec.approved | not) | .spec.clusterServiceVersionNames[] | select(. != $pin)] | unique | join(", ")') || updates=""
[[ -z $updates ]] || report INFO "Update available and not approved: $updates. Plan it under ADR 0015."

# ---- Argo CD ----
instances=$(read_list ArgoCD.v1beta1.argoproj.io | jq -r '.items | length') || instances=unknown
[[ $instances == 1 ]] || report FAIL "Expected one Argo CD instance on the cluster, found $instances" "Agree which instance owns the platform."
starting=""
if phase=$(instance_phase) && [[ $phase == Available ]]; then
    report PASS "The Argo CD instance is Available"
else
    starting=true
    report PENDING "The Argo CD instance is ${phase:-unreadable}" "Allow a few minutes after a change or restart, then rerun."
fi
workloads=$(read_list Deployment.v1.apps,StatefulSet.v1.apps "$INSTANCE_NS") || unreadable "Argo CD workloads"
# Components need these, including the ApplicationSet controller. Others, such as sign-in, only have to be ready if they exist.
required='["openshift-gitops-application-controller", "openshift-gitops-applicationset-controller", "openshift-gitops-redis", "openshift-gitops-repo-server", "openshift-gitops-server"]'
check_workloads "Argo CD" "$required" "$workloads" "$INSTANCE_NS" $starting
# The controller obeys its own policy before the one in an ApplicationSet, and ours keeps every Application and its resources. In a dry run it changes nothing.
policy=$(read_resource ConfigMap argocd-cmd-params-cm "$INSTANCE_NS" | jq -r --argjson workloads "$workloads" '
    [(.data // {} | to_entries[] | select(.key | test("^applicationsetcontroller[.](policy|dryrun)$"))),
     ($workloads.items[] | select(.metadata.name == "openshift-gitops-applicationset-controller") | .spec.template.spec.containers[]?
        | (((.command // []) + (.args // []))[] | select(test("^--(policy|dry-?run)(=|$)")) | {key: ., value: "set"}),
          (.env[]? | select(.name | test("_(POLICY|DRY_?RUN)$")) | {key: .name, value: (.value // "")}))
     | select(.value != "" and .value != "false") | .key] | unique | join(", ")') || unreadable "The settings of the ApplicationSet controller"
if [[ -z $policy ]]; then report PASS "No setting of the ApplicationSet controller overrides the policies in Git"; else
    report FAIL "The ApplicationSet controller has settings that override the policies in Git: $policy" "Find out who set them, then remove them. Until then, deleting an ApplicationSet could delete its Applications."
fi
tracking=$(read_resource ConfigMap argocd-cm "$INSTANCE_NS" | jq -r '"\(.data["application.resourceTrackingMethod"] // "unset") \(.data.installationID // "unset")"') || unreadable "Argo CD settings"
if [[ $tracking == "annotation rhai-demo" ]]; then
    report PASS "Argo CD tracks resources by annotation, with installation ID rhai-demo"
else
    report PENDING "Argo CD does not use the tracking settings in Git yet ($tracking)" "Allow the Operator to apply them, then rerun."
fi

# ---- Web console ----
check_plugin "./deployment/deploy.sh bootstrap"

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
