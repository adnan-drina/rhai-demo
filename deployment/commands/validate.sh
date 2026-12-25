#!/usr/bin/env bash
# Check deployed components. deploy.sh calls it for the commands validate and test. See deployment/README.md.
# Arguments: <validate|test> <stage directory> | --component <ID>... [--deployed] [--revision <release or commit SHA>] [--continued [--tested <subject>]]
#   validate           Read-only. Is everything ready?
#   test               When everything is ready, also run the functional tests. They write and remove their own test data.
#                      Only a complete profile, solution or demo can be validated. For any other target it says what passed.
#                      A solution or demo includes the complete Platform, which it builds on.
#   <stage directory>  Its ApplicationSet and every component of this stage and the earlier ones. --component checks only the named ones.
#   --deployed         Accept paused GPU capacity. This shows that the configuration is applied, not that the stage is ready.
#   --revision         Expect this release or this temporary pin instead of main.
#   --continued        Only for apply-stages.sh: the same command has already checked the files in Git, and for test it has just shown with validate that
#                      everything is ready. Neither is repeated.
#   --tested           Only for apply-stages.sh: the functional tests of this subject passed earlier in the same command, and nothing of it changed since.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin

selection="" directory="" mode="" functional="" wanted="" continued="" tested=""
case "${1:-}" in validate) ;; test) functional=true ;; *) bad_usage ;; esac
shift
while (($#)); do
    case "$1" in
        --deployed) mode=$1; shift ;;
        --continued) continued=true; shift ;;
        --tested) tested=${2:-}; shift 2 || bad_usage ;;
        --component) [[ ${2:-} =~ ^[a-z0-9-]+$ ]] || bad_usage; selection="$selection $2"; shift 2 ;;
        --revision) valid_revision "${2:-}" || bad_usage; wanted=$2; shift 2 ;;
        -*) bad_usage ;;
        *) [[ -z $directory ]] || bad_usage; directory=$1; shift ;;
    esac
done
if [[ (-z $selection && -z $directory) || (-n $selection && -n $directory) || (-n $mode && -n $functional) || (-n $continued && -z $directory) || (-n $tested && -z $continued) ]]; then bad_usage; fi
stage="" whole="" subject="the named components"
if [[ -n $directory ]]; then stage=$(stage_directory "$directory") || stop FAIL "$directory is not a stage" "See: ./deployment/deploy.sh help"; subject=${stage##*/}; fi

echo "Validate ·${stage:+ ${stage##*/}}$selection${functional:+ · with functional tests}${mode:+ · deployment only}"
[[ -n $continued ]] || check_git
for id in $selection; do component "$id" >/dev/null || stop FAIL "$id does not exist" "Name a component that a stage in Git deploys."; done
guard
intend "$wanted"
if [[ -n $stage ]]; then
    use_stage "$stage"
    selection=$(generated "$stage" | jq -r .name)
    whole=$(validates "$stage")
else
    deployed=$(deployed_stages) || stop PENDING "The ApplicationSets could not be read" "Resolve access, then rerun."
    # shellcheck disable=SC2086
    use_stage $deployed
fi
# shellcheck disable=SC2086
[[ -z $functional || -n $(with_test $selection) ]] || stop FAIL "No functional test covers this target, so nothing was tested" "Check whether it is ready with the command validate."
# A result says something about the published commit only if this checkout judges with the same files. While someone works on one component, a note is enough.
# shellcheck disable=SC2086
if [[ -z $expected ]]; then :
elif [[ -z $stage ]]; then check_inputs INFO "" $selection
elif has_commit "$expected"; then check_inputs FAIL "$stage" $selection
else report PENDING "This checkout does not have commit ${expected:0:12}" "Run: git fetch origin. Then review what changed."; fi
# shellcheck disable=SC2086
outside=$(outside_platform $selection)
if [[ -z $continued || -z $functional ]]; then
    # shellcheck disable=SC2086
    [[ -z $outside ]] || check_platform $mode
    [[ -z $stage ]] || check_set "$stage"
    for id in $selection; do
        echo "$id"
        # shellcheck disable=SC2086
        check_component "$id" $mode
    done
fi
((failed + pending == 0)) || finish
if [[ -n $functional ]]; then
    # shellcheck disable=SC2046
    [[ -z $outside || $tested == "$WHOLE_PLATFORM" ]] || functional_tests "the Platform" $(platform_components)
    # shellcheck disable=SC2086
    functional_tests "${whole:-$subject}" $selection
    ((failed + pending == 0)) || finish
    if [[ -n $whole ]]; then report PASS "Validated: the functional tests of $whole pass"; else
        report PASS "The functional tests of $subject pass"
        report INFO "This validates no profile or solution, because it covers only a part"
    fi
elif [[ -n $mode ]]; then report PASS "Deployed. This does not show that $subject can be used, because paused GPU capacity is accepted"
else
    report PASS "Ready: every check of $subject passes"
    report INFO "No functional test ran, so this does not show that users get what they need" "Run: ./deployment/deploy.sh test <target>"
fi
finish
