#!/usr/bin/env bash
# Check the GPU hardware profile, the serving controllers and authentication on the inference gateway. Read-only.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../deployment/scripts/components.sh"
guard
if [[ $(read_resource HardwareProfile.v1.infrastructure.opendatahub.io nvidia-rtx-pro-6000 redhat-ods-applications) != null ]]; then report PASS "The GPU hardware profile exists"; else
    report PENDING "The GPU hardware profile does not exist" "Run deploy.sh --component platform-inference-services."; fi
presets=$(read_list LLMInferenceServiceConfig.v1alpha2.serving.kserve.io redhat-ods-applications | jq '.items | length') || presets=0
if ((presets)); then report PASS "OpenShift AI supplies $presets serving presets"; else
    report PENDING "OpenShift AI supplies no serving presets" "Inspect: oc describe datasciencecluster default-dsc"; fi
workloads=$(read_list Deployment.v1.apps redhat-ods-applications) || workloads='{"items":[]}'
workloads=$(jq -c '.items |= map(select(.metadata.name | IN("llmisvc-controller-manager", "odh-model-controller")))' <<<"$workloads")
check_workloads "The serving layer" '["llmisvc-controller-manager", "odh-model-controller"]' "$workloads" redhat-ods-applications starting
check_ready "The inference gateway" Gateway.v1.gateway.networking.k8s.io openshift-ai-inference openshift-ingress Programmed
# OpenShift AI adds the policy as soon as a model uses the gateway. Until then the gateway has no route.
policy=$(read_resource AuthPolicy.v1.kuadrant.io openshift-ai-inference-authn openshift-ingress) || policy=unreadable
routes=$(read_list HTTPRoute.v1.gateway.networking.k8s.io | jq '[.items[] | select(any(.spec.parentRefs[]?; .name == "openshift-ai-inference"))] | length') || routes=unreadable
if [[ $policy == unreadable || $routes == unreadable ]]; then report PENDING "The gateway’s policy and routes could not be read" "Resolve access, then rerun."
elif [[ $policy != null ]]; then check_ready "Authentication on the inference gateway" AuthPolicy.v1.kuadrant.io openshift-ai-inference-authn openshift-ingress Enforced
elif ((routes)); then report FAIL "The inference gateway serves $routes route(s) without authentication" "Stop the models with deployment/scripts/gpu.sh pause. Then inspect: oc get authpolicy -n openshift-ingress"
else report INFO "No model uses the inference gateway yet, so OpenShift AI has not added its authentication"; fi
finish
