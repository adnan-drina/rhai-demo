#!/usr/bin/env bash
# Deploy one stage of a module through its ApplicationSet. deploy.sh and apply-stages.sh call it. See deployment/README.md.
# Arguments: <stage directory> [--plan | --approve-install-plan <build>... --take-over <name>...] [--revision <release or commit SHA>] [--test] [--through <stage directory>] [--continued [--tested <subject>]]
#   <stage directory>       It includes all earlier stages.
#   --plan                  Show what would change. Writes nothing.
#   --approve-install-plan  Approve the InstallPlan of exactly this build, if Git pins it.
#   --take-over             Manage what exists already in place. Argo CD may take over default-dsci and odh-dashboard-config, and the ApplicationSet
#                           an Application that this project registered directly. Each only while nothing else owns it.
#   --revision              Follow a published release instead of main, for every Application of the module. A commit SHA is a temporary pin, which the
#                           owner approves for one purpose under ADR 0017.
#   --test                  Allow the functional tests of what this stage builds on. Nothing of a next profile, a solution or a demo starts without them.
#   --through               This stage is part of a deployment up to that one, whose approvals may belong to a later stage.
#   --continued             Only for apply-stages.sh: the same command has just deployed the stage before this one. A component that it checked completely,
#                           that this stage does not change and that Argo CD still reports as Synced and Healthy only shows again what Argo CD cannot see.
#   --tested                Only for apply-stages.sh: the functional tests of this subject passed at an earlier stage of the same command.
#
# Side effects: applies the ApplicationSet, approves the InstallPlans you name and runs the configure step of a component if it has one.
# Argo CD creates everything else.
# Never deletes or forces anything, and adopts only what you name. Reruns are safe and continue an interrupted run.
# Exit codes: 0 deployed, 1 failed, 2 waiting for a person or a rerun. Deployed is not ready: paused GPU capacity is accepted. validate shows readiness.
set -euo pipefail
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin

directory="" plan_only="" approve="" take_over="" wanted="" tests="" through="" continued="" tested=""
while (($#)); do
    case "$1" in
        --plan) plan_only=true; shift; continue ;;
        --test) tests=true; shift; continue ;;
        --continued) continued=true; shift; continue ;;
        --tested) tested=${2:-}; shift 2 || bad_usage; continue ;;
        --through) through=$(stage_directory "$root/${2:-}") || bad_usage; shift 2; continue ;;
        -*) [[ ${2:-} =~ ^[a-z0-9][a-zA-Z0-9.-]*$ ]] || bad_usage ;;
        *) [[ -z $directory ]] || bad_usage; directory=$1; shift; continue ;;
    esac
    case "$1" in
        --approve-install-plan) approve="$approve $2" ;;
        --take-over) take_over="$take_over $2" ;;
        --revision) wanted=$2; valid_revision "$wanted" || bad_usage ;;
        *) bad_usage ;;
    esac
    shift 2
done
if [[ -z $directory || (-n $plan_only && -n $approve$take_over$tests$continued) || (-n $tested && -z $continued) ]]; then bad_usage; fi
stage=$(stage_directory "$directory") || stop FAIL "$directory is not a stage" "See: ./deployment/deploy.sh help"

echo "Deploy · ${stage##*/}${plan_only:+ · plan only}"
# ---- Git ----
[[ -n $continued ]] || check_git
use_stage "$stage"
set_name=$(render "$root/$stage" | jq -r .metadata.name)
generated "$stage" | jq -r .name >"$work/plan"
# Stages continue each other in the order of their names.
# A stage that carries the name of a profile completes it. What follows needs the whole profile.
earlier="" complete=""
for at in "$root/${stage%/*}"/*; do
    [[ $at != "$root/$stage" ]] || break
    earlier=${at#"$root"/}
    [[ -z $(profile "$earlier") ]] || complete=$earlier
done
pins=" " allowed=" "
# The stage of this run decides which names a person may approve. Each stage uses only its own.
while read -r id <&4; do
    pins="$pins$(subscriptions "$id" | cut -d ' ' -f3 | tr '\n' ' ')"
    allowed="$allowed$id $(sed -n "s|^$id:.*/||p" <<<"$HANDOFFS" | tr '\n' ' ')"
