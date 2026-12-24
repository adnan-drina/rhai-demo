#!/usr/bin/env bash
# Deploy components through Argo CD, after everything they require. See deployment/README.md.
# Usage: ./deployment/scripts/deploy.sh --component <ID>... [--plan | --approve-install-plan <CSV name>... --take-over <name>...] [--revision <full commit SHA>]
#   --component             A component to deploy. Repeat it for more.
#   --plan                  Show the order and what would change. Writes nothing.
#   --approve-install-plan  Approve the InstallPlan of exactly this build, if Git pins it. Repeat it for more.
#   --take-over             Let Argo CD manage this existing resource in place. Only default-dsci and odh-dashboard-config of platform-rhoai-core
#                           are approved, and only while nothing else owns them.
#   --revision              Deploy a release commit instead of main.
#
# Side effects: registers one Application per component, approves the InstallPlans you name and runs a component’s configure.sh if it has one.
# Argo CD creates everything else.
# Never deletes or forces anything, and adopts only what you name. Reruns are safe and continue an interrupted run.
# Exit codes: 0 ready, 1 failed, 2 waiting for a person or a rerun.
set -euo pipefail
# shellcheck source=components.sh
source "$(dirname "${BASH_SOURCE[0]}")/components.sh"

usage() { echo "Usage: ${0##*/} --component <ID>... [--plan | --approve-install-plan <CSV name>... --take-over <name>...] [--revision <full commit SHA>]"; }
bad_usage() { usage >&2; finished=true; exit 1; }
selection="" plan_only="" approve="" take_over="" revision=refs/heads/main
while (($#)); do
    case "$1" in
        --plan) plan_only=true; shift; continue ;;
        -h | --help) usage; finished=true; exit 0 ;;
    esac
    [[ ${2:-} =~ ^[a-z0-9][a-zA-Z0-9.-]*$ ]] || bad_usage
    case "$1" in
        --component) selection="$selection $2" ;;
        --approve-install-plan) approve="$approve $2" ;;
        --take-over) take_over="$take_over $2" ;;
        --revision) revision=$2; [[ $revision =~ ^[0-9a-f]{40}$ ]] || bad_usage ;;
        *) bad_usage ;;
    esac
    shift 2
done
if [[ -z $selection || (-n $plan_only && -n $approve$take_over) ]]; then bad_usage; fi

echo "Deploy ·$selection${plan_only:+ · plan only}"
# ---- Git ----
# shellcheck disable=SC2086
resolve $selection
pins=" " allowed=" "
while IFS=$'\t' read -r id dir <&4; do
    pins="$pins$(subscriptions "$dir" | cut -d ' ' -f3 | tr '\n' ' ')"
    allowed="$allowed$(sed -n "s|^$id:.*/||p" <<<"$HANDOFFS" | tr '\n' ' ')"
    echo "  $id"
done 4<"$work/plan"
for build in $approve; do
    [[ $pins == *" $build "* ]] || stop FAIL "No selected component pins $build" "Approve only a build that Git pins. Nothing was changed."
done
for name in $take_over; do
    [[ $allowed == *" $name "* ]] || stop FAIL "No selected component may take over $name" "The project owner approves each such resource. Nothing was changed."
done

# ---- Before the first write: the target, Argo CD, ownership and each component’s own prerequisites. ----
guard
code=0
"$root/gitops/bootstrap/validate.sh" >"$work/bootstrap" 2>&1 || code=$?
if ((code)); then
    cat "$work/bootstrap"
    if ((code == 2)); then stop PENDING "OpenShift GitOps is not ready" "Resolve the findings above, then rerun."; fi
    stop FAIL "OpenShift GitOps does not pass validation" "Resolve the findings above, then rerun."
fi
report PASS "OpenShift GitOps passes validation"
expected=$(published "$revision")
[[ -n $expected ]] || stop PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
git -C "$root" cat-file -e "$expected^{commit}" 2>/dev/null || stop PENDING "This checkout does not have commit ${expected:0:12}" "Run: git fetch origin. Then review what changed."
all_subscriptions=$(read_list Subscription.v1alpha1.operators.coreos.com) || stop FAIL "Operator Subscriptions could not be read" "Resolve access, then rerun."
# OLM copies some builds into every namespace. Only the originals count.
oc --request-timeout=15s get ClusterServiceVersion.v1alpha1.operators.coreos.com -A -l '!olm.copiedFrom' -o json 2>"$work/error" |
    jq -c '[.items[] | select(.metadata.labels["olm.copiedFrom"] == null) | .metadata | {name, namespace}]' >"$work/builds" ||
    stop FAIL "Installed Operator builds could not be read" "Resolve access, then rerun."

