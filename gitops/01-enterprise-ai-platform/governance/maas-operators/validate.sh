#!/usr/bin/env bash
# Check the Connectivity Link Operator, Istio, Kuadrant, TLS for Authorino, the internal inference gateway and the web console plugin. Read-only.
# Policies follow after OpenShift AI Core. platform-inference-services checks that the gateway enforces them.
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
# A Kuadrant that started before its dependencies can report MissingDependency and then enforces nothing.
check_ready Kuadrant Kuadrant.v1beta1.kuadrant.io kuadrant kuadrant-system
tls=$(read_resource Authorino.v1beta1.operator.authorino.kuadrant.io authorino kuadrant-system | jq -r '.spec.listener.tls.enabled // false') || tls=unreadable
if [[ $tls == true ]]; then report PASS "Authorino uses TLS"; else report PENDING "Authorino does not use TLS ($tls)" "Rerun deploy.sh --component platform-maas-operators."; fi
check_ready Authorino Authorino.v1beta1.operator.authorino.kuadrant.io authorino kuadrant-system
check_ready "The inference gateway" Gateway.v1.gateway.networking.k8s.io openshift-ai-inference openshift-ingress Programmed
type=$(read_resource Service openshift-ai-inference-openshift-ai-inference openshift-ingress | jq -r '.spec.type // "absent"') || type=unreadable
case "$type" in
    ClusterIP) report PASS "The inference gateway is reachable only inside the cluster" ;;
    absent | unreadable) report PENDING "The service of the inference gateway is $type" "Inspect: oc describe gateway openshift-ai-inference -n openshift-ingress" ;;
    *) report FAIL "The inference gateway is exposed through a $type service" "Restore inference-gateway-options.yaml before a model uses it." ;;
esac
PLUGIN=kuadrant-console-plugin
check_plugin "deploy.sh --component platform-maas-operators"
finish