done 4< <(generated "${through:-$stage}" | jq -r .name)
sed 's/^/  /' "$work/plan"
for build in $approve; do
    [[ $pins == *" $build "* ]] || stop FAIL "No component of this deployment pins $build" "Approve only a build that Git pins. Nothing was changed."
done
for name in $take_over; do
    [[ $allowed == *" $name "* ]] || stop FAIL "No component of this deployment may take over $name" "The project owner approves each such resource. Nothing was changed."
done

# ---- Before the first write: the target, Argo CD, ownership, earlier stages and each component’s own prerequisites. ----
guard
code=0
"$BASH" "$root/deployment/commands/validate-bootstrap.sh" >"$work/bootstrap" 2>&1 || code=$?
if ((code)); then
    cat "$work/bootstrap"
    if ((code == 2)); then stop PENDING "OpenShift GitOps is not ready" "Resolve the findings above, then rerun."; fi
    stop FAIL "OpenShift GitOps does not pass validation" "Resolve the findings above, then rerun."
fi
report PASS "OpenShift GitOps passes validation"
intend "$wanted"
[[ -n $expected ]] || stop PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
# Argo CD reads GitHub, so a commit that exists only here would leave the Applications without a source.
has_commit "$expected" || stop PENDING "This checkout does not have commit ${expected:0:12}" "Run: git fetch origin. Then review what changed."
render "$root/$stage" | jq -c --arg revision "$revision" '.spec.template.spec.source.targetRevision = $revision' >"$work/set"
all_subscriptions=$(read_list Subscription.v1alpha1.operators.coreos.com) || stop FAIL "Operator Subscriptions could not be read" "Resolve access, then rerun."
# OLM copies some builds into every namespace. Only the originals count.
oc --request-timeout=15s get ClusterServiceVersion.v1alpha1.operators.coreos.com -A -l '!olm.copiedFrom' -o json 2>"$work/error" |
    jq -c '[.items[] | select(.metadata.labels["olm.copiedFrom"] == null) | .metadata | {name, namespace}]' >"$work/builds" ||
    stop FAIL "Installed Operator builds could not be read" "Resolve access, then rerun."

