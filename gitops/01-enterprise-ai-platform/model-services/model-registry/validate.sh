#!/usr/bin/env bash
# Check demo-registry, its database, the Model Catalog and the registered models. Read-only.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
# shellcheck source=../../../../deployment/scripts/registry.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/registry.sh"
check_database "$REGISTRIES" demo-registry-database
check_ready "The registry" ModelRegistry.v1beta1.modelregistry.opendatahub.io demo-registry "$REGISTRIES" Available
workloads=$(read_list Deployment.v1.apps "$REGISTRIES") || workloads='{"items":[]}'
check_workloads "The registry project" '["demo-registry", "model-catalog"]' "$workloads" "$REGISTRIES" starting
if forward "$REGISTRIES" deployment/demo-registry 8080; then
    while IFS= read -r model <&3; do
        IFS=$'\t' read -r name version uri < <(jq -r '[.name, .version, .uri] | @tsv' <<<"$model")
        known=""
        found=$(registered "$model") && read -r _ _ known <<<"$found" || true
        if [[ $known == "$uri" ]]; then report PASS "$name, version $version is registered with the approved artifact"
        elif [[ -n $known ]]; then report FAIL "$name, version $version is registered with another artifact" "Compare it with registered-models.yaml before anyone deploys it."
        else report PENDING "$name, version $version is not registered completely" "Rerun deploy.sh --component platform-model-registry."; fi
    done 3< <(approved_models)
else
    report PENDING "demo-registry could not be reached" "Inspect: oc get pods -n $REGISTRIES"
fi
finish
