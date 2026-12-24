#!/usr/bin/env bash
# Check EvalHub, its database, providers, collections and the evaluation project. Read-only. Runs no evaluation.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
check_database evalhub evalhub-database
check_ready EvalHub EvalHub.v1.trustyai.opendatahub.io evalhub evalhub
missing=$(desired gitops/01-enterprise-ai-platform/model-services/evaluation | jq -c 'select(.kind == "EvalHub")' | compare |
    jq -r '((.want.spec.providers - (.live.status.activeProviders // [])) + (.want.spec.collections - (.live.status.activeCollections // []))) | join(", ")') || missing=unreadable
if [[ -z $missing ]]; then report PASS "Every selected provider and collection is active"; else
    report PENDING "Providers or collections are not active: $missing" "Inspect: oc describe evalhub evalhub -n evalhub"; fi
# EvalHub binds its service account in every project with the tenant label.
bindings=$(read_list RoleBinding.v1.rbac.authorization.k8s.io model-evaluation | jq '[.items[] | select(any(.subjects[]?; .kind == "ServiceAccount" and .namespace == "evalhub"))] | length') || bindings=0
if ((bindings)); then report PASS "EvalHub has prepared the project model-evaluation"; else
    report PENDING "EvalHub has not prepared the project model-evaluation" "Check its label evalhub.trustyai.opendatahub.io/tenant."; fi
finish