# needs_person <finding> <action>: a plan shows it, and a deployment waits for it.
needs_person() { if [[ -n $plan_only ]]; then report INFO "$@"; else report PENDING "$@"; fi; }
# check_set_before: the live ApplicationSet is ours, and this stage keeps everything that it already deploys.
check_set_before() {
    local dropped at
    if ! compare <"$work/set" >"$work/set.compared"; then report FAIL "The ApplicationSet $set_name could not be read" "Resolve access, then rerun."; return; fi
    [[ $(judge <"$work/set.compared") != foreign* ]] || report FAIL "Another ApplicationSet named $set_name exists" "Identify its owner and agree a handoff. Nothing is adopted."
    # A later stage can also give a component another directory, and going back would undo that.
    for at in "$root/${stage%/*}"/*; do [[ ${at##*/} > ${stage##*/} ]] && generated "${at#"$root"/}"; done >"$work/later" || true
    dropped=$(jq -r --slurpfile later "$work/later" 'def elements: [.spec.generators[]?.list.elements[]?]; (.want | elements) as $want
        | [.live | elements[] | . as $e | select(($want | map(.name) | index($e.name)) == null
            or (($want | index($e)) == null and any($later[]; {name, path} == $e))) | .name] | join(", ")' "$work/set.compared")
    [[ -z $dropped ]] || report FAIL "The cluster is at a later stage, which also deploys or changes $dropped" "Use that stage. A deployment never removes or reverts a component."
    # Applying Git restores changed settings but leaves added ones in place, so a rerun cannot fix those.
    jq -e "$SETTINGS"'.live == null or ((.live.spec * .want.spec | settings) == (.want.spec | settings))' "$work/set.compared" >/dev/null ||
        report FAIL "The ApplicationSet $set_name has settings that Git does not contain" "Find out who added them, then remove them. A deployment does not."
}
# check_application <ID>: absent, generated by our ApplicationSet, or registered directly by this project and named for the takeover.
check_application() {
    local id=$1 live origin
    live=$(live_application "$id") || { report FAIL "Application $id could not be read" "Resolve access, then rerun."; return; }
    if [[ $live == null ]]; then
        echo "$id" | tee -a "$work/missing" >>"$work/starting"
        [[ -z $plan_only ]] || report INFO "Would create Application $id"
        return
    fi
    origin=$(jq -r --arg set "$set_name" --argjson git "$(component "$id")" --arg revision "$revision" "$SETTINGS"'
        def shared: settings | del(.source.path);
        if any(.metadata.ownerReferences[]?; .controller == true and .kind == "ApplicationSet" and .name == $set) then
            if .spec.source.path == $git.path and .spec.source.targetRevision == $revision then "current"
            else "changes \(.spec.source | "\(.path) at \(.targetRevision)") to \($git.path) at \($revision)" end
        elif (.metadata.ownerReferences // []) == [] and (.metadata.finalizers // []) == [] and .metadata.labels["app.kubernetes.io/managed-by"] == "rhai-demo"
            and .metadata.annotations["argocd.argoproj.io/tracking-id"] == null and (.spec | shared) == ($git.spec | shared)
        then "\(.spec.source | "\(.path) at \(.targetRevision)") to \($git.path) at \($revision)" else "foreign" end' <<<"$live")
    case "$origin" in
        current | changes*)
            # Another configuration starts something, and so does the rerun after an interruption. Another revision alone does not.
            jq -e --arg path "$(component_path "$id")" '.spec.source.path == $path and .status.sync.status == "Synced" and .status.operationState.phase == "Succeeded"' <<<"$live" >/dev/null ||
                echo "$id" >>"$work/starting"
            [[ $origin == current ]] || echo "$id" >>"$work/moving"
            [[ -z $plan_only ]] || if [[ $origin == current ]]; then report INFO "Unchanged: Application $id"; else report INFO "Would update Application $id from ${origin#changes }"; fi ;;
        foreign) report FAIL "Another Application named $id exists" "Identify its owner and agree a handoff. Nothing is adopted." ;;
        *)
            echo "$id" >>"$work/starting"
            if [[ " $take_over " != *" $id "* ]]; then
                needs_person "Application $id was registered directly. The ApplicationSet would move it from $origin" "Review it, then deploy with: --take-over $id"
            elif [[ $(application_status <<<"$live") != "Synced Healthy "* || $(jq -r .status.operationState.phase <<<"$live") == Running ]]; then
                report PENDING "Application $id cannot be handed over, because it is not Synced and Healthy or still synchronizes" "Resolve that first. Nothing was changed."
            else report INFO "The ApplicationSet takes over Application $id and moves it from $origin"; fi ;;
    esac
}
# check_before <ID>: findings that must stop the run while nothing has been written.
check_before() {
    local id=$1 kind name identity elsewhere allowed change code=0
    if ! desired "$id" | compare >"$work/$id.compared"; then
        report FAIL "The resources of $id could not be read" "Resolve access, then rerun."
        return
    fi
    check_application "$id"
    # What this stage changes in the configuration of a resource that Argo CD already manages.
    if [[ -n $plan_only ]]; then
        while IFS=$'\t' read -r kind name change; do report INFO "Would change $kind $name: $change"; done < <(jq -r "$CHANGES"'select(.live.metadata.annotations["argocd.argoproj.io/tracking-id"] != null)
            | [changed_fields | "\(.field) to \(.new | tojson) (now \(if .old == null then "unset" else .old | tojson end))"] as $all | select($all != []) | [.want.kind, .want.metadata.name, ($all | join(", "))] | @tsv' "$work/$id.compared")
    fi
    # Argo CD would take over an existing resource without asking.
    while read -r kind name identity; do
        # No answer means that no takeover is approved or that something else owns the resource.
        IFS=$'\t' read -r allowed change < <(handoff "$id" "$identity" <"$work/$id.compared") || true
        if [[ -z $allowed ]]; then
            report FAIL "$kind $name exists, but $id did not create it" "Identify its owner and agree a handoff. Nothing is adopted."
        elif [[ " $take_over " == *" $name "* ]]; then
            report INFO "Argo CD takes over $kind $name, which OpenShift AI created, and sets ${change:-nothing new}"
        else
            needs_person "$kind $name exists and was created by OpenShift AI. Argo CD would set ${change:-nothing new}" "Review it, then deploy with: --take-over $name"
        fi
    done < <(untracked "$id" <"$work/$id.compared")
    while read -r name elsewhere; do
        report FAIL "$name is already installed through a Subscription in $elsewhere" "Identify its owner. An Operator is installed once."
    done < <(jq -r --argjson all "$all_subscriptions" 'select(.want.kind == "Subscription") | .want as $want | $all.items[]
        | select(.spec.name == $want.spec.name and (.metadata.namespace != $want.metadata.namespace or .metadata.name != $want.metadata.name))
        | "\(.spec.name) \(.metadata.namespace)"' "$work/$id.compared")
    # A new Subscription could take over a build that has none, or install a second copy beside it.
    while read -r name elsewhere; do
        report FAIL "$name is already installed in $elsewhere without a Subscription that Git defines" "Identify its owner and what it still manages. A deployment does not remove it."
    done < <(jq -r --slurpfile builds "$work/builds" 'select(.want.kind == "Subscription") | . as $pair | .want.spec.startingCSV as $pin | $builds[0][]
        | select((.name | startswith(($pin | split(".")[0]) + ".")) and (.namespace != $pair.want.metadata.namespace or $pair.live == null))
        | "\(.name) \(.namespace)"' "$work/$id.compared")
    if step_file preflight "$id" >/dev/null; then
        run_step preflight "$id" || code=$?
        case $code in 0) ;; 2) pending=$((pending + 1)) ;; *) failed=$((failed + 1)) ;; esac
    fi
}
# before_start: what must be ready and validated before this stage starts something. "platform" for a solution or demo, or the stage of the last complete
# profile. Nothing while the stage starts nothing beyond that. An Application that is taken over or that an interrupted run left unfinished also counts
# as a start. No evidence is stored, so every run that starts something shows it again.
before_start() {
    local id
    while read -r id <&4; do
        if [[ -n $(outside_platform "$id") ]]; then echo platform; return; fi
        [[ -n $complete ]] || continue
        if ! generated "$complete" | jq -se --argjson new "$(component "$id")" 'any(.name == $new.name and .path == $new.path)' >/dev/null; then echo "$complete"; return; fi
    done 4<"$work/starting"
}
# current: the ApplicationSet has generated this Application with the path and the revision of this run.
current() { live=$(live_application "$id") && [[ $live != null && -z $(mismatch "$id" <<<"$live") && $(jq -r .spec.source.targetRevision <<<"$live") == "$revision" ]]; }
synced() {
    current || { status="not as Git defines it"; return 1; }
    status=$(application_status <<<"$live")
    [[ $status == "Synced "*" $expected" ]]
}
# settled: Argo CD reports the Application as Git defines it, Synced and Healthy at the expected commit and without an error. That is enough only for a
# component that this run has checked completely and that nothing changed since. Argo CD also calls resources healthy that it has no rule for.
settled() { synced && [[ $status == "Synced Healthy $expected" ]]; }
# as_deployed <ID>: judge a component with the directory that the live ApplicationSet lists for it.
as_deployed() {
    component "$1" >/dev/null # This lists the components of the stage.
    jq -c --arg id "$1" --slurpfile set "$work/set.compared" 'if .name == $id
        then (first($set[0].live.spec.generators[]?.list.elements[]? | select(.name == $id) | .path) // .path) as $path | .path = $path | .spec.source.path = $path else . end' "$work/components" >"$work/as-deployed" && mv "$work/as-deployed" "$work/components"
}
# check_earlier: something new starts only when every earlier stage is deployed. What follows a complete profile, and every solution or demo, also needs
# the one below to be ready and to pass its functional tests. Creating Applications in order would not prove that.
check_earlier() {
    local id at absent="" mode check gate below="" ids live status run_revision=$revision run_expected=$expected
    local revision=$revision expected=$expected
    : >"$work/earlier"
    [[ -z $earlier ]] || generated "$earlier" | jq -r .name >"$work/earlier"
    while read -r id; do if grep -qxF -- "$id" "$work/missing"; then absent="$absent $id"; fi; done <"$work/earlier"
    gate=$(before_start)
    if [[ $gate == platform ]]; then below=$WHOLE_PLATFORM; elif [[ -n $gate ]]; then below=$(profile "$gate"); fi
    if [[ -n $plan_only ]]; then
        if [[ -n $absent ]]; then
            absent=""
            for at in "$root/${stage%/*}"/*; do absent="$absent, ${at##*/}"; [[ $at != "$root/$stage" ]] || break; done
            report INFO "Stages in this order: ${absent#, }. Each waits until the one before it is deployed"
        fi
        [[ -z $gate ]] || report INFO "This stage follows $below. Before anything new starts, that must be ready with a running GPU and pass its functional tests, which run only with --test"
        [[ $gate != platform || -z $(missing_from_platform) ]] || report INFO "The Platform is incomplete. Git does not deploy these parts yet: $(missing_from_platform)"
        return
    fi
    if [[ -n $absent ]]; then report PENDING "Earlier stages are not deployed:$absent" "Deploy them first. Without --stage the command does that by itself."; return; fi
    live=$(jq -c .live "$work/set.compared")
    # Nothing new, or an interrupted run that already applied its ApplicationSet. The deployment below then checks every component in order.
    if [[ -z $gate ]]; then
        [[ $(<"$work/missing")$(<"$work/moving") != "" ]] || return 0
        ! jq -e '[.live, .want] | map([.spec.template.spec.source.targetRevision, .spec.generators[]?.list.elements]) | .[0] == .[1]' "$work/set.compared" >/dev/null || return 0
    fi
    # An earlier stage of this command has already shown what this one builds on.
    [[ -z $gate || -z $tested || $below != "$tested" ]] || gate=""
    # Their present revision defines the earlier components of this module.
    if [[ -s $work/earlier ]]; then
        revision=$(jq -r '.spec.template.spec.source.targetRevision // "refs/heads/main"' <<<"$live")
        expected=$(published "$revision")
    fi
    while read -r id <&5; do
        # They are judged as the earlier stage configures them, unless an interrupted run already gave them the configuration of this one.
        use_stage "$stage"
        at=$(component_path "$id")
        use_stage "$earlier"
        if grep -qxF -- "$id" "$work/moving"; then
            # Git can also change it after this stage was deployed. It is then judged as it runs, and the deployment below gives it the change.
            [[ -s $work/missing ]] || as_deployed "$id"
        elif [[ $at != "$(component_path "$id")" ]]; then
            ! grep -qxF -- "$id" "$work/starting" || continue
            use_stage "$stage"
        fi
        mode=--deployed check=check_component
        # This command has checked it completely. Argo CD reports most changes since then, and the component’s own step shows what Argo CD cannot see.
        if [[ -n $continued && -z $gate ]] && settled; then check=check_outcome; fi
        if [[ -n $gate && $gate != platform ]] && generated "$gate" | jq -se --arg id "$id" 'any(.name == $id)' >/dev/null; then mode=""; fi
        # shellcheck disable=SC2086
        "$check" "$id" $mode >"$work/readiness" 2>&1
        if ((failed + pending)); then cat "$work/readiness"; stop INFO "$id is not ready, so nothing new was started"; fi
        echo "$id" >>"$work/checked"
    done 5<"$work/earlier"
    use_stage "$stage"
    [[ -n $gate ]] || return 0
    if [[ $gate == platform ]]; then
        revision=$run_revision expected=$run_expected
        check_platform >"$work/readiness" 2>&1
        if ((failed + pending)); then cat "$work/readiness"; stop INFO "The Platform is not ready, so nothing new was started"; fi
        ids=$(platform_components)
    else ids=$(generated "$gate" | jq -r .name); fi
    [[ -n $tests ]] || stop PENDING "Ready: $below. It must also pass its functional tests before anything new starts" "Rerun with --test. They write test data and remove it."
    # shellcheck disable=SC2086
    functional_tests "$below" $ids
    ((failed + pending == 0)) || stop INFO "The functional tests of $below do not pass, so nothing new was started"
    report PASS "Ready and tested: $below"
}

