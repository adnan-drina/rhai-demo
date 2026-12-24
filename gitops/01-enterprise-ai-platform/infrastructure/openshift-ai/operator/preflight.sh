#!/usr/bin/env bash
# Check what Red Hat requires before the OpenShift AI Operator. Read-only. deploy.sh runs it before the first write.
# Exit codes: 0 passed, 1 failed.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$here/../../../../../deployment/scripts/components.sh"
guard
classes=$(read_list StorageClass.v1.storage.k8s.io | jq -r '[.items[] | select(.metadata.annotations["storageclass.kubernetes.io/is-default-class"] == "true")
    | select(.provisioner != "kubernetes.io/no-provisioner")] | length') || stop FAIL "Storage classes could not be read" "Resolve access, then rerun."
if [[ $classes == 1 ]]; then
    report PASS "One default storage class provisions volumes dynamically"
else
    report FAIL "Expected one default storage class with dynamic provisioning, found $classes" "Set one default before installing OpenShift AI."
fi
upstream=$(read_list Subscription.v1alpha1.operators.coreos.com | jq -r '[.items[] | select(.spec.name == "opendatahub-operator")] | length') ||
    stop FAIL "Operator Subscriptions could not be read" "Resolve access, then rerun."
[[ $upstream == 0 ]] || report FAIL "Open Data Hub is installed" "Red Hat does not support it on the same cluster as OpenShift AI."
finish
