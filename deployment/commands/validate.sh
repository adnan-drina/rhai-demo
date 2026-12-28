#!/usr/bin/env bash
# Check deployed components. deploy.sh calls it for the commands validate and test. See deployment/README.md.
# Arguments: <validate|test> <stage directory> | --component <ID>... [--deployed] [--revision <release or commit SHA>]
#   validate    Read-only. Is everything ready?
#   test        When everything is ready, also run the functional tests and list which ones ran. They write and remove their own test data.
#   --deployed  Accept paused GPU capacity. This shows that the configuration is applied, not that anyone can use it.
#   --revision  Expect this release or this temporary pin instead of main.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin

stage="" ids="" mode="" functional="" wanted=""
case "${1:-}" in validate) ;; test) functional=true ;; *) bad_usage ;; esac
shift
while (($#)); do
    case "$1" in
        --deployed) mode=$1 ;;
        --component) ids="$ids ${2:?}"; shift ;;
        --revision) wanted=${2:-}; valid_revision "$wanted" || bad_usage; shift ;;
        -*) bad_usage ;;
        *) [[ -z $stage ]] || bad_usage; stage=$(stage_directory "$1") || bad_usage ;;
    esac
    shift
done
if [[ (-z $ids && -z $stage) || (-n $ids && -n $stage) || (-n $mode && -n $functional) ]]; then bad_usage; fi

echo "Validate ·${stage:+ ${stage##*/}}$ids${functional:+ · with functional tests}${mode:+ · deployment only}"
guard
follow "$wanted"
check_published INFO
# Components are judged as the cluster is configured, because a later stage can have given one another configuration.
if [[ -z $stage ]]; then
    stages=("$root"/gitops/platform/argocd/overlays/*)
    STAGE=${stages[${#stages[@]} - 1]#"$root"/}
else STAGE=$stage; fi
present=$(deployed_stage "$STAGE") || stop PENDING "The ApplicationSet could not be read" "Resolve access, then rerun."
if [[ $present == unknown ]]; then report FAIL "The stage of the cluster is unknown: its components and paths match no single stage in Git" "A person has to compare the ApplicationSet with the stages. See Another stage in deployment/README.md."
elif [[ -n $present && (-z $stage || $present > $stage) ]]; then STAGE=$present; fi
export STAGE
[[ -n $ids ]] || ids=$(components "$stage" | jq -r .name)
for id in $ids; do component_path "$id" >/dev/null || stop FAIL "$id is not deployed by ${STAGE##*/}" "Name a component of a deployed stage. See: ./deployment/deploy.sh status"; done

if [[ -n $stage ]]; then
    name=$(set_name "$stage")
    if live_set "$name" | jq -e --arg revision "$revision" '.spec.template.spec.source.targetRevision == $revision and all(.status.conditions[]?; .type != "ErrorOccurred" or .status != "True")' >/dev/null; then
        report PASS "The ApplicationSet $name follows ${revision#refs/heads/} without an error"
    else report FAIL "The ApplicationSet $name does not follow ${revision#refs/heads/} or reports an error" "Inspect: oc describe applicationset $name -n $INSTANCE_NS"; fi
fi
for id in $ids; do
    echo "$id"
    # shellcheck disable=SC2086
    check_component "$id" $mode
done
((failed + pending == 0)) || { [[ -z $functional ]] || report INFO "No functional test ran, because not everything is ready"; finish; }
if [[ -n $functional ]]; then
    succeeded="" unsuccessful="" unfinished="" without=""
    for id in $ids; do
        if ! has_step test "$id"; then without="$without $id"; continue; fi
        echo "$id · functional test"
        before="$failed $pending"
        # Nobody asked for this one by name, so a test must not spend money at an external provider.
        count_step test "$id" ${stage:+--unasked}
        case "$failed $pending" in "$before") succeeded="$succeeded $id" ;; "${before% *} "*) unfinished="$unfinished $id" ;; *) unsuccessful="$unsuccessful $id" ;; esac
    done
    echo "Functional tests"
    [[ -z $succeeded ]] || report PASS "Ran and passed:$succeeded"
    [[ -z $unsuccessful ]] || report FAIL "Ran and failed:$unsuccessful"
    [[ -z $unfinished ]] || report PENDING "Started but not completed:$unfinished"
    [[ -z $without ]] || report INFO "Nothing ran, because there is no test:$without"
    [[ -n $succeeded$unsuccessful$unfinished ]] || stop FAIL "No functional test covers this target, so nothing was tested" "See deployment/tests/functional/."
    report INFO "This accepts no profile. A person compares these results with its mandatory tests in gitops/platform/ARCHITECTURE.md"
elif [[ -n $mode ]]; then report PASS "Deployed. Paused GPU capacity is accepted, so this does not show that it can be used"
else report PASS "Ready. No functional test ran, so this does not show that users get what they need"; fi
finish
