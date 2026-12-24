#!/usr/bin/env bash
# Create the credentials of the MLflow database. Normally called by the shared deploy.sh.
# Usage: configure.sh [--plan]
# Side effects: creates one Secret if it does not exist. It is not a manifest, because Git holds no credentials. Exit codes: 0 done, 1 failed.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
ensure_database redhat-ods-applications mlflow-database mlflow "${1:-}"
finish
