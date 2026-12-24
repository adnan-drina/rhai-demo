#!/usr/bin/env bash
# Check the Cluster Observability, OpenTelemetry and Tempo Operators. Read-only. OpenShift AI Core decides which signals they collect.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../deployment/scripts/components.sh
source "$here/../../../../deployment/scripts/components.sh"
guard
check_operators gitops/01-enterprise-ai-platform/observability/operators monitoringstacks.monitoring.rhobs thanosqueriers.monitoring.rhobs \
    perses.perses.dev persesdashboards.perses.dev opentelemetrycollectors.opentelemetry.io instrumentations.opentelemetry.io tempomonolithics.tempo.grafana.com
finish
