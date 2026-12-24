#!/usr/bin/env bash
# Create the GPU MachineSets, one for each zone with base workers. Normally called by the shared deploy.sh.
# Usage: configure.sh [--plan]
# Side effects: creates MachineSets with zero replicas, so no instance starts and nothing is billed. Start one with deployment/scripts/gpu.sh.
# They are not manifests, because subnets, images and identities belong to one cluster. Changes a MachineSet only while it has zero replicas.
# Changes nothing on a rerun. Exit codes: 0 done, 1 failed.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$here/../../../../../deployment/scripts/components.sh"
# shellcheck source=../../../../../deployment/scripts/gpu-workers.sh
source "$here/../../../../../deployment/scripts/gpu-workers.sh"
MARKER=rhai-demo
guard
live=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") || stop FAIL "MachineSets could not be read" "Resolve access, then rerun."
wanted=$(wanted_sets "$live") || stop FAIL "The GPU MachineSets could not be derived" "Check manifests/settings.yaml."
[[ -n $wanted ]] || stop FAIL "No AWS MachineSet with base workers to derive GPU workers from" "Confirm how this cluster provisions machines."
while IFS= read -r want <&3; do
    name=$(jq -r .metadata.name <<<"$want")
    zone=$(jq -r .spec.template.spec.providerSpec.value.placement.availabilityZone <<<"$want")
    replicas=$(jq -r --arg name "$name" '[.items[] | select(.metadata.name == $name)][0].spec.replicas // 0' <<<"$live")
    case "$(set_state "$want" "$live")" in
        current) [[ ${1:-} == --plan ]] || report PASS "The GPU MachineSet for $zone matches Git"; continue ;;
        foreign) report FAIL "Another MachineSet uses the name for GPU workers in $zone" "Identify its owner. Nothing is adopted."; continue ;;
        different) if ((replicas)); then
            report FAIL "The GPU MachineSet for $zone differs from Git and has $replicas machine(s)" "Run deployment/scripts/gpu.sh pause, then rerun."
            continue
        fi ;;
    esac
    if [[ ${1:-} == --plan ]]; then report INFO "Would write the GPU MachineSet for $zone with zero replicas"; continue; fi
    echo "$want" >"$work/set"
    apply "$work/set" MachineSet
    report PASS "Wrote the GPU MachineSet for $zone with zero replicas"
done 3<<<"$wanted"
finish
