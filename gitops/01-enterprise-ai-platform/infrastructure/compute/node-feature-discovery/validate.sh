#!/usr/bin/env bash
# Check the Node Feature Discovery Operator, its discovery pods and the hardware labels. Read-only.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../../deployment/scripts/components.sh"
guard
check_operators gitops/01-enterprise-ai-platform/infrastructure/compute/node-feature-discovery nodefeaturediscoveries.nfd.openshift.io
nodes=$(read_list Node | jq -c '[.items[].metadata.labels | {gpu: has("cluster-api/accelerator"),
    labelled: any(keys[]; startswith("feature.node.kubernetes.io/")),
    nvidia: (.["feature.node.kubernetes.io/pci-10de.present"] == "true"),
    worker: has("node-role.kubernetes.io/worker")}]') || stop PENDING "Nodes could not be read" "Resolve access, then rerun."
IFS=$'\t' read -r workers bare gpus unseen < <(jq -r '[(map(select(.worker)) | length), (map(select(.worker and (.labelled | not))) | length),
    (map(select(.gpu)) | length), (map(select(.gpu and (.nvidia | not))) | length)] | @tsv' <<<"$nodes")
if ((bare)); then report PENDING "$bare of $workers worker(s) have no hardware labels" "Inspect: oc get pods -n openshift-nfd -o wide"; else
    report PASS "All $workers workers have hardware labels"; fi
if ((unseen)); then report PENDING "$unseen of $gpus GPU worker(s) are not recognized as NVIDIA" "Allow a few minutes after a node starts. Inspect: oc get pods -n openshift-nfd -o wide"
elif ((gpus)); then report PASS "All $gpus GPU worker(s) are recognized as NVIDIA"
else report INFO "No GPU worker is running, so GPU discovery is unproven"; fi
finish
