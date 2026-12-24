#!/usr/bin/env bash
# Functions for the GPU MachineSets, shared by gpu.sh and platform-gpu-workers. Source it after components.sh. It changes nothing by itself.

MACHINES=openshift-machine-api
GPU_DIR=gitops/01-enterprise-ai-platform/infrastructure/compute/gpu-workers

# gpu_sets <MachineSet list>: the GPU MachineSets of this project.
gpu_sets() {
    jq -c '[.items[] | select(.metadata.labels["app.kubernetes.io/managed-by"] == "rhai-demo" and .metadata.labels["app.kubernetes.io/component"] == "platform-gpu-workers")]' <<<"$1"
}

# wanted_sets <MachineSet list>: one MachineSet per line for each zone that has base workers, always with zero replicas.
# Network, image, identity and tags come from the base workers, because they differ for each cluster and must stay out of Git.
wanted_sets() {
    local settings
    settings=$(desired "$GPU_DIR" | jq -c 'select(.kind == "ConfigMap") | .data') || return 1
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

# set_state <wanted MachineSet> <MachineSet list>: absent, foreign, current or different. Replicas do not count, because gpu.sh controls them.
set_state() {
    jq -r --argjson want "$1" '
        def covers($w): if ($w | type) == "object" and type == "object" then . as $l | all($w | keys[]; . as $k | $l[$k] | covers($w[$k]))
            elif ($w | type) == "array" and type == "array" then . as $l | ($w | length) == length and all(range($w | length); . as $i | $l[$i] | covers($w[$i]))
            else . == $w end;
        [.items[] | select(.metadata.name == $want.metadata.name)][0]
        | if . == null then "absent" elif .metadata.labels["app.kubernetes.io/component"] != "platform-gpu-workers" then "foreign"
          elif covers($want | del(.spec.replicas)) then "current" else "different" end' <<<"$2"
}
