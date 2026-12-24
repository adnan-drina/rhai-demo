#!/usr/bin/env bash
# Check the NVIDIA GPU Operator, its ClusterPolicy and the GPUs that nodes offer. Read-only.
# Usage: validate.sh [--readiness]   With --readiness, a paused GPU is fine, because other components can be installed before capacity starts.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../../deployment/scripts/components.sh"
guard
check_operators gitops/01-enterprise-ai-platform/infrastructure/compute/nvidia-gpu-operator clusterpolicies.nvidia.com
state=$(read_resource ClusterPolicy.v1.nvidia.com gpu-cluster-policy | jq -r '.status.state // "absent"') || state=unreadable
if [[ $state == ready ]]; then report PASS "The ClusterPolicy is ready"; else
    report PENDING "The ClusterPolicy is not ready ($state)" "The driver can need 20 minutes on a new node. Inspect: oc get pods -n nvidia-gpu-operator"
fi
read -r nodes serving total < <(read_list Node | jq -r '[.items[] | select(.metadata.labels["cluster-api/accelerator"] != null) | (.status.allocatable["nvidia.com/gpu"] // "0") | tonumber]
    | "\(length) \(map(select(. > 0)) | length) \(add // 0)"') || stop PENDING "Nodes could not be read" "Resolve access, then rerun."
if ((nodes && serving == nodes)); then report PASS "$total GPU(s) allocatable on $nodes GPU worker(s)"
elif ((nodes)); then report PENDING "$serving of $nodes GPU worker(s) offer a GPU" "Inspect the driver and device plugin: oc get pods -n nvidia-gpu-operator -o wide"
elif [[ ${1:-} == --readiness ]]; then report INFO "No GPU worker is running, so the driver is unproven"
else report PENDING "No GPU worker is running" "Start one with deployment/scripts/gpu.sh resume, after approval of the cost."; fi
finish
