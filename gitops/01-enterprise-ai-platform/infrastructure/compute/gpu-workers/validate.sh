#!/usr/bin/env bash
# Check the GPU MachineSets and their nodes. Read-only. AWS quota and capacity are not visible from the cluster.
# Usage: validate.sh [--readiness]   With --readiness, paused capacity is fine, because other components can be installed before a GPU starts.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$here/../../../../../deployment/scripts/components.sh"
# shellcheck source=../../../../../deployment/scripts/gpu-workers.sh
source "$here/../../../../../deployment/scripts/gpu-workers.sh"
guard
live=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") || stop PENDING "MachineSets could not be read" "Resolve access, then rerun."
wanted=$(wanted_sets "$live") || stop FAIL "The GPU MachineSets could not be derived" "Check manifests/settings.yaml."
[[ -n $wanted ]] || stop FAIL "No AWS MachineSet with base workers to derive GPU workers from" "Confirm how this cluster provisions machines."
while IFS= read -r want <&3; do
    zone=$(jq -r .spec.template.spec.providerSpec.value.placement.availabilityZone <<<"$want")
    case "$(set_state "$want" "$live")" in
        current) report PASS "The GPU MachineSet for $zone matches Git" ;;
        absent) report PENDING "No GPU MachineSet for $zone" "Run deploy.sh --component platform-gpu-workers." ;;
        *) report FAIL "The GPU MachineSet for $zone differs from Git" "Find out what changed it. After an upgrade of the base workers, pause GPU capacity and rerun deploy.sh." ;;
    esac
done 3<<<"$wanted"
requested=$(gpu_sets "$live" | jq '[.[].spec.replicas // 0] | add // 0')
nodes=$(read_list Node | jq '[.items[] | select(.metadata.labels["cluster-api/accelerator"] != null)
    | select(any(.status.conditions[]; .type == "Ready" and .status == "True"))] | length') || nodes=unreadable
if [[ $nodes == unreadable ]]; then report PENDING "Nodes could not be read" "Resolve access, then rerun."
elif ((requested > 1)); then report FAIL "$requested GPU workers are requested, and the approved limit is one" "Run deployment/scripts/gpu.sh pause."
elif ((requested && nodes >= requested)); then report PASS "$nodes GPU worker(s) Ready"
elif ((requested)); then report PENDING "$nodes of $requested GPU worker(s) Ready" "Allow about 15 minutes. Inspect: oc get machines -n $MACHINES. Check AWS quota and capacity."
elif [[ ${1:-} == --readiness ]]; then report INFO "GPU capacity is paused"
else report PENDING "GPU capacity is paused" "Start it with deployment/scripts/gpu.sh resume, after approval of the cost."; fi
finish
