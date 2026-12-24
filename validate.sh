#!/usr/bin/env bash
# Check deployed components and everything they require. Read-only. See deployment/README.md.
# Usage: ./validate.sh --component <ID>... [--readiness]
#   --readiness  Check only what dependent components need.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/deployment/scripts/components.sh"

selection="" mode=""
while (($#)); do
    if [[ $1 == --readiness ]]; then mode=$1; shift
    elif [[ $1 == --component && ${2:-} =~ ^[a-z0-9-]+$ ]]; then selection="$selection $2"; shift 2
    else selection=""; break; fi
done
if [[ -z $selection ]]; then echo "Usage: ${0##*/} --component <ID>... [--readiness]" >&2; finished=true; exit 1; fi

echo "Validate ·$selection · read-only"
# shellcheck disable=SC2086
resolve $selection
guard
while IFS=$'\t' read -r id dir <&4; do
    echo "$id"
    # shellcheck disable=SC2086
    check_component "$id" "$dir" $mode
done 4<"$work/plan"
finish
