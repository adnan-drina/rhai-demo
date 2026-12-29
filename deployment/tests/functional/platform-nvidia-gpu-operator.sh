#!/usr/bin/env bash
# Functional test of platform-nvidia-gpu-operator. Run it with: ./deployment/deploy.sh test --component platform-nvidia-gpu-operator
# Prove that CUDA works on the approved GPU. The test of platform-observability shows its metrics. Reads the result of the CUDA workload that the Operator itself runs on each new node.
# Side effects: none. Needs a running GPU.
test_platform_nvidia_gpu_operator() {
    NS=nvidia-gpu-operator PRODUCT=NVIDIA-RTX-PRO-6000-Blackwell-Server-Edition
    IFS=$'\t' read -r node product gpus < <(read_list Node | jq -r '[.items[] | select(.metadata.labels["cluster-api/accelerator"] == "nvidia-rtxpro6000")][0] // empty
        | [.metadata.name, .metadata.labels["nvidia.com/gpu.product"] // "unknown", .status.allocatable["nvidia.com/gpu"] // "0"] | @tsv') || stop PENDING "No GPU worker is running" "Start one with ./deployment/deploy.sh gpu resume, after approval of the cost."
    [[ $gpus == 1 && $product == "$PRODUCT"* ]] || stop FAIL "The GPU worker offers $gpus GPU(s) of the type $product" "Expected one $PRODUCT. Run: ./deployment/deploy.sh validate --component platform-nvidia-gpu-operator"
    report PASS "The GPU worker offers one $product"
    pods=$(read_list Pod "$NS" | jq -c --arg node "$node" '[.items[] | select(.spec.nodeName == $node)]') || stop PENDING "The pods of the GPU Operator could not be read" "Resolve access, then rerun."
    jq -e '[.[] | select(.metadata.labels.app == "nvidia-cuda-validator")] | sort_by(.metadata.creationTimestamp) | last
        | .status.phase == "Succeeded" and any(.status.initContainerStatuses[]?; .name == "cuda-validation" and .state.terminated.exitCode == 0)' <<<"$pods" >/dev/null ||
        stop FAIL "NVIDIA’s CUDA workload has not succeeded on this node" "Inspect: oc get pods -n $NS -o wide, then the log of nvidia-operator-validator."
    report PASS "NVIDIA’s CUDA workload succeeded on this node"
    completed
}
