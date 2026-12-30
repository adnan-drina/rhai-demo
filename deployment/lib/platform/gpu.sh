#!/usr/bin/env bash
# GPU workers and their GPUs. The command gpu uses the same functions to pause and resume them.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

MACHINES=openshift-machine-api
STOP=serving.kserve.io/stop
CANDIDATE_QUEUE=gpu-candidate # The queue of a candidate says which worker it uses.

# The promoted model and a candidate each have a worker and a queue of their own, so neither can take the GPU of the other. The node label tells them apart.
# gpu_sets <MachineSet list> [main|candidate]: the GPU MachineSets of this project, all or only those of one worker.
gpu_sets() {
    jq -c --arg worker "${2:-}" '[.items[] | select(.metadata.labels["app.kubernetes.io/managed-by"] == "rhai-demo" and .metadata.labels["app.kubernetes.io/component"] == "platform-gpu-workers")
        | select($worker == "" or ((.spec.template.spec.metadata.labels["cluster-api/accelerator"] // "" | endswith("-candidate")) == ($worker == "candidate")))]' <<<"$1"
}

# gpu_zones: the zones with base workers, one per line. Only there a GPU worker can start.
gpu_zones() {
    read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES" | jq -r '[.items[] | select(.metadata.labels["app.kubernetes.io/managed-by"] != "rhai-demo"
        and .spec.template.metadata.labels["machine.openshift.io/cluster-api-machine-role"] == "worker") | .spec.template.spec.providerSpec.value.placement.availabilityZone] | unique[]'
}
# gpu_paused [candidate]: nobody requests this GPU worker, as after gpu pause and before the first gpu resume. A requested worker that offers no GPU is a problem of the
# infrastructure and never counts as paused. Neither do MachineSets that are missing or cannot be read.
gpu_paused() {
    local all
    all=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") && gpu_sets "$all" "${1:-main}" | jq -e 'length > 0 and all((.spec.replicas // 0) == 0)' >/dev/null
}
# gpu_machines <GPU MachineSets>: their Machines as "<name> <MachineSet> <phase> <node>". A MachineSet no longer counts a Machine that is being removed,
# but AWS still bills it. OpenShift deletes the Machine only after its instance is gone. A stop of the environment also stops the instance, and its Machine still says Running.
# If AWS has no capacity, the Machine stays Provisioning, because OpenShift keeps asking. Only the condition MachineCreation shows the refusal, which counts as Failed here.
gpu_machines() {
    read_list Machine.v1beta1.machine.openshift.io "$MACHINES" | jq -r --argjson sets "$1" '($sets | map(.metadata.name)) as $names | .items[]
        | .metadata.labels["machine.openshift.io/cluster-api-machineset"] as $set | select($set | IN($names[]))
        | (.status.nodeRef == null and any(.status.providerStatus.conditions[]?; .type == "MachineCreation" and .status == "False")) as $refused
        | "\(.metadata.name) \($set) \(if .metadata.deletionTimestamp then "Deleting" elif .status.providerStatus.instanceState == "stopped" then "Stopped" elif $refused then "Failed" else .status.phase // "Pending" end) \(.status.nodeRef.name // "-")"'
}
gpu_scale() { # gpu_scale <MachineSet> <replicas>
    guard
    oc --request-timeout=15s scale machinesets.machine.openshift.io "$1" -n "$MACHINES" --replicas="$2" >/dev/null 2>"$work/error" ||
        stop FAIL "A GPU MachineSet could not be scaled" "Check permissions, then rerun."
}
# gpu_start <zone> <GPU MachineSets of one worker>: request one GPU machine, which AWS bills from then on. Sets $set. Only with a cost that a person accepted, and never a second one.
gpu_start() {
    local replicas machines
    read -r set replicas < <(jq -r --arg zone "$1" '.[] | select(.spec.template.spec.providerSpec.value.placement.availabilityZone == $zone)
        | "\(.metadata.name) \(.spec.replicas // 0)"' <<<"$2") || stop FAIL "No GPU MachineSet for $1" "Choose a zone from: ./deployment/deploy.sh gpu status"
    jq -e --arg name "$set" 'all(.metadata.name == $name or (.spec.replicas // 0) == 0)' <<<"$2" >/dev/null ||
        stop FAIL "Another zone already has a GPU worker" "Pause it first. The approved limit is one for each kind of worker."
    ((replicas == 0)) || return 0
    machines=$(gpu_machines "$2") || stop FAIL "The GPU machines could not be read" "Resolve access, then rerun."
    [[ -z $machines ]] || stop PENDING "The previous GPU machine is still being removed" "Rerun once ./deployment/deploy.sh gpu status shows none. The approved limit is one for each kind of worker."
    gpu_scale "$set" 1
}
# stopped_models [candidate]: a JSON list of "<namespace>/<name>" of the models that a person stopped, as gpu pause does, and that report nothing else as the reason.
# Empty while their GPU is requested. With candidate, only candidates count. A model that nobody stopped, that has another problem or whose status does not
# describe its present configuration is never in it, so it stays a finding.
stopped_models() {
    local models worker paused=""
    for worker in ${1:-main candidate}; do ! gpu_paused "$worker" || paused="$paused $worker"; done
    if [[ -n $paused ]] && models=$(read_list LLMInferenceService.v1alpha2.serving.kserve.io); then
        jq -c --arg paused "$paused" --arg queue "$CANDIDATE_QUEUE" '[.items[]
            | select((if .metadata.labels["kueue.x-k8s.io/queue-name"] == $queue then "candidate" else "main" end) | IN($paused | split(" ")[]))
            | select(.metadata.annotations["serving.kserve.io/stop"] == "true" and .status.observedGeneration == .metadata.generation
                and any(.status.conditions[]?; .type == "Ready" and .reason == "Stopped"))
            | "\(.metadata.namespace)/\(.metadata.name)"]' <<<"$models"
    else echo '[]'; fi
}

# wanted_sets <MachineSet list>: one MachineSet per line for each zone that has base workers, always with zero replicas. With candidateAccelerator in the
# settings there is a second one for each zone, of the same type.
# Network, image, identity and tags come from the base workers, because they differ for each cluster and must stay out of Git.
wanted_sets() {
    local settings
    settings=$(desired platform-gpu-workers | jq -c 'select(.kind == "ConfigMap") | .data') || return 1
    jq -c --argjson s "$settings" '
        [.items[] | select(.metadata.labels["app.kubernetes.io/managed-by"] != "rhai-demo"
            and ((.metadata.annotations["machine.openshift.io/GPU"] // "0") | tonumber) == 0
            and .spec.template.metadata.labels["machine.openshift.io/cluster-api-machine-role"] == "worker"
            and .spec.template.spec.providerSpec.value.kind == "AWSMachineProviderConfig")]
        | group_by(.spec.template.spec.providerSpec.value.placement.availabilityZone) | map(sort_by(.metadata.name)[0]) | .[]
        | .metadata.labels["machine.openshift.io/cluster-api-cluster"] as $cluster
        | .spec.template.spec.providerSpec.value as $base
        | (["", $s.accelerator], (if $s.candidateAccelerator then ["candidate-", $s.candidateAccelerator] else empty end)) as [$kind, $accelerator]
        | "\($cluster)-gpu-\($kind)\($base.placement.availabilityZone)" as $name
        | {apiVersion: "machine.openshift.io/v1beta1", kind: "MachineSet",
           metadata: {name: $name, namespace: "openshift-machine-api",
               labels: (.metadata.labels + {"app.kubernetes.io/managed-by": "rhai-demo", "app.kubernetes.io/component": "platform-gpu-workers"})},
           spec: {replicas: 0,
               selector: {matchLabels: {"machine.openshift.io/cluster-api-cluster": $cluster, "machine.openshift.io/cluster-api-machineset": $name}},
               template: {
                   metadata: {labels: (.spec.template.metadata.labels + {"machine.openshift.io/cluster-api-machineset": $name})},
                   spec: {
                       metadata: {labels: {"cluster-api/accelerator": $accelerator, "node-role.kubernetes.io/gpu": ""}},
                       taints: [{key: $s.taint, effect: "NoSchedule"}],
                       providerSpec: {value: (($base | del(.capacityReservationId)) + {
                           instanceType: $s.instanceType,
                           blockDevices: [{ebs: {encrypted: true, volumeSize: ($s.volumeGiB | tonumber), volumeType: "gp3"}}]})}}}}}' <<<"$1"
}

# place_of <wanted MachineSet>: its zone, and whether it is for candidates.
place_of() {
    jq -r '.spec.template.spec | .providerSpec.value.placement.availabilityZone + (if .metadata.labels["cluster-api/accelerator"] | endswith("-candidate") then " (candidate)" else "" end)' <<<"$1"
}
# set_state <wanted MachineSet> <MachineSet list>: absent, foreign, current or different. Replicas do not count, because the command gpu controls them.
set_state() {
    jq -r --argjson want "$1" '
        def covers($w): if ($w | type) == "object" and type == "object" then . as $l | all($w | keys[]; . as $k | $l[$k] | covers($w[$k]))
            elif ($w | type) == "array" and type == "array" then . as $l | ($w | length) == length and all(range($w | length); . as $i | $l[$i] | covers($w[$i]))
            else . == $w end;
        [.items[] | select(.metadata.name == $want.metadata.name)][0]
        | if . == null then "absent" elif .metadata.labels["app.kubernetes.io/component"] != "platform-gpu-workers" then "foreign"
          elif covers($want | del(.spec.replicas)) then "current" else "different" end' <<<"$2"
}

# Create the GPU MachineSets, one for each zone with base workers.
# Side effects: creates MachineSets with zero replicas, so no instance starts and nothing is billed. They are not manifests, because subnets,
#   images and identities belong to one cluster. Changes a MachineSet only while it has zero replicas, and nothing on a rerun.
#   Only with apply --gpu <zone> it then requests one machine there, which AWS bills until gpu pause.
configure_platform_gpu_workers() {
    live=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") || stop FAIL "MachineSets could not be read" "Resolve access, then rerun."
    wanted=$(wanted_sets "$live") || stop FAIL "The GPU MachineSets could not be derived" "Check instance/settings.yaml."
    [[ -n $wanted ]] || stop FAIL "No AWS MachineSet with base workers to derive GPU workers from" "Confirm how this cluster provisions machines."
    while IFS= read -r want <&3; do
        name=$(jq -r .metadata.name <<<"$want")
        zone=$(place_of "$want")
        replicas=$(jq -r --arg name "$name" '[.items[] | select(.metadata.name == $name)][0].spec.replicas // 0' <<<"$live")
        case "$(set_state "$want" "$live")" in
            current) [[ ${1:-} == --plan ]] || report PASS "The GPU MachineSet for $zone matches Git"; continue ;;
            foreign) report FAIL "Another MachineSet uses the name for GPU workers in $zone" "Identify its owner. Nothing is adopted."; continue ;;
            different) if ((replicas)); then
                report FAIL "The GPU MachineSet for $zone differs from Git and has $replicas machine(s)" "Run ./deployment/deploy.sh gpu pause, then rerun."
                continue
            fi ;;
        esac
        if [[ ${1:-} == --plan ]]; then report INFO "Would write the GPU MachineSet for $zone with zero replicas"; continue; fi
        echo "$want" >"$work/set"
        apply "$work/set" MachineSet
        report PASS "Wrote the GPU MachineSet for $zone with zero replicas"
    done 3<<<"$wanted"
    if [[ -n ${GPU_ZONE:-} ]] && ((failed == 0)); then
        if [[ ${1:-} == --plan ]]; then report INFO "Would start one GPU machine in $GPU_ZONE, unless one runs there. AWS bills it until gpu pause"; finish; fi
        live=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") || stop FAIL "MachineSets could not be read" "Resolve access, then rerun."
        gpu_start "$GPU_ZONE" "$(gpu_sets "$live" main)"
        report PASS "One GPU machine is requested in $GPU_ZONE. AWS bills it until ./deployment/deploy.sh gpu pause"
    fi
    finish
}

