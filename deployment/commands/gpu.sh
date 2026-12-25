#!/usr/bin/env bash
# Show, pause or resume GPU capacity. Pause it before every shutdown of the environment and whenever the GPU is not needed.
# Arguments: status | pause | resume --zone <availability zone> --accept-cost
# Side effects: status has none. pause stops the private models of this project, then removes the GPU machines. resume starts one machine, which AWS bills
#   until it is paused, then starts the models. Model definitions, registry entries and data stay. Reruns are safe.
# Exit codes: 0 done, 1 failed, 2 pending.
set -euo pipefail
# Machines and drivers need longer than Operators.
BOOTSTRAP_WAIT_SECONDS=${BOOTSTRAP_WAIT_SECONDS:-1800}
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
# shellcheck source=../lib/platform/gpu.sh
source "$root/deployment/lib/platform/gpu.sh"
begin
STOP=serving.kserve.io/stop

action=${1:-} zone="" accepted=""
[[ $action =~ ^(status|pause|resume)$ ]] || bad_usage
shift
while (($#)); do
    if [[ $1 == --zone && ${2:-} =~ ^[a-z0-9-]+$ ]]; then zone=$2; shift 2
    elif [[ $1 == --accept-cost ]]; then accepted=true; shift
    else bad_usage; fi
done
if [[ $action == resume && (-z $zone || -z $accepted) ]]; then echo "A GPU costs money until you pause it. Name the zone with --zone and accept the cost with --accept-cost." >&2; finished=true; exit 1; fi
if [[ $action != resume && -n $zone$accepted ]]; then bad_usage; fi

echo "GPU capacity · $action"
guard
# read_state: our MachineSets, their Machines as "<name> <MachineSet> <phase> <node>", our models as "<namespace> <name> <stopped>" and running pods that hold a GPU as "<namespace>/<name>".
read_state() {
    local all pods
    all=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") && sets=$(gpu_sets "$all") || return 1
    # A MachineSet no longer counts a Machine that is being removed, but AWS still bills it. OpenShift deletes the Machine only after its instance is gone.
    machines=$(read_list Machine.v1beta1.machine.openshift.io "$MACHINES" | jq -r --argjson sets "$sets" '($sets | map(.metadata.name)) as $names | .items[]
        | .metadata.labels["machine.openshift.io/cluster-api-machineset"] as $set | select($set | IN($names[]))
        | "\(.metadata.name) \($set) \(if .metadata.deletionTimestamp then "Deleting" else .status.phase // "Pending" end) \(.status.nodeRef.name // "-")"') || return 1
    models=$(read_resource CustomResourceDefinition.v1.apiextensions.k8s.io llminferenceservices.serving.kserve.io) || return 1
    if [[ $models == null ]]; then models=""; else
        models=$(read_list LLMInferenceService.v1alpha2.serving.kserve.io | jq -r --arg stop "$STOP" '.items[]
            | select((.metadata.annotations["argocd.argoproj.io/tracking-id"] // "") | startswith("platform-model-"))
            | "\(.metadata.namespace) \(.metadata.name) \(.metadata.annotations[$stop] // "false")"') || return 1
    fi
    pods=$(read_list Pod) || return 1
    holders=$(jq -r '.items[] | select(.spec.nodeName != null and (.status.phase | IN("Succeeded", "Failed") | not))
        | select(any(.spec.containers[]; .resources.limits["nvidia.com/gpu"] != null)) | "\(.metadata.namespace)/\(.metadata.name)"' <<<"$pods")
}
read_state || stop FAIL "GPU capacity could not be read" "Resolve access, then rerun."
[[ $sets != "[]" ]] || stop PENDING "This project has no GPU MachineSets yet" "Deploy the stage that adds platform-gpu-workers."

mark_models() { # mark_models <annotation change>
    local namespace name _
    while read -r namespace name _ <&3; do
        [[ -n $name ]] || continue
        guard
        oc --request-timeout=15s annotate llminferenceservices.serving.kserve.io "$name" -n "$namespace" "$1" --overwrite >/dev/null 2>"$work/error" ||
            stop FAIL "The model $name could not be changed" "Check permissions, then rerun."
    done 3<<<"$models"
}
scale() { # scale <MachineSet> <replicas>
    guard
    oc --request-timeout=15s scale machinesets.machine.openshift.io "$1" -n "$MACHINES" --replicas="$2" >/dev/null 2>"$work/error" ||
        stop FAIL "A GPU MachineSet could not be scaled" "Check permissions, then rerun."
}
released() { read_state && [[ -z $holders ]]; }
removed() { read_state && [[ -z $machines ]]; }
# offered: the node of the Machine that this run asked for is Ready and offers its GPU. A Machine that AWS refused ends the wait.
offered() {
    local node phase
    read_state && read -r _ _ phase node < <(grep " $set " <<<"$machines") || return 1
    refused=$([[ $phase != Failed ]] || echo true)
    [[ -z $refused ]] || return 0
    read_resource Node "$node" | jq -e '. != null and any(.status.conditions[]; .type == "Ready" and .status == "True") and ((.status.allocatable["nvidia.com/gpu"] // "0") | tonumber) > 0' >/dev/null
}

case "$action" in
    status)
        while IFS=$'\t' read -r place replicas available; do
            report INFO "$place: $available of $replicas requested GPU worker(s) ready"
        done < <(jq -r '.[] | [.spec.template.spec.providerSpec.value.placement.availabilityZone, .spec.replicas // 0, .status.readyReplicas // 0] | @tsv' <<<"$sets")
        while read -r name _ phase _; do
            [[ -z $name ]] || report INFO "AWS bills the GPU machine $name ($phase)"
        done <<<"$machines"
        [[ -n $machines ]] || report INFO "No GPU machine exists"
        while read -r _ name stopped; do
            [[ -z $name ]] || report INFO "Model $name is $(if [[ $stopped == true ]]; then echo stopped; else echo "not stopped"; fi)"
        done <<<"$models"
        report INFO "Pods that hold a GPU: $(if [[ -n $holders ]]; then paste -sd ' ' - <<<"$holders"; else echo none; fi)"
        ;;
    pause)
        mark_models "$STOP=true"
        # Only our models are stopped. Someone else’s work must not end without notice.
        wait_for released || stop PENDING "These pods still hold a GPU: $(paste -sd ' ' - <<<"$holders")" "Agree with their owner, stop them, then rerun. The machines keep running and are billed."
        while read -r name <&3; do [[ -z $name ]] || scale "$name" 0; done 3< <(jq -r '.[] | select((.spec.replicas // 0) > 0) | .metadata.name' <<<"$sets")
        wait_for removed || stop PENDING "GPU machines still exist: $(cut -d " " -f1,3 <<<"$machines" | paste -sd "," -)" "They are billed until they are gone. Rerun until this passes. If one stays, inspect: oc describe machines -n $MACHINES"
        report PASS "Models are stopped and no GPU machine is left"
        ;;
    resume)
        read -r set replicas < <(jq -r --arg zone "$zone" '.[] | select(.spec.template.spec.providerSpec.value.placement.availabilityZone == $zone)
            | "\(.metadata.name) \(.spec.replicas // 0)"' <<<"$sets") || stop FAIL "No GPU MachineSet for $zone" "Choose a zone from: ./deployment/deploy.sh gpu status"
        jq -e --arg name "$set" 'all(.metadata.name == $name or (.spec.replicas // 0) == 0)' <<<"$sets" >/dev/null ||
            stop FAIL "Another zone already has a GPU worker" "Run ./deployment/deploy.sh gpu pause first. The approved limit is one."
        if ((replicas == 0)); then
            [[ -z $machines ]] || stop PENDING "The previous GPU machine is still being removed" "Rerun once ./deployment/deploy.sh gpu status shows none. The approved limit is one."
            scale "$set" 1
        fi
        refused=""
        wait_for offered || stop PENDING "No GPU is available yet in $zone" "The machine may already be billed. Inspect: oc get machines -n $MACHINES. If AWS has no capacity, pause and try another zone."
        [[ -z $refused ]] || stop FAIL "AWS did not provide a GPU machine in $zone" "Inspect: oc describe machines -n $MACHINES. Often the quota or the capacity of the zone is missing. Then run ./deployment/deploy.sh gpu pause."
        report PASS "One GPU is available in $zone and billed until it is paused"
        mark_models "$STOP-"
        [[ -z $models ]] || report INFO "Models are starting. Check them with: ./deployment/deploy.sh validate --component platform-model-qwen3-8-27b"
        ;;
esac
finish
