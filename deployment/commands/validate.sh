#!/usr/bin/env bash
# Check deployed components. deploy.sh calls it for the commands validate and test. See deployment/README.md.
# Arguments: <validate|test> <stage directory> | --component <ID>... [--deployed] [--revision <release or commit SHA>] [--tested "<ID>..."]
#   validate    Read-only. Is everything ready?
#   test        When everything is ready, also run the functional tests and list which ones ran. They write and remove their own test data.
#   --deployed  Accept paused GPU capacity. This shows that the configuration is applied, not that anyone can use it.
#   --revision  Expect this release or this temporary pin instead of main.
#   --tested    Only for apply.sh: these functional tests passed earlier in the same run and stay valid, so they do not run again.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin

# The mandatory functional tests of the two profiles, from Acceptance in gitops/platform/ARCHITECTURE.md. The owner decides about them.
FOUNDATION_TESTS="platform-object-storage platform-nvidia-gpu-operator platform-observability platform-mlflow platform-model-qwen3-8-27b"
MAAS_TESTS="platform-maas platform-model-publication platform-mcp-servers"

stage="" ids="" mode="" functional="" wanted="" tested=""
case "${1:-}" in validate) ;; test) functional=true ;; *) bad_usage ;; esac
shift
while (($#)); do
    case "$1" in
        --deployed) mode=$1 ;;
        --component) ids="$ids ${2:?}"; shift ;;
        --tested) tested=${2:?}; shift ;;
        --revision) wanted=${2:-}; valid_revision "$wanted" || bad_usage; shift ;;
        -*) bad_usage ;;
        *) [[ -z $stage ]] || bad_usage; stage=$(stage_directory "$1") || bad_usage ;;
    esac
    shift
done
if [[ (-z $ids && -z $stage) || (-n $ids && -n $stage) || (-n $mode && -n $functional) || (-n $tested && -z $functional) ]]; then bad_usage; fi

echo "Validate ·${stage:+ ${stage##*/}}$ids${functional:+ · with functional tests}${mode:+ · deployment only}"
guard
follow "$wanted"
check_published INFO
# Components are judged as the cluster is configured, because a later stage can have given one another configuration.
# judge_as <stage>: set STAGE to the stage that the cluster has of this module, unless the one that was asked for is later.
judge_as() {
    local present
    STAGE=$1
    present=$(deployed_stage "$1") || stop PENDING "The ApplicationSet could not be read" "Resolve access, then rerun."
    if [[ $present == unknown ]]; then report FAIL "The stage of the cluster is unknown: its components and paths match no single stage in Git" "A person has to compare the ApplicationSet with the stages. See Another stage in deployment/README.md."
    elif [[ -n $present && (-z $stage || $present > $stage) ]]; then STAGE=$present; fi
}
export STAGE=""
targets="" # "<ID> <STAGE>" of each component. A single component can belong to any module.
[[ -z $stage ]] || { judge_as "$stage"; ids=$(components "$stage" | jq -r .name); }
for id in $ids; do
    if [[ -z $stage ]]; then
        last=$(module_with "$id") || stop FAIL "Git has no component $id" "See: ./deployment/deploy.sh status"
        [[ ${STAGE%/*} == "${last%/*}" ]] || judge_as "$last"
    fi
    in_stage "$id" || stop FAIL "$id is not deployed by ${STAGE##*/}" "Name a component of a deployed stage. See: ./deployment/deploy.sh status"
    targets="$targets${targets:+$'\n'}$id $STAGE"
done

if [[ -n $stage ]]; then
    name=$(set_name "$stage")
    if live_set "$name" | jq -e --arg revision "$revision" '.spec.template.spec.source.targetRevision == $revision and all(.status.conditions[]?; .type != "ErrorOccurred" or .status != "True")' >/dev/null; then
        report PASS "The ApplicationSet $name follows ${revision#refs/heads/} without an error"
    else report FAIL "The ApplicationSet $name does not follow ${revision#refs/heads/} or reports an error" "Inspect: oc describe applicationset $name -n $INSTANCE_NS"; fi
fi
while read -r id STAGE <&4; do
    echo "$id"
    # shellcheck disable=SC2086
    check_component "$id" $mode
done 4<<<"$targets"
((failed + pending == 0)) || { [[ -z $functional ]] || report INFO "No functional test ran, because not everything is ready"; finish; }
if [[ -n $functional ]]; then
    succeeded="" unsuccessful="" unfinished="" without=""
    while read -r id STAGE <&4; do
        if ! has_step test "$id"; then without="$without $id"; continue; fi
        [[ " $tested " != *" $id "* ]] || continue
        echo "$id · functional test"
        # Nobody asked for this one by name, so a test must not spend money at an external provider.
        count_step test "$id" ${stage:+--unasked}
        case $step_code in 0) succeeded="$succeeded $id" ;; 2) unfinished="$unfinished $id" ;; *) unsuccessful="$unsuccessful $id" ;; esac
    done 4<<<"$targets"
    mandatory="" missing=""
    if [[ $stage == gitops/platform/* ]]; then
        [[ ${stage##*/} < 06-openshift-ai-foundation ]] || mandatory=$FOUNDATION_TESTS
        [[ ${stage##*/} < 10-models-as-a-service ]] || mandatory="$mandatory $MAAS_TESTS"
    fi
    for id in $mandatory; do [[ " $tested$succeeded$unsuccessful$unfinished " == *" $id "* ]] || missing="$missing $id"; done
    echo "Functional tests"
    [[ -z $succeeded ]] || report PASS "Passed:$succeeded"
    [[ -z $tested ]] || report PASS "Passed earlier in this deployment, and nothing changed for them since: $tested"
    [[ -z $unsuccessful ]] || report FAIL "Failed:$unsuccessful"
    [[ -z $unfinished ]] || report PENDING "Not completed:$unfinished"
    [[ -z $missing ]] || report FAIL "Mandatory for this profile, but did not run:$missing" "Restore the test in deployment/tests/functional/ and the component in its stage."
    [[ -z $without ]] || report INFO "Nothing ran, because there is no test:$without"
    [[ -n $succeeded$unsuccessful$unfinished ]] || stop FAIL "No functional test covers this target, so nothing was tested" "See deployment/tests/functional/."
    report INFO "Still open for a person: the acceptance of the profile in gitops/platform/ARCHITECTURE.md. No command decides it"
elif [[ -n $mode ]]; then report PASS "Deployed. Paused GPU capacity is accepted, so this does not show that it can be used"
else report PASS "Ready. No functional test ran, so this does not show that users get what they need"; fi
finish
