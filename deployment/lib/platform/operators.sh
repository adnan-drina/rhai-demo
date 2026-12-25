#!/usr/bin/env bash
# Requirements that OLM does not check before it installs an Operator.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# cert-manager is ready, because the Kueue Operator needs it.
preflight_platform_kueue() {
    ready=$(read_list Deployment.v1.apps cert-manager | jq -r '[.items[] | select(.metadata.name | IN("cert-manager", "cert-manager-webhook", "cert-manager-cainjector"))
        | select((.status.availableReplicas // 0) >= 1)] | length') || stop FAIL "cert-manager could not be read" "Resolve access, then rerun."
    if [[ $ready == 3 ]]; then
        report PASS "cert-manager, its webhook and its CA injector are available"
    else
        report FAIL "Only $ready of 3 cert-manager workloads are available" "RHDP supplies cert-manager. Agree its owner before installing or changing it."
    fi
    finish
}

# What Red Hat requires before the OpenShift AI Operator.
preflight_platform_rhoai_operator() {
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
}
