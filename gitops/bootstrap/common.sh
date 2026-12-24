#!/usr/bin/env bash
# Shared by the bootstrap scripts here and by deployment/scripts/components.sh. Source it. It changes nothing by itself.

bootstrap=$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null && pwd -P)
root=$(cd "$bootstrap/../.." >/dev/null && pwd -P)
# shellcheck source=../../deployment/scripts/lib.sh
source "$root/deployment/scripts/lib.sh"

MARKER=rhai-demo-bootstrap
PACKAGE=openshift-gitops-operator
OPERATOR_NS=openshift-gitops-operator
INSTANCE_NS=openshift-gitops
PLUGIN=gitops-plugin
# Tests shorten these.
POLL_SECONDS=${BOOTSTRAP_POLL_SECONDS:-5}
WAIT_SECONDS=${BOOTSTRAP_WAIT_SECONDS:-600}
failed=0 pending=0 finished=
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/rhai-bootstrap.XXXXXX")

# An unexpected error must not look like a result.
cleanup() {
    local status=$?
    rm -rf "$work"
    [[ -n $finished ]] || { echo "  Stopped unexpectedly. The result is incomplete, and a rerun is safe." >&2; exit 1; }
    exit "$status"
}
trap cleanup EXIT
trap 'exit 1' INT TERM

# report <PASS|INFO|PENDING|FAIL> <finding> [next action]
report() {
    printf '  %-8s %s\n' "$1" "$2"
    [[ -z ${3:-} ]] || printf '  %-8s Action: %s\n' '' "$3"
    case "$1" in
        PENDING) pending=$((pending + 1)) ;;
        FAIL) failed=$((failed + 1)) ;;
    esac
}

# Exit codes: 0 passed, 1 failed, 2 pending.
finish() {
    finished=true
    ((failed == 0)) || exit 1
    ((pending == 0)) || exit 2
    exit 0
}

stop() { report "$@"; finish; }

guard() {
    load_env && check_oc_logged_in 2>/dev/null ||
        stop FAIL "This checkout’s cluster and user guard did not pass" "Check .env and the current oc login. Nothing was changed."
}

# read_resource <kind.version.group> <name> [namespace]: JSON, or null when it or its API is absent.
# Fails on any other error, without quoting it because errors can contain the API address.
read_resource() {
    local out args=(get "$1" "$2" -o json --ignore-not-found)
    [[ -z ${3:-} ]] || args+=(-n "$3")
    if out=$(oc --request-timeout=15s "${args[@]}" 2>"$work/error"); then
        echo "${out:-null}"
    elif grep -qE "the server doesn't have a resource type|no matches for kind" "$work/error"; then
        echo null
    else
        return 1
    fi
}

# read_list <kind.version.group> [namespace]: JSON list from one namespace or all of them.
read_list() {
    if [[ -n ${2:-} ]]; then
        oc --request-timeout=15s get "$1" -n "$2" -o json 2>"$work/error"
    else
        oc --request-timeout=15s get "$1" -A -o json 2>"$work/error"
    fi
}

# render <directory>: one JSON object per resource and line.
render() {
    oc kustomize "$1" | ruby -ryaml -rjson -e 'YAML.load_stream(STDIN.read) { |r| puts JSON.generate(r) if r }'
}

