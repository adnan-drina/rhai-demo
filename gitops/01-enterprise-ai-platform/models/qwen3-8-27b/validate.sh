#!/usr/bin/env bash
# Check the model, its registry link, its GPU admission and that only administrators and checks may use it. Read-only. Sends no request.
# Usage: validate.sh [--readiness]   With --readiness, a model that waits for paused GPU capacity is fine.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
# shellcheck source=../../../../deployment/scripts/registry.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/registry.sh"
NAME=qwen3-8-27b NS=private-models
want=$(desired "gitops/01-enterprise-ai-platform/models/$NAME" | jq -c 'select(.kind == "LLMInferenceService")')
live=$(read_resource LLMInferenceService.v1alpha2.serving.kserve.io "$NAME" "$NS") || stop PENDING "The model could not be read" "Resolve access, then rerun."
[[ $live != null ]] || stop PENDING "The model does not exist" "Run deploy.sh --component platform-model-$NAME."
uri=$(jq -r .spec.model.uri <<<"$want")
if [[ $(jq -r .spec.model.uri <<<"$live") == "$uri" ]]; then report PASS "The model uses the approved artifact"; else
    report FAIL "The model uses another artifact than Git" "Find out who changed it before anyone uses it."; fi
linked=$(link_of <<<"$live")
if [[ -z $linked ]]; then report PENDING "The model is not linked to demo-registry" "Rerun deploy.sh for this component."
elif ! forward "$REGISTRIES" deployment/demo-registry 8080 || ! entry=$(registered_as "$uri"); then
    report PENDING "The registry link could not be compared with demo-registry" "Run validate.sh --component platform-model-registry."
elif [[ $linked == "demo-registry $entry" ]]; then report PASS "The model is linked to its version in demo-registry"
else report FAIL "The model is linked to another entry than its artifact has in demo-registry" "Find out what changed. Then rerun deploy.sh for this component."; fi
gateways=$(jq -r '[.spec.router.gateway.refs[]?.name] | join(", ")' <<<"$live")
if [[ $gateways == "$(jq -r '[.spec.router.gateway.refs[].name] | join(", ")' <<<"$want")" ]]; then report PASS "The model uses the gateway $gateways only"; else
    report FAIL "The model uses other gateways than Git: $gateways" "Restore Git’s reference. It decides who can reach the model."; fi
# Nobody else may get this resource by name, because that permission opens the gateway.
others=$(read_list RoleBinding.v1.rbac.authorization.k8s.io "$NS" | jq -r '[.items[] | select(.roleRef.name | IN("qwen3-8-27b-access", "admin", "edit", "view"))
    | .subjects[]? | "\(.kind) \(.name)" | select(IN("Group rhods-admins", "ServiceAccount model-checks") | not)] | unique | join(", ")') || others=unreadable
if [[ -z $others ]]; then report PASS "Only administrators and automated checks have access"; else
    report FAIL "Others have access to the model: $others" "Remove the RoleBinding. Consumers use Models-as-a-Service."; fi
stopped=$(jq -r '.metadata.annotations["serving.kserve.io/stop"] // "false"' <<<"$live")
gpus=$(read_list Node | jq '[.items[] | (.status.allocatable["nvidia.com/gpu"] // "0") | tonumber] | add // 0') || gpus=0
if [[ $stopped == true || $gpus == 0 ]]; then
    if [[ ${1:-} == --readiness ]]; then report INFO "The model waits, because GPU capacity is paused"; else
        report PENDING "The model waits, because GPU capacity is paused" "Start it with deployment/scripts/gpu.sh resume, after approval of the cost."; fi
    finish
fi
admitted=$(read_list Workload.v1beta2.kueue.x-k8s.io "$NS" | jq '[.items[] | select(.spec.queueName == "gpu" and any(.status.conditions[]?; .type == "Admitted" and .status == "True"))] | length') || admitted=0
if ((admitted)); then report PASS "Kueue admitted the model to the GPU queue"; else report PENDING "Kueue has not admitted the model" "Inspect: oc describe workloads.kueue.x-k8s.io -n $NS"; fi
check_ready "The model" LLMInferenceService.v1alpha2.serving.kserve.io "$NAME" "$NS"
finish
