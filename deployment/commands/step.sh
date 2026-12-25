#!/usr/bin/env bash
# Run one step that a component needs beside its manifests, in its own process and behind its own guard. The other commands call it.
# Arguments: <preflight|configure|validate|test> <component ID or bootstrap> [--plan | --deployed]
#   preflight  What OLM does not check before the installation. Read-only.
#   configure  What Git cannot declare. With --plan it only shows what it would do.
#   validate   What no status reports. Read-only. With --deployed it accepts paused GPU capacity.
#   test       A user outcome. Writes test data and removes it.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
kind=$1 id=$2
shift 2
library=gitops
[[ $id != bootstrap ]] || library=bootstrap
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/$library.sh"
begin
file=$(step_file "$kind" "$id") || stop FAIL "$id has no step $kind" "See deployment/lib/platform/ and deployment/tests/functional/."
# shellcheck source=/dev/null
source "$file"
guard
"$(step_name "$kind" "$id")" "$@"
finish