# Read each rendered resource from the cluster as {want, live}.
compare() {
    local want kind name namespace live
    while IFS= read -r want; do
        IFS=$'\t' read -r kind name namespace < <(jq -r '(.apiVersion | split("/")) as $v
            | [(if ($v | length) == 1 then .kind else "\(.kind).\($v[1]).\($v[0])" end), .metadata.name, .metadata.namespace // ""] | @tsv' <<<"$want")
        live=$(read_resource "$kind" "$name" "$namespace") || return 1
        jq -cn --argjson want "$want" --argjson live "$live" '{want: $want, live: $live}'
    done
}

# Judge each comparison: <state> <kind> <name>. Only the fields in Git count, because the cluster adds its own.
#   absent   not on the cluster          foreign  without this bootstrap’s label
#   current  matches Git                 drifted  ours, but different
judge() {
    jq -r --arg marker "$MARKER" '
        def covers($want): if ($want | type) == "object" and type == "object"
            then . as $live | all($want | keys[]; . as $key | $live[$key] | covers($want[$key])) else . == $want end;
        (if .live == null then "absent"
         elif .live.metadata.labels["app.kubernetes.io/managed-by"] != $marker then "foreign"
         elif (.want as $want | .live | covers($want)) then "current" else "drifted" end)
        + " \(.want.kind) \(.want.metadata.name)"'
}

# wait_for <command>...: retry until it succeeds or the time limit passes.
wait_for() {
    local deadline=$((SECONDS + WAIT_SECONDS))
    until "$@"; do
        ((SECONDS < deadline)) || return 1
        sleep "$POLL_SECONDS"
    done
}

# apply <rendered file>: server-side, so a field that another manager owns stops the run instead of being overwritten.
apply() {
    guard
    oc --request-timeout=30s apply --server-side --field-manager="$MARKER" -f - <"$1" >/dev/null 2>"$work/error" && return
    if grep -qi conflict "$work/error"; then
        stop FAIL "Another manager owns a field that this script sets" "Find that writer with: oc get <resource> -o yaml --show-managed-fields. This script never forces a change."
    fi
    stop FAIL "The cluster rejected the ${2} resources" "Check permissions and the API, then rerun."
}

# operator_ready: succeed when the build $pin runs for the Subscription $PACKAGE in $OPERATOR_NS.
# Until then, approve its InstallPlan if $approve names that build, and describe the current state in $last.
last=""
operator_ready() {
    local installed phase plans plan offered
    installed=$(read_resource Subscription.v1alpha1.operators.coreos.com "$PACKAGE" "$OPERATOR_NS" | jq -r '.status.installedCSV // ""') || return 1
    phase=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$pin" "$OPERATOR_NS" | jq -r '.status.phase // ""') || return 1
    if [[ $installed == "$pin" && $phase == Succeeded ]]; then return 0; fi
    last="installed build: ${installed:-none}, pinned build: ${phase:-not present}"
    [[ $phase != Failed ]] || stop FAIL "$pin failed to install" "Inspect: oc describe csv $pin -n $OPERATOR_NS"
    plans=$(read_list InstallPlan.v1alpha1.operators.coreos.com "$OPERATOR_NS") || return 1
    plan=$(jq -r --arg pin "$pin" '[.items[] | select(.spec.approved | not) | select(.spec.clusterServiceVersionNames | index($pin))][0]
        | if . == null then "" elif .spec.clusterServiceVersionNames == [$pin] then .metadata.name else "mixed" end' <<<"$plans")
    [[ $plan != mixed ]] || stop FAIL "The InstallPlan for $pin also changes other Operators" "Review it. This script approves only a plan for the pinned build."
    if [[ -z $plan ]]; then
        offered=$(jq -r '[.items[] | select(.spec.approved | not) | .spec.clusterServiceVersionNames[]] | unique | join(", ")' <<<"$plans")
        [[ -z $offered ]] || last="$last, OLM offers: $offered"
        return 1
    fi
    if [[ " $approve " != *" $pin "* ]]; then
        stop PENDING "InstallPlan $plan waits for approval to install $pin" \
            "Review it, then rerun with: --approve-install-plan $pin"
    fi
    guard
    oc --request-timeout=15s patch installplan "$plan" -n "$OPERATOR_NS" --type merge -p '{"spec":{"approved":true}}' >/dev/null 2>"$work/error" ||
        stop FAIL "InstallPlan $plan could not be approved" "Check permissions, then rerun."
    report PASS "Approved InstallPlan $plan for $pin"
    return 1
}

instance_phase() { read_resource ArgoCD.v1beta1.argoproj.io "$INSTANCE_NS" "$INSTANCE_NS" | jq -r '.status.phase // "absent"'; }

# plugin_state: enabled, disabled, or absent until the Operator provides the plugin.
plugin_state() {
    local offered plugins
    offered=$(read_resource ConsolePlugin.v1.console.openshift.io "$PLUGIN") && plugins=$(read_resource Console.v1.operator.openshift.io cluster) || return 1
    if [[ $offered == null ]]; then echo absent; else
        jq -r --arg name "$PLUGIN" 'if (.spec.plugins // [] | index($name)) == null then "disabled" else "enabled" end' <<<"$plugins"
    fi
}
plugin_offered() { [[ $(plugin_state) =~ ^(enabled|disabled)$ ]]; }
# enable_plugin: append our plugin only. Other Operators keep their own entries in the same list.
enable_plugin() {
    wait_for plugin_offered || stop FAIL "The Operator did not provide the console plugin $PLUGIN" "Inspect: oc get consoleplugin"
    if [[ $(plugin_state) == disabled ]]; then
        guard
        oc --request-timeout=15s patch consoles.operator.openshift.io cluster --type=json \
            -p '[{"op": "add", "path": "/spec/plugins/-", "value": "'"$PLUGIN"'"}]' >/dev/null 2>"$work/error" ||
            stop FAIL "The console plugin $PLUGIN could not be enabled" "Check permissions and spec.plugins of the console Operator, then rerun."
    fi
    report PASS "The console plugin $PLUGIN is enabled"
}
# check_plugin: for validation.
check_plugin() {
    local state
    state=$(plugin_state) || state=unreadable
    case "$state" in
        enabled) report PASS "The console plugin $PLUGIN is enabled" ;;
        disabled) report FAIL "The console plugin $PLUGIN is disabled" "Rerun $1." ;;
        unreadable) report PENDING "Console plugins could not be read" "Resolve access, then rerun." ;;
        *) report PENDING "The Operator does not provide the console plugin $PLUGIN yet" "Allow a few minutes, then rerun." ;;
    esac
}

instance_available() { [[ $(instance_phase) == Available ]]; }
