#!/usr/bin/env bash
# Run one step that a component needs beside its manifests, in its own process and behind its own guard. The other commands call it.
# Arguments: <preflight|configure|validate|test> <component ID or bootstrap> [--plan | --deployed | --unasked]
#   preflight  A prerequisite that neither OLM nor Argo CD checks. Read-only. With --plan it may only name what it would check.
#   configure  What Git cannot declare. With --plan it only shows what it would do.
#   validate   What no status reports. Read-only. With --deployed it accepts paused GPU capacity.
#   test       A user outcome. Writes test data and removes it. With --unasked it belongs to a whole stage and spends no money at an external provider.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
kind=$1 id=$2
shift 2
library=gitops
[[ $id != bootstrap ]] || library=bootstrap
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/$library.sh"
begin
has_step "$kind" "$id" || stop FAIL "$id has no step $kind" "See deployment/lib/platform/ and deployment/tests/functional/."
if [[ $kind == test ]]; then
    # shellcheck source=/dev/null
    source "$root/deployment/tests/functional/$id.sh"
    incomplete="The functional test of $id did not complete, so it counts as skipped" # finish reports this unless the test has called completed.
fi
guard
"$(step_name "$kind" "$id")" "$@"
finish