# The GPU MachineSets and their nodes. AWS quota and capacity are not visible from the cluster.
validate_platform_gpu_workers() {
    live=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") || stop PENDING "MachineSets could not be read" "Resolve access, then rerun."
    wanted=$(wanted_sets "$live") || stop FAIL "The GPU MachineSets could not be derived" "Check instance/settings.yaml."
    [[ -n $wanted ]] || stop FAIL "No AWS MachineSet with base workers to derive GPU workers from" "Confirm how this cluster provisions machines."
    while IFS= read -r want <&3; do
        zone=$(place_of "$want")
        case "$(set_state "$want" "$live")" in
            current) report PASS "The GPU MachineSet for $zone matches Git" ;;
            absent) report PENDING "No GPU MachineSet for $zone" "Deploy its stage again." ;;
            *) report FAIL "The GPU MachineSet for $zone differs from Git" "Find out what changed it. After an upgrade of the base workers, pause GPU capacity and deploy its stage again." ;;
        esac
    done 3<<<"$wanted"
    for worker in main candidate; do
        sets=$(gpu_sets "$live" "$worker") option="" kind="GPU worker"
        if [[ $worker == candidate ]]; then
            [[ $sets != "[]" ]] || continue
            option=" --candidate" kind="GPU worker for candidates"
        fi
        requested=$(jq '[.[].spec.replicas // 0] | add // 0' <<<"$sets")
        nodes=$(read_list Node | jq --argjson sets "$sets" '[.items[] | select(.metadata.labels["cluster-api/accelerator"] | IN($sets[].spec.template.spec.metadata.labels["cluster-api/accelerator"]))
            | select(any(.status.conditions[]; .type == "Ready" and .status == "True"))] | length') || nodes=unreadable
        if [[ $nodes == unreadable ]]; then report PENDING "Nodes could not be read" "Resolve access, then rerun."
        elif ((requested > 1)); then report FAIL "$requested machines are requested as $kind, and the approved limit is one" "Run ./deployment/deploy.sh gpu pause$option."
        elif ((requested && nodes >= requested)); then report PASS "$nodes $kind Ready"
        elif ((requested)) && gpu_machines "$sets" | grep -q ' Failed '; then
            report FAIL "AWS did not provide the $kind" "Inspect: oc describe machines -n $MACHINES. Often the quota or the capacity of the zone is missing. OpenShift can keep asking, and AWS bills a machine that arrives later. Run ./deployment/deploy.sh gpu pause$option before you choose another zone."
        elif ((requested)); then report PENDING "$nodes of $requested $kind Ready" "Allow about 15 minutes. Inspect: oc get machines -n $MACHINES. Check AWS quota and capacity."
        elif [[ $worker == candidate ]]; then report INFO "The $kind is paused. Only an evaluation needs it"
        elif [[ ${1:-} == --deployed ]]; then report INFO "GPU capacity is paused"
        else report PENDING "GPU capacity is paused" "Start it with ./deployment/deploy.sh gpu resume, after approval of the cost."; fi
    done
    finish
}