# check_before <ID> <directory>: findings that must stop the run while nothing has been written.
check_before() {
    local id=$1 dir=$2 kind name identity elsewhere added allowed change code=0
    # git diff ignores untracked files, so a component or an Application that was never committed needs its own check.
    if ! git -C "$root" cat-file -e "$expected:$dir/manifests" 2>/dev/null || ! git -C "$root" cat-file -e "$expected:$dir/application.yaml" 2>/dev/null ||
        ! git -C "$root" diff --quiet "$expected" -- "$dir/application.yaml" "$dir/manifests"; then
        if [[ -n $plan_only ]]; then report INFO "$id is not published as shown here. Argo CD reads commit ${expected:0:12}"; else
            report FAIL "$id in this checkout differs from commit ${expected:0:12}, which Argo CD reads" "Publish the change or check out that commit."
        fi
    fi
    application "$dir" | jq -c --arg revision "$revision" '.spec.source.targetRevision = $revision' >"$work/$id.want"
    if ! compare <"$work/$id.want" >"$work/$id.application" || ! judge <"$work/$id.application" >"$work/$id.state" || ! desired "$dir" | compare >"$work/$id.compared"; then
        report FAIL "The resources of $id could not be read" "Resolve access, then rerun."
        return
    fi
    if [[ $(<"$work/$id.state") == foreign* ]]; then
        report FAIL "Another Application named $id exists" "Identify its owner and agree a handoff. Nothing is adopted."
    fi
    # Applying Git restores changed settings but leaves added ones in place, so a rerun cannot fix those.
    added=$(jq -c 'select(.live != null) | .live * .want' "$work/$id.application" | deviations "$dir")
    [[ -z $added ]] || report FAIL "Application $id has settings that Git does not contain: $added" "Find out who added them, then remove them. This script does not."
    # Argo CD would take over an existing resource without asking.
    while read -r kind name identity; do
        # No answer means that no takeover is approved or that something else owns the resource.
        IFS=$'\t' read -r allowed change < <(handoff "$id" "$identity" <"$work/$id.compared") || true
        if [[ -n $allowed && " $take_over " == *" $name "* ]]; then
            report INFO "Argo CD takes over $kind $name, which OpenShift AI created, and sets ${change:-nothing new}"
            continue
        elif [[ -n $allowed ]]; then
            report "$(if [[ -n $plan_only ]]; then echo INFO; else echo PENDING; fi)" "$kind $name exists and was created by OpenShift AI. Argo CD would set ${change:-nothing new}" "Review it, then deploy with: --take-over $name"
            continue
        fi
        report FAIL "$kind $name exists, but $id did not create it" "Identify its owner and agree a handoff. Nothing is adopted."
    done < <(untracked "$id" <"$work/$id.compared")
    while read -r name elsewhere; do
        report FAIL "$name is already installed through a Subscription in $elsewhere" "Identify its owner. An Operator is installed once."
    done < <(jq -r --argjson all "$all_subscriptions" 'select(.want.kind == "Subscription") | .want as $want | $all.items[]
        | select(.spec.name == $want.spec.name and (.metadata.namespace != $want.metadata.namespace or .metadata.name != $want.metadata.name))
        | "\(.spec.name) \(.metadata.namespace)"' "$work/$id.compared")
    # A new Subscription could take over a build that has none, or install a second copy beside it.
    while read -r name elsewhere; do
        report FAIL "$name is already installed in $elsewhere without a Subscription that Git defines" "Identify its owner and what it still manages. This script does not remove it."
    done < <(jq -r --slurpfile builds "$work/builds" 'select(.want.kind == "Subscription") | . as $pair | .want.spec.startingCSV as $pin | $builds[0][]
        | select((.name | startswith(($pin | split(".")[0]) + ".")) and (.namespace != $pair.want.metadata.namespace or $pair.live == null))
        | "\(.name) \(.namespace)"' "$work/$id.compared")
    if [[ -x $root/$dir/preflight.sh ]]; then
        "$root/$dir/preflight.sh" || code=$?
        case $code in 0) ;; 2) pending=$((pending + 1)) ;; *) failed=$((failed + 1)) ;; esac
    fi
}
while IFS=$'\t' read -r id dir <&4; do
    check_before "$id" "$dir"
    [[ -n $plan_only ]] || continue
    case "$(<"$work/$id.state")" in
        absent*) report INFO "Would register Application $id" ;;
        current*) report INFO "Unchanged: Application $id" ;;
        drifted*) report INFO "Would update Application $id" ;;
    esac
    while read -r _ _ build others <&5; do
        report INFO "$id installs $build${others:+ together with $others}. Its InstallPlan needs approval if that build is not installed yet"
    done 5< <(subscriptions "$dir")
    [[ ! -x $root/$dir/configure.sh ]] || "$root/$dir/configure.sh" --plan || failed=$((failed + 1))
