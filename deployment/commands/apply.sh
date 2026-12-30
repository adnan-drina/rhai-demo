#!/usr/bin/env bash
# Deploy a module stage by stage up to the named one, then show whether it is ready. deploy.sh calls it. See deployment/README.md.
# Arguments: <stage directory> [--plan | [--only] [--test]] [--gpu <availability zone>] [--revision <release or commit SHA>]
#   --plan                  Show what would change. Writes nothing.
#   --only                  Only this stage. Everything in the one before it must be deployed.
#   --gpu                   Accept the cost of one GPU machine in this zone, which AWS bills until gpu pause. Without it, a new model stays stopped.
#   --revision              Follow a published release, or an approved temporary pin, instead of main.
#   --test                  At the end, also run the functional tests.
# Side effects: applies the ApplicationSet of each stage, approves the InstallPlans of the builds that Git pins and runs the configure step of a component if
#   it has one. Argo CD creates everything else and takes over only the resources in HANDOFFS. Between the Platform profiles it runs the functional tests.
#   Never forces anything. A rerun continues an interrupted run.
# Exit codes: 0 deployed, 1 failed, 2 waiting for a person or a rerun.
set -euo pipefail
# The object storage and the first start of a model need longer than ten minutes. A failure ends a wait at once.
WAIT_SECONDS=${WAIT_SECONDS:-1800}
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin

target="" plan_only="" only="" check=validate wanted="" GPU_ZONE=""
while (($#)); do
    case "$1" in
        --plan) plan_only=true ;;
        --only) only=true ;;
        --test) check=test ;;
        --gpu) GPU_ZONE=${2:-}; [[ $GPU_ZONE =~ ^[a-z0-9-]+$ ]] || bad_usage; shift ;;
        --revision) wanted=${2:-}; valid_revision "$wanted" || bad_usage; shift ;;
        -*) bad_usage ;;
        *) [[ -z $target ]] || bad_usage; target=$(stage_directory "$1") || bad_usage ;;
    esac
    shift
done
[[ -n $target ]] || bad_usage
module=${target%/*}
# The steps of the GPU workers and of the model read it.
[[ -z $GPU_ZONE || $module == gitops/platform/* ]] || bad_usage
export GPU_ZONE

echo "Deploy · ${target##*/}${plan_only:+ · plan only}"
# ---- Before the first write ----
"$BASH" "$root/deployment/commands/check-components.sh" >/dev/null 2>"$work/findings" || { cat "$work/findings"; stop FAIL "The components in Git are not valid" "Fix the findings above. Nothing was changed."; }
guard
code=0
"$BASH" "$root/deployment/commands/validate-bootstrap.sh" >"$work/bootstrap" 2>&1 || code=$?
((code == 0)) || { cat "$work/bootstrap"; stop "$(if ((code == 2)); then echo PENDING; else echo FAIL; fi)" "OpenShift GitOps is not ready" "Resolve the findings above, then rerun."; }
report PASS "OpenShift GitOps passes validation"
follow "$wanted"
check_published "$(if [[ -n $plan_only ]]; then echo INFO; else echo FAIL; fi)"
present=$(deployed_stage "$target") || stop PENDING "The ApplicationSet could not be read" "Resolve access, then rerun."
case "$present" in
    "") report INFO "Nothing of this module is deployed yet" ;;
    unknown) stop FAIL "The stage of the cluster is unknown: its components and paths match no single stage in Git" "A person has to compare the ApplicationSet with the stages. See Another stage in deployment/README.md. Nothing was changed." ;;
    *) report INFO "The cluster is at ${present##*/}" ;;
esac
[[ ! $present > $target ]] || stop FAIL "The cluster is at a later stage than ${target##*/}" "Use that stage. A deployment never removes or reverts a component."
[[ -z $GPU_ZONE ]] || gpu_zones | grep -xF -- "$GPU_ZONE" >/dev/null || report FAIL "No base worker runs in $GPU_ZONE, so no GPU worker can start there" "Choose a zone from: ./deployment/deploy.sh preflight"
((failed == 0)) || finish

