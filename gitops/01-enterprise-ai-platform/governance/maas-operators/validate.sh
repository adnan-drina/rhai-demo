#!/usr/bin/env bash
# Check the Connectivity Link Operator, the Istio control plane that it needs and its web console plugin. Read-only. Kuadrant, the gateway and policies follow after OpenShift AI Core.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../deployment/scripts/components.sh
source "$here/../../../../deployment/scripts/components.sh"
guard
# OpenShift reports on the class once it has installed Istio.
missing=$(read_resource GatewayClass.v1.gateway.networking.k8s.io openshift-default |
    jq -r '["Accepted", "ControllerInstalled", "CRDsReady"] - [.status.conditions[]? | select(.status == "True") | .type] | join(", ")') || missing=unreadable
if [[ -z $missing ]]; then report PASS "OpenShift has installed Istio for the GatewayClass openshift-default"; else
    report PENDING "The GatewayClass openshift-default is not ready ($missing)" "Inspect: oc describe gatewayclass openshift-default"
fi
check_operators gitops/01-enterprise-ai-platform/governance/maas-operators kuadrants.kuadrant.io kuadrantcontrolplanes.kuadrant.io authpolicies.kuadrant.io ratelimitpolicies.kuadrant.io tokenratelimitpolicies.kuadrant.io
PLUGIN=kuadrant-console-plugin
check_plugin "deploy.sh --component platform-maas-operators"
finish