# Each GPU worker offers its GPU. The ClusterPolicy can be ready without that, because the Operator serves only nodes that Node Feature Discovery labelled.
validate_platform_nvidia_gpu_operator() {
    read -r nodes serving total < <(read_list Node | jq -r '[.items[] | select(.metadata.labels["cluster-api/accelerator"] != null) | (.status.allocatable["nvidia.com/gpu"] // "0") | tonumber]
        | "\(length) \(map(select(. > 0)) | length) \(add // 0)"') || stop PENDING "Nodes could not be read" "Resolve access, then rerun."
    if ((nodes == 0)) && ! gpu_paused; then
        report PENDING "No GPU worker is running, although GPU capacity is not paused" "Run: ./deployment/deploy.sh gpu status. Then inspect: oc get machines -n $MACHINES"
    elif ((nodes == 0)); then
        if [[ ${1:-} == --deployed ]]; then report INFO "No GPU worker is running, so the driver is unproven"; else
            report PENDING "No GPU worker is running, so the driver is unproven" "Start one with ./deployment/deploy.sh gpu resume, after approval of the cost."; fi
    elif ((serving == nodes)); then report PASS "$total GPU(s) allocatable on $nodes GPU worker(s)"
    else report PENDING "$serving of $nodes GPU worker(s) offer a GPU" "The driver can need 20 minutes on a new node. Inspect: oc get pods -n nvidia-gpu-operator -o wide, and the node labels of Node Feature Discovery"; fi
    finish
}
