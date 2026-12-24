#!/usr/bin/env bash
# Check the Kueue Operator. Read-only. A Kueue instance exists only after OpenShift AI Core.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$here/../../../../../deployment/scripts/components.sh"
guard
check_operators gitops/01-enterprise-ai-platform/infrastructure/compute/kueue kueues.kueue.openshift.io
finish
