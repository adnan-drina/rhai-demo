#!/usr/bin/env bash
# Check that cert-manager is ready, because the Kueue Operator needs it. Read-only. deploy.sh runs it before the first write.
# Exit codes: 0 passed, 1 failed.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$here/../../../../../deployment/scripts/components.sh"
guard
ready=$(read_list Deployment.v1.apps cert-manager | jq -r '[.items[] | select(.metadata.name | IN("cert-manager", "cert-manager-webhook", "cert-manager-cainjector"))
    | select((.status.availableReplicas // 0) >= 1)] | length') || stop FAIL "cert-manager could not be read" "Resolve access, then rerun."
if [[ $ready == 3 ]]; then
    report PASS "cert-manager, its webhook and its CA injector are available"
else
    report FAIL "Only $ready of 3 cert-manager workloads are available" "RHDP supplies cert-manager. Agree its owner before installing or changing it."
fi
finish
