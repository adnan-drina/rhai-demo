#!/usr/bin/env bash
# Check the Kueue queues and flavors that GPU models and evaluations use. Read-only.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../../deployment/scripts/components.sh"
guard
for name in nvidia-rtxpro6000 model-evaluation; do check_ready "The ClusterQueue $name" ClusterQueue.v1beta2.kueue.x-k8s.io "$name" "" Active; done
check_ready "The LocalQueue for private models" LocalQueue.v1beta2.kueue.x-k8s.io gpu private-models Active
check_ready "The LocalQueue for evaluations" LocalQueue.v1beta2.kueue.x-k8s.io default model-evaluation Active
usage=$(read_resource ClusterQueue.v1beta2.kueue.x-k8s.io nvidia-rtxpro6000 | jq -r '"\([.status.flavorsReservation[]?.resources[]? | select(.name == "nvidia.com/gpu") | .total | tonumber] | add // 0) reserved, \(.status.pendingWorkloads // 0) waiting"') || usage=""
[[ -z $usage ]] || report INFO "GPU quota: 1 in total, $usage"
finish
