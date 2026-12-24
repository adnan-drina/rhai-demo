#!/usr/bin/env bash
# Check MLflow, its database and its bucket. Read-only. tests/functional.sh proves tracking and artifacts.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
check_database redhat-ods-applications mlflow-database
bucket=$(read_resource ObjectBucketClaim.v1alpha1.objectbucket.io mlflow-artifacts redhat-ods-applications | jq -r '.status.phase // "absent"') || bucket=unreadable
if [[ $bucket == Bound ]]; then report PASS "The artifact bucket is bound"; else report PENDING "The artifact bucket is $bucket" "Inspect: oc describe obc mlflow-artifacts -n redhat-ods-applications"; fi
check_ready MLflow MLflow.v1.mlflow.opendatahub.io mlflow "" Available
finish