# check_before <ID>: what must stop a stage while nothing of it has been written: resources of someone else, a second installation of its Operator,
# and its own prerequisites.
check_before() {
    local id=$1 kind name identity owner
    untracked "$id" >"$work/untracked" || { report FAIL "The resources of $id could not be read" "Resolve access, then rerun."; return; }
    while read -r kind name identity owner; do
        if [[ $owner != free ]] || ! grep -qxF -- "$identity" <<<"$HANDOFFS"; then
            report FAIL "$kind $name exists, but $id did not create it" "Identify its owner and agree a handoff. Nothing is adopted."
        else report INFO "Argo CD takes over $kind $name, which the product created"; fi
    done <"$work/untracked"
    while read -r name; do
        report FAIL "$name is already installed through another Subscription" "Identify its owner. An Operator is installed once."
    done < <(desired "$id" | jq -r --slurpfile all "$work/subscriptions" 'select(.kind == "Subscription") | . as $want | $all[0].items[]
        | select(.spec.name == $want.spec.name and ([.metadata.namespace, .metadata.name] != [$want.metadata.namespace, $want.metadata.name])) | .spec.name')
    ! has_step preflight "$id" || count_step preflight "$id" ${plan_only:+--plan}
}
read_list Subscription.v1alpha1.operators.coreos.com >"$work/subscriptions" || stop FAIL "Operator Subscriptions could not be read" "Resolve access, then rerun."

if [[ -n $plan_only ]]; then
    export STAGE=$target
    while read -r id <&4; do
        echo "$id"
        if generated "$id"; then report INFO "Its Application stays as it is"
        elif [[ $live == null ]]; then report INFO "Would create its Application"
        else report INFO "Would move its Application from $(jq -r '.spec.source | "\(.path) at \(.targetRevision)"' <<<"$live") to $(component_path "$id") at $revision"; fi
        check_before "$id"
        desired "$id" >"$work/want"
        code=0
        changed=$(differences "$work/want") || code=$?
        while read -r name; do [[ -z $name ]] || report INFO "Would create or change $name"; done <<<"$changed"
        ((code < 2)) || report INFO "Some resources cannot be compared before an earlier stage brings their API or project"
        while read -r _ _ build others; do report INFO "Installs $build${others:+ together with $others}, if it is not installed yet"; done < <(subscriptions "$id")
        ! has_step configure "$id" || count_step configure "$id" --plan
    done 4< <(components "$target" | jq -r .name)
    finish
fi

# ---- Deploy ----
status=""
synced() { generated "$id" && status=$(application_status <<<"$live") && [[ $status == "Synced "*" $expected" ]]; }
# settled: check the component until nothing is pending. A failure does not improve by waiting, except that Argo CD calls a model Degraded while it starts.
settled() {
    failed=0 pending=0
    degraded=PENDING check_component "$id" --deployed >"$work/readiness" 2>&1
    ((failed || !pending))
}
# start_component <ID>: Argo CD creates or updates it. All components of a stage start together.
start_component() {
    local id=$1
    wait_for generated "$id" || stop FAIL "The ApplicationSet did not generate Application $id" "Inspect: oc describe applicationset -n $INSTANCE_NS"
    # Argo CD looks at Git every few minutes. This asks it to look now.
    synced || oc --request-timeout=15s annotate application.argoproj.io "$id" -n "$INSTANCE_NS" argocd.argoproj.io/refresh=normal --overwrite >/dev/null 2>"$work/error" ||
        stop FAIL "Argo CD could not be asked to refresh $id" "Check permissions, then rerun."
}
# approve_operators: succeed when every Operator of the stage runs its pinned build. OLM holds each one back until its InstallPlan is approved. Every pass
# approves all that are due, so they install at the same time. No Operator needs another one of its own stage. $waiting describes the missing ones.
approve_operators() {
    local id
    waiting=""
    while read -r id <&4; do
        # shellcheck disable=SC2034 # operator_ready reads bundle.
        while read -r PACKAGE OPERATOR_NS pin bundle <&5; do
            operator_ready || waiting="$waiting${waiting:+; }$PACKAGE in $OPERATOR_NS ($last)"
        done 5< <(subscriptions "$id")
    done 4<"$work/order"
    [[ -z $waiting ]]
}
# finish_component <ID>: wait until it is synced, configure it and wait until it is ready. Its later sync waves wait for its Operator.
finish_component() {
    local id=$1 look="Inspect: oc describe applications.argoproj.io $1 -n $INSTANCE_NS"
    echo "$id"
    wait_for synced || stop FAIL "Application $id did not sync commit ${expected:0:12}: $status" "$look"
    if has_step configure "$id"; then
        local code=0
        "$BASH" "$root/deployment/commands/step.sh" configure "$id" || code=$?
        ((code == 0)) || stop "$(if ((code == 2)); then echo PENDING; else echo FAIL; fi)" "$id is not configured" "Resolve the finding above, then rerun."
    fi
    wait_for settled || true
    cat "$work/readiness"
    ((failed + pending == 0)) || stop INFO "Stopped at $id. What follows it is neither configured nor checked" "Follow the finding above, then rerun the same command. It continues here."
}

# The tests of the Foundation that no later stage affects. The others run again at the end: the model gets another gateway, and usage logs change the telemetry.
UNAFFECTED="platform-object-storage platform-nvidia-gpu-operator platform-mlflow"
previous="" tested=""
for stage in "$root/$module"/*; do
    stage=${stage#"$root"/}
    if [[ $stage < $present || (-n $only && $stage != "$target") ]]; then previous=$stage; continue; fi
    [[ -z $only || -z $previous || -n $present && ! $previous > $present ]] || stop PENDING "The stage before ${stage##*/} is not deployed" "Deploy without --stage, or deploy ${previous##*/} first."
    # Nothing of the second Platform profile starts before the functional tests of the first have passed, and those need a running GPU.
    # Otherwise walking up has waited for each stage. With --only nobody has, and an ApplicationSet shows only that the stage before was started.
    # A rerun of a started stage may repair it, so it checks neither.
    before=()
    if [[ $previous == *-openshift-ai-foundation && $present < $stage ]]; then before=(test "$root/$previous")
    elif [[ -n $only && -n $previous && $previous == "$present" ]]; then before=(validate "$root/$previous" --deployed); fi
    if ((${#before[@]})); then
        code=0
        "$BASH" "$root/deployment/commands/validate.sh" "${before[@]}" ${wanted:+--revision "$wanted"} >"$work/readiness" 2>&1 || code=$?
        [[ ${before[0]} == validate && $code == 0 ]] || { echo; cat "$work/readiness"; }
        ((code == 0)) || stop "$(if ((code == 2)); then echo PENDING; else echo FAIL; fi)" "${previous##*/} did not pass, so nothing of ${stage##*/} was started" "Resolve the findings above, then rerun."
        [[ ${before[0]} != test ]] || tested=$UNAFFECTED
        report PASS "${previous##*/} is $(if [[ -n $tested ]]; then echo tested; else echo deployed; fi)"
    fi
    printf '\nStage %s\n' "${stage##*/}"
    export STAGE=$stage
    # What a stage adds comes before what it changes, because an earlier component can report its state: OpenShift AI is not ready while EvalHub waits
    # for its credentials. Unchanged components count only where this run starts, because Git can have changed them since.
    if [[ -n $previous ]]; then components "$previous"; fi >"$work/previous"
    components "$stage" | jq -rs --slurpfile old "$work/previous" --arg all "$([[ $stage != "$present" ]] || echo true)" '
        (map(select(.name | IN($old[].name) | not)) + map(select((.name | IN($old[].name)) and ($all != "" or (. as $c | $old | index($c)) == null)))) | .[].name' >"$work/order"
    while read -r id <&4; do check_before "$id"; done 4<"$work/order"
    ((failed + pending == 0)) || stop INFO "Nothing of ${stage##*/} was started"
    render "$root/$stage" | jq -c --arg revision "$revision" '.spec.template.spec.source.targetRevision = $revision' >"$work/set"
    apply "$work/set" ApplicationSet
    while read -r id <&4; do start_component "$id"; done 4<"$work/order"
    wait_for approve_operators || stop FAIL "Not every Operator was ready in time: $waiting" "Inspect: oc get subscriptions,installplans,csv -n <namespace>. Then rerun the same command."
    while read -r id <&4; do finish_component "$id"; done 4<"$work/order"
    report PASS "Deployed: ${stage##*/}"
    [[ $stage != "$target" ]] || break
    previous=$stage
done

# ---- Deployed is not ready, and ready is not verified. The last lines say which of them this is. ----
echo
# A result counts only within this run and for the same commit. It is not stored, so a rerun and the command test always run every test.
[[ $check == test && $(published "$revision") == "$expected" ]] || tested=""
code=0
"$BASH" "$root/deployment/commands/validate.sh" "$check" "$target" ${wanted:+--revision "$wanted"} ${tested:+--tested "$tested"} || code=$?
finished=true
exit "$code"
