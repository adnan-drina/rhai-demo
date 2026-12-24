#!/usr/bin/env bash
# Check the Connectivity Link Operator. Read-only. Kuadrant, the gateway and policies follow after OpenShift AI Core.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the root validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../deployment/scripts/components.sh
source "$here/../../../../deployment/scripts/components.sh"
guard
check_operators gitops/01-enterprise-ai-platform/governance/maas-operators kuadrants.kuadrant.io kuadrantcontrolplanes.kuadrant.io authpolicies.kuadrant.io ratelimitpolicies.kuadrant.io tokenratelimitpolicies.kuadrant.io
finish
