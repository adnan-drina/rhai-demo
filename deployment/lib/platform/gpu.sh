#!/usr/bin/env bash
# GPU workers and their GPUs. The command gpu uses the same functions to pause and resume them.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

MACHINES=openshift-machine-api

# gpu_sets <MachineSet list>: the GPU MachineSets of this project.
gpu_sets() {
    jq -c '[.items[] | select(.metadata.labels["app.kubernetes.io/managed-by"] == "rhai-demo" and .metadata.labels["app.kubernetes.io/component"] == "platform-gpu-workers")]' <<<"$1"
}

# gpu_paused: nobody requests a GPU worker, as after gpu pause and before the first gpu resume. A requested worker that offers no GPU is a problem of the
# infrastructure and never counts as paused. Neither do MachineSets that are missing or cannot be read.
gpu_paused() {
    local all
    all=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") && gpu_sets "$all" | jq -e 'length > 0 and all((.spec.replicas // 0) == 0)' >/dev/null
}
# stopped_models: a JSON list of "<namespace>/<name>" of the models that a person stopped, as gpu pause does, and that report nothing else as the reason.
# Empty while a GPU is requested. A model that nobody stopped or that has another problem is never in it, so it stays a finding.
stopped_models() {
    local models
    if gpu_paused && models=$(read_list LLMInferenceService.v1alpha2.serving.kserve.io); then
        jq -c '[.items[] | select(.metadata.annotations["serving.kserve.io/stop"] == "true" and any(.status.conditions[]?; .type == "Ready" and .reason == "Stopped"))
            | "\(.metadata.namespace)/\(.metadata.name)"]' <<<"$models"
    else echo '[]'; fi
}

# wanted_sets <MachineSet list>: one MachineSet per line for each zone that has base workers, always with zero replicas.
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
        | "\($cluster)-gpu-\($base.placement.availabilityZone)" as $name
        | {apiVersion: "machine.openshift.io/v1beta1", kind: "MachineSet",
           metadata: {name: $name, namespace: "openshift-machine-api",
               labels: (.metadata.labels + {"app.kubernetes.io/managed-by": "rhai-demo", "app.kubernetes.io/component": "platform-gpu-workers"})},
           spec: {replicas: 0,
               selector: {matchLabels: {"machine.openshift.io/cluster-api-cluster": $cluster, "machine.openshift.io/cluster-api-machineset": $name}},
               template: {
                   metadata: {labels: (.spec.template.metadata.labels + {"machine.openshift.io/cluster-api-machineset": $name})},
                   spec: {
                       metadata: {labels: {"cluster-api/accelerator": $s.accelerator, "node-role.kubernetes.io/gpu": ""}},
                       taints: [{key: $s.taint, effect: "NoSchedule"}],
                       providerSpec: {value: (($base | del(.capacityReservationId)) + {
                           instanceType: $s.instanceType,
                           blockDevices: [{ebs: {encrypted: true, volumeSize: ($s.volumeGiB | tonumber), volumeType: "gp3"}}]})}}}}}' <<<"$1"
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
configure_platform_gpu_workers() {
    live=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") || stop FAIL "MachineSets could not be read" "Resolve access, then rerun."
    wanted=$(wanted_sets "$live") || stop FAIL "The GPU MachineSets could not be derived" "Check instance/settings.yaml."
    [[ -n $wanted ]] || stop FAIL "No AWS MachineSet with base workers to derive GPU workers from" "Confirm how this cluster provisions machines."
    while IFS= read -r want <&3; do
        name=$(jq -r .metadata.name <<<"$want")
        zone=$(jq -r .spec.template.spec.providerSpec.value.placement.availabilityZone <<<"$want")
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
    finish
}

# The GPU MachineSets and their nodes. AWS quota and capacity are not visible from the cluster.
validate_platform_gpu_workers() {
    live=$(read_list MachineSet.v1beta1.machine.openshift.io "$MACHINES") || stop PENDING "MachineSets could not be read" "Resolve access, then rerun."
    wanted=$(wanted_sets "$live") || stop FAIL "The GPU MachineSets could not be derived" "Check instance/settings.yaml."
    [[ -n $wanted ]] || stop FAIL "No AWS MachineSet with base workers to derive GPU workers from" "Confirm how this cluster provisions machines."
    while IFS= read -r want <&3; do
        zone=$(jq -r .spec.template.spec.providerSpec.value.placement.availabilityZone <<<"$want")
        case "$(set_state "$want" "$live")" in
            current) report PASS "The GPU MachineSet for $zone matches Git" ;;
            absent) report PENDING "No GPU MachineSet for $zone" "Deploy its stage again." ;;
            *) report FAIL "The GPU MachineSet for $zone differs from Git" "Find out what changed it. After an upgrade of the base workers, pause GPU capacity and deploy its stage again." ;;
        esac
    done 3<<<"$wanted"
    requested=$(gpu_sets "$live" | jq '[.[].spec.replicas // 0] | add // 0')
    nodes=$(read_list Node | jq '[.items[] | select(.metadata.labels["cluster-api/accelerator"] != null)
        | select(any(.status.conditions[]; .type == "Ready" and .status == "True"))] | length') || nodes=unreadable
    if [[ $nodes == unreadable ]]; then report PENDING "Nodes could not be read" "Resolve access, then rerun."
    elif ((requested > 1)); then report FAIL "$requested GPU workers are requested, and the approved limit is one" "Run ./deployment/deploy.sh gpu pause."
    elif ((requested && nodes >= requested)); then report PASS "$nodes GPU worker(s) Ready"
    elif ((requested)); then report PENDING "$nodes of $requested GPU worker(s) Ready" "Allow about 15 minutes. Inspect: oc get machines -n $MACHINES. Check AWS quota and capacity."
    elif [[ ${1:-} == --deployed ]]; then report INFO "GPU capacity is paused"
    else report PENDING "GPU capacity is paused" "Start it with ./deployment/deploy.sh gpu resume, after approval of the cost."; fi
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