done 4<"$work/plan"
if [[ -n $plan_only ]] || ((failed + pending)); then finish; fi

# ---- Deploy in order. The first component that is not ready stops the run, so nothing starts before its dependencies. ----
status=""
synced() {
    status=$(live_application "$id" | application_status) || return 1
    [[ $status == "Synced "*" $expected" ]]
}
# started: the Application is synced, or Argo CD is still creating it and every Subscription exists. A component can hold resources of an API
# that its own Operator brings. They have a later sync wave, so Argo CD waits for the Operator, and the Operator waits for approval below.
started() {
    local live
    synced && return
    live=$(live_application "$id") && status=$(application_status <<<"$live") || return 1
    # The fourth word names an error. Argo CD can report one while an earlier synchronization is still running.
    [[ -z $(cut -d ' ' -f4 <<<"$status") ]] || return 1
    jq -e --arg revision "$expected" '.status.operationState.phase == "Running"
        and .status.operationState.operation.sync.revision == $revision' <<<"$live" >/dev/null || return 1
    desired "$dir" | jq -c 'select(.kind == "Subscription")' | compare | jq -se 'length > 0 and all(.live != null)' >/dev/null
}
# own_resources: stop if another owner claims a resource. Resources of a later sync wave may not exist yet.
own_resources() {
    if synced; then check_ownership "$id" "$dir" >"$work/ownership"; else check_ownership "$id" "$dir" --existing >"$work/ownership"; fi
    if ((failed + pending)); then cat "$work/ownership"; finish; fi
}
# may_approve: the Application and its ownership can change while an Operator waits for its InstallPlan, so check both again right before each approval.
may_approve() {
    started || { last="Application $id is not ready for an approval: $status"; return 1; }
    own_resources
}
# A failure does not improve by waiting.
ready() {
    failed=0 pending=0
    check_component "$id" "$dir" --readiness >"$work/readiness" 2>&1
    ((failed || !pending))
}
while IFS=$'\t' read -r id dir <&4; do
    echo "$id"
    apply "$work/$id.want" Application
    if ! synced; then
        # Argo CD looks at Git every few minutes. This asks it to look now.
        oc --request-timeout=15s annotate application.argoproj.io "$id" -n "$INSTANCE_NS" argocd.argoproj.io/refresh=normal --overwrite >/dev/null 2>"$work/error" ||
            stop FAIL "Argo CD could not be asked to refresh $id" "Check permissions, then rerun."
    fi
    not_synced() { stop FAIL "Application $id did not sync commit ${expected:0:12}: $status" "Inspect: oc describe application $id -n $INSTANCE_NS"; }
    wait_for started || not_synced
    own_resources
    # shellcheck disable=SC2034 # operator_ready reads bundle.
    while read -r PACKAGE OPERATOR_NS pin bundle <&5; do
        wait_for operator_ready || stop FAIL "$PACKAGE was not ready in time ($last)" "Check that the catalog offers the pinned build. Inspect: oc describe subscription $PACKAGE -n $OPERATOR_NS"
    done 5< <(subscriptions "$dir")
    wait_for synced || not_synced
    if [[ -x $root/$dir/configure.sh ]]; then
        "$root/$dir/configure.sh" || stop FAIL "$id could not be configured" "Resolve the finding above, then rerun."
    fi
    wait_for ready || true
    cat "$work/readiness"
    ((failed + pending == 0)) || stop INFO "Stopped at $id. Later components were not started"
done 4<"$work/plan"
finish
