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
