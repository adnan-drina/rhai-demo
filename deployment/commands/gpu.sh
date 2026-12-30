#!/usr/bin/env bash
# Show, pause or resume GPU capacity. Pause it before every shutdown of the environment and whenever the GPU is not needed.
# Arguments: status | pause [--candidate] | resume [--candidate] --zone <availability zone> --accept-cost
# With --candidate only the worker and the models of an evaluation count, and the promoted model keeps running. A plain pause ends both, a plain resume never starts it.
# Side effects: status has none. pause stops the private models of this project, then removes the GPU machines. resume starts one machine, which AWS bills
#   until it is paused, then starts the models. Model definitions, registry entries and data stay. Reruns are safe.
# Exit codes: 0 done, 1 failed, 2 pending.
set -euo pipefail
# Machines and drivers need longer than Operators.
WAIT_SECONDS=${WAIT_SECONDS:-1800}
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin

action=${1:-} zone="" accepted="" worker="" option=""
[[ $action =~ ^(status|pause|resume)$ ]] || bad_usage
shift
while (($#)); do
    if [[ $1 == --zone && ${2:-} =~ ^[a-z0-9-]+$ ]]; then zone=$2; shift 2
    elif [[ $1 == --accept-cost ]]; then accepted=true; shift
    elif [[ $1 == --candidate && $action != status ]]; then worker=candidate option=" --candidate"; shift
    else bad_usage; fi
done
if [[ $action == resume && (-z $zone || -z $accepted) ]]; then echo "A GPU costs money until you pause it. Name the zone with --zone and accept the cost with --accept-cost." >&2; finished=true; exit 1; fi
if [[ $action != resume && -n $zone$accepted ]]; then bad_usage; fi
[[ $action != resume ]] || worker=${worker:-main}

echo "GPU capacity · $action$option"
guard
# read_state: of the chosen worker, or of both, our MachineSets, their Machines as "<name> <MachineSet> <phase> <node>", our models as "<namespace> <name> <stopped>" and running pods that hold one of their GPUs as "<namespace>/<name>".
read_state() {
    local all pods
    all=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") && sets=$(gpu_sets "$all" "$worker") || return 1
    machines=$(gpu_machines "$sets") || return 1
    models=$(read_resource CustomResourceDefinition.v1.apiextensions.k8s.io llminferenceservices.serving.kserve.io) || return 1
    if [[ $models == null ]]; then models=""; else
        models=$(read_list LLMInferenceService.v1alpha2.serving.kserve.io | jq -r --arg stop "$STOP" --arg worker "$worker" --arg queue "$CANDIDATE_QUEUE" '.items[]
            | select($worker == "" or (.metadata.labels["kueue.x-k8s.io/queue-name"] == $queue) == ($worker == "candidate"))
            | select((.metadata.annotations["argocd.argoproj.io/tracking-id"] // "") | startswith("platform-model-"))
            | "\(.metadata.namespace) \(.metadata.name) \(.metadata.annotations[$stop] // "false")"') || return 1
    fi
    pods=$(read_list Pod) || return 1
    # On a machine that AWS stopped nothing runs, and its pods cannot end. So they hold no GPU, and a pause does not wait for them.
    holders=$(jq -r --arg machines "$machines" '($machines | split("\n") | map(split(" ") | select(.[2] != "Stopped") | .[3])) as $nodes | .items[] | select((.spec.nodeName // "none" | IN($nodes[])) and (.status.phase | IN("Succeeded", "Failed") | not))
        | select(any(.spec.containers[]; .resources.limits["nvidia.com/gpu"] != null)) | "\(.metadata.namespace)/\(.metadata.name)"' <<<"$pods")
}
read_state || stop FAIL "GPU capacity could not be read" "Resolve access, then rerun."
[[ $sets != "[]" ]] || stop PENDING "This project has no such GPU MachineSets yet" "$(if [[ $worker == candidate ]]; then echo "Deploy the stage prepare-candidate."; else echo "Deploy the stage that adds platform-gpu-workers."; fi)"

mark_models() { # mark_models <annotation change>
    local namespace name _
    while read -r namespace name _ <&3; do
        [[ -n $name ]] || continue
        guard
        oc --request-timeout=15s annotate llminferenceservices.serving.kserve.io "$name" -n "$namespace" "$1" --overwrite >/dev/null 2>"$work/error" ||
            stop FAIL "The model $name could not be changed" "Check permissions, then rerun."
    done 3<<<"$models"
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
        while IFS= read -r set; do
            report INFO "$(place_of "$set"): $(jq -r '"\(.status.readyReplicas // 0) of \(.spec.replicas // 0)"' <<<"$set") requested GPU worker(s) ready"
        done < <(jq -c '.[]' <<<"$sets")
        while read -r name _ phase _; do
            if [[ $phase == Stopped ]]; then report INFO "The GPU machine $name is stopped at AWS. See Return after a shutdown in deployment/README.md"
            elif [[ $phase == Failed ]]; then report INFO "AWS did not provide the GPU machine $name. It can still arrive and be billed until ./deployment/deploy.sh gpu pause"
            elif [[ -n $name ]]; then report INFO "AWS bills the GPU machine $name ($phase)"; fi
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
        while read -r name <&3; do [[ -z $name ]] || gpu_scale "$name" 0; done 3< <(jq -r '.[] | select((.spec.replicas // 0) > 0) | .metadata.name' <<<"$sets")
        wait_for removed || stop PENDING "GPU machines still exist: $(cut -d " " -f1,3 <<<"$machines" | paste -sd "," -)" "They are billed until they are gone. Rerun until this passes. If one stays, inspect: oc describe machines -n $MACHINES"
        report PASS "$(if [[ $worker == candidate ]]; then echo "The candidates are stopped and their GPU machine is gone. The promoted model was not touched"; else echo "Models are stopped and no GPU machine is left"; fi)"
        ;;
    resume)
        gpu_start "$zone" "$sets"
        refused=""
        wait_for offered || stop PENDING "No GPU is available yet in $zone" "The machine may already be billed. Inspect: oc get machines -n $MACHINES. If AWS has no capacity, pause and try another zone."
        [[ -z $refused ]] || stop FAIL "AWS did not provide a GPU machine in $zone" "Inspect: oc describe machines -n $MACHINES. Often the quota or the capacity of the zone is missing. OpenShift can keep asking, and AWS bills a machine that arrives later. Run ./deployment/deploy.sh gpu pause$option before you choose another zone."
        report PASS "One GPU is available in $zone and billed until it is paused"
        mark_models "$STOP-"
        while read -r _ name _; do
            [[ -z $name ]] || report INFO "$name is starting. Check it with: ./deployment/deploy.sh validate --component platform-model-$name"
        done <<<"$models"
        ;;
esac
finish