: >"$work/missing"
: >"$work/moving"
: >"$work/starting"
: >"$work/checked"
# shellcheck disable=SC2046
check_inputs "$(if [[ -n $plan_only ]]; then echo INFO; else echo FAIL; fi)" "$stage" $(<"$work/plan")
check_set_before
while read -r id <&4; do
    check_before "$id"
    [[ -n $plan_only ]] || continue
    while read -r _ _ build others <&5; do
        report INFO "$id installs $build${others:+ together with $others}. Its InstallPlan needs approval if that build is not installed yet"
    done 5< <(subscriptions "$id")
    if step_file configure "$id" >/dev/null; then run_step configure "$id" --plan || failed=$((failed + 1)); fi
done 4<"$work/plan"
((failed + pending)) || check_earlier
if [[ -n $plan_only ]] || ((failed + pending)); then finish; fi

# ---- Deploy. The ApplicationSet creates all Applications of the stage at once, because components of one stage never depend on each other. ----
status="" live=null
# started: the Application is synced, or Argo CD is still creating it and every Subscription exists. A component can hold resources of an API
# that its own Operator brings. They have a later sync wave, so Argo CD waits for the Operator, and the Operator waits for approval below.
started() {
    if synced; then return; fi
    # The fourth word names an error. Argo CD can report one while an earlier synchronization is still running.
    [[ $status != "not as Git defines it" && -z $(cut -d ' ' -f4 <<<"$status") ]] || return 1
    jq -e --arg revision "$expected" '.status.operationState.phase == "Running"
        and .status.operationState.operation.sync.revision == $revision' <<<"$live" >/dev/null || return 1
    desired "$id" | jq -c 'select(.kind == "Subscription")' | compare | jq -se 'length > 0 and all(.live != null)' >/dev/null
}
# own_resources: stop if another owner claims a resource. Resources of a later sync wave may not exist yet.
own_resources() {
    if synced; then check_ownership "$id" >"$work/ownership"; else check_ownership "$id" --existing >"$work/ownership"; fi
    if ((failed + pending)); then cat "$work/ownership"; finish; fi
}
# may_approve: the Application and its ownership can change while an Operator waits for its InstallPlan, so check both again right before each approval.
may_approve() {
    started || { last="Application $id is not ready for an approval: $status"; return 1; }
    own_resources
}
# ready <check>...: run a check for its result. A failure does not improve by waiting.
ready() {
    failed=0 pending=0
    "$@" >"$work/readiness" 2>&1
    ((failed || !pending))
}
# checked_already: this run has checked the component completely, this stage does not change it, and it needs nothing.
checked_already() { grep -qxF -- "$id" "$work/checked" && ! grep -qxF -- "$id" "$work/moving" "$work/starting" && settled; }
apply "$work/set" ApplicationSet
# What this stage adds comes first, because an earlier component can report its state: OpenShift AI is not ready while EvalHub waits for its credentials.
{ grep -vxFf "$work/earlier" "$work/plan" || true; grep -xFf "$work/earlier" "$work/plan" || true; } >"$work/order"
while read -r id <&4; do
    echo "$id"
    wait_for current || stop FAIL "The ApplicationSet $set_name did not generate Application $id" "Inspect: oc describe applicationset $set_name -n $INSTANCE_NS"
    if checked_already; then report PASS "Checked in this run, unchanged, Synced and Healthy"; continue; fi
    if ! synced; then
        # Argo CD looks at Git every few minutes. This asks it to look now.
        oc --request-timeout=15s annotate application.argoproj.io "$id" -n "$INSTANCE_NS" argocd.argoproj.io/refresh=normal --overwrite >/dev/null 2>"$work/error" ||
            stop FAIL "Argo CD could not be asked to refresh $id" "Check permissions, then rerun."
    fi
    not_synced() { stop FAIL "Application $id did not sync commit ${expected:0:12}: $status" "Inspect: oc describe applications.argoproj.io $id -n $INSTANCE_NS"; }
    wait_for started || not_synced
    own_resources
    # shellcheck disable=SC2034 # operator_ready reads bundle.
    while read -r PACKAGE OPERATOR_NS pin bundle <&5; do
        wait_for operator_ready || stop FAIL "$PACKAGE was not ready in time ($last)" "Check that the catalog offers the pinned build. Inspect: oc describe subscription $PACKAGE -n $OPERATOR_NS"
    done 5< <(subscriptions "$id")
    wait_for synced || not_synced
    if step_file configure "$id" >/dev/null; then
        run_step configure "$id" || stop FAIL "$id could not be configured" "Resolve the finding above, then rerun."
    fi
    wait_for ready check_component "$id" --deployed || true
    cat "$work/readiness"
    ((failed + pending == 0)) || stop INFO "Stopped at $id. Rerun this stage before the next one"
done 4<"$work/order"
wait_for ready check_set "$stage" || true
cat "$work/readiness"
((failed + pending == 0)) || finish
report PASS "Deployed. Check whether it is ready with: ./deployment/deploy.sh validate ${stage##*/}"
finish
