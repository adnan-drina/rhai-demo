#!/usr/bin/env bash
# Reporting, guarded cluster access and the approval of Operator builds. Source it, then call begin. Sourcing changes nothing.
# The caller sets MARKER, our managed-by label. operator_ready uses PACKAGE, OPERATOR_NS and pin, and bundle if Git lists
# the builds that OLM installs together with the pinned one. Plugin functions use PLUGIN.

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." >/dev/null && pwd -P)
# shellcheck source=guard.sh
source "$root/deployment/lib/guard.sh"

INSTANCE_NS=openshift-gitops
WAIT_SECONDS=${WAIT_SECONDS:-600}
failed=0 pending=0 finished="" incomplete=""
work="" forward_pid=""
# begin: open the private temporary directory $work and remove it at the end, also after an interruption.
begin() {
    umask 077
    work=$(mktemp -d "${TMPDIR:-/tmp}/rhai-demo.XXXXXX")
    trap cleanup EXIT
    trap 'exit 1' INT TERM
    # The parts that a command starts inherit this directory, so nothing in Git is rendered twice in one run. It is gone when the command ends.
    [[ -n ${RENDERED:-} ]] || { export RENDERED=$work/rendered; mkdir "$RENDERED"; }
}

# An unexpected error must not look like a result.
# A functional test that leaves something behind defines undo. It runs here, so after success, failure and interruption alike.
cleanup() {
    local status=$?
    if declare -F undo >/dev/null; then
        trap '' INT TERM
        (undo; unforward) || status=1 # A stop in there ends only undo, and finish closes its port.
    fi
    unforward
    rm -rf "$work"
    [[ -n $finished ]] || { echo "  Stopped unexpectedly. The result is incomplete, and a rerun is safe." >&2; exit 1; }
    exit "$status"
}
unforward() {
    [[ -n $forward_pid ]] || return 0
    kill "$forward_pid" 2>/dev/null || true
    wait "$forward_pid" 2>/dev/null || true
    forward_pid=""
}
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
    [[ -z $incomplete ]] || ((failed + pending)) || report PENDING "$incomplete" "Correct the test, then rerun."
    finished=true
    unforward
    ((failed == 0)) || exit 1
    ((pending == 0)) || exit 2
    exit 0
}

stop() { report "$@"; finish; }
# completed: the last line of every functional test. Only a test that gets here can pass. Until then it counts as skipped.
completed() { incomplete=""; finish; }
bad_usage() { echo "These options do not fit together. See: ./deployment/deploy.sh help" >&2; finished=true; exit 1; }

step_name() { echo "$1_${2//-/_}"; }
# has_step <preflight|configure|validate|test> <ID>: a functional test has a file with the ID of its component. Any other step is a function under lib/platform or lib/<solution>.
has_step() { if [[ $1 == test ]]; then [[ -f $root/deployment/tests/functional/$2.sh ]]; else declare -F "$(step_name "$1" "$2")" >/dev/null; fi; }

guard() {
    load_env && check_oc_logged_in 2>/dev/null ||
        stop FAIL "This checkout’s cluster and user guard did not pass" "Check .env and the current oc login. Nothing was changed."
}

# read_setting <name>: a literal value from .env. Never print a password or a key.
read_setting() { sed -n "s/^$1=//p" "$root/.env" | tail -1; }

# read_resource <kind.version.group> <name> [namespace]: JSON, or null when it or its API is absent.
# Fails on any other error, without quoting it because errors can contain the API address.
read_resource() {
    local out args=(get "$1" "$2" -o json --ignore-not-found)
    [[ -z ${3:-} ]] || args+=(-n "$3")
    if out=$(oc --request-timeout=15s "${args[@]}" 2>"$work/error"); then
        echo "${out:-null}"
    elif not_served "$1"; then
        echo null
    else
        return 1
    fi
}
# not_served <kind.version.group>: the cluster answers and does not offer this API. If that is in doubt, it fails.
not_served() {
    local kind version group found
    IFS=. read -r kind version group <<<"$1"
    [[ -n $group ]] || return 1
    found=$(oc --request-timeout=15s get --raw /apis 2>"$work/error" |
        jq --arg group "$group" --arg version "$version" 'any(.groups[]; .name == $group and any(.versions[]; .version == $version))') || return 1
    [[ $found != true ]] || found=$(oc --request-timeout=15s get --raw "/apis/$group/$version" 2>"$work/error" | jq --arg kind "$kind" 'any(.resources[]; .kind == $kind)') || return 1
    [[ $found == false ]]
}

# exists <kind.version.group> <name> [namespace]: it was read and is there. A failed read is no evidence, so it counts as missing.
exists() { local found; found=$(read_resource "$@") && [[ $found != null ]]; }

# read_list <kind.version.group> [namespace]: JSON list from one namespace or all of them.
read_list() {
    if [[ -n ${2:-} ]]; then
        oc --request-timeout=15s get "$1" -n "$2" -o json 2>"$work/error"
    else
        oc --request-timeout=15s get "$1" -A -o json 2>"$work/error"
    fi
}

# forward <namespace> <service or deployment> <port>: open a local port to it and store the number in $local_port. Replaces the previous one.
forward() {
    local attempt
    unforward
    oc port-forward -n "$1" "$2" ":$3" >"$work/forward" 2>"$work/error" &
    forward_pid=$!
    for attempt in 1 2 3 4 5 6 7 8 9 10; do
        # shellcheck disable=SC2034 # The caller reads it.
        local_port=$(sed -n 's/^Forwarding from 127\.0\.0\.1:\([0-9]*\) .*/\1/p' "$work/forward")
        [[ -z $local_port ]] || return 0
        kill -0 "$forward_pid" 2>/dev/null || return 1
        sleep 1
    done
    return 1
}

# call_service <namespace> <service> <path> <token file or ""> [<curl option>...]: HTTPS to a service through the port that forward opened.
# Verifies the certificate that OpenShift issued. Writes the answer to $work/answer and prints the status code.
call_service() {
    local host="$2.$1.svc" path=$3 token=$4 args=()
    shift 4
    if [[ ! -f $work/service-ca.crt ]]; then
        read_resource ConfigMap openshift-service-ca.crt default | jq -re '.data["service-ca.crt"]' >"$work/service-ca.crt" || { rm -f "$work/service-ca.crt"; return 1; }
    fi
    [[ -z $token ]] || args=(--header "@$token")
    curl --silent --max-time "${CALL_SECONDS:-30}" --output "$work/answer" --write-out '%{http_code}' --cacert "$work/service-ca.crt" \
        --resolve "$host:$local_port:127.0.0.1" ${args[@]+"${args[@]}"} "$@" "https://$host:$local_port$path"
}

# render <directory>: one JSON object per resource and line. A command renders each directory once.
render() {
    local saved=$RENDERED/${1//\//_}
    [[ -f $saved ]] || { oc kustomize "$1" | ruby -ryaml -rjson -e 'YAML.load_stream(STDIN.read) { |r| puts JSON.generate(r) if r }' >"$saved.new" && mv "$saved.new" "$saved"; } || return 1
    cat "$saved"
}

approved_repository() { render "$root/deployment/bootstrap/instance" | jq -r 'select(.kind == "AppProject" and .metadata.name == "rhai-demo") | .spec.sourceRepos[0]'; }
# published <targetRevision>: the commit that Argo CD should report, or nothing if GitHub cannot be read.
published() {
    if [[ $1 =~ ^[0-9a-f]{40}$ ]]; then echo "$1"; else git ls-remote "$(approved_repository)" "$1" 2>/dev/null | cut -f1 || true; fi
}
# changed_since <commit> <path>...: up to three files below these paths that differ from it. Guides do not count, because nothing runs them.
changed_since() {
    local commit=$1
    shift
    { git -C "$root" diff --name-only "$commit" -- "$@" ':(exclude)*.md' && git -C "$root" ls-files --others --exclude-standard -- "$@" ':(exclude)*.md'; } 2>/dev/null | sed -n 1,3p | paste -sd ' ' -
}
# wait_for <command>...: retry until it succeeds or the time limit passes.
wait_for() {
    local deadline=$((SECONDS + WAIT_SECONDS))
    until "$@"; do
        ((SECONDS < deadline)) || return 1
        sleep 5
    done
}

# apply <rendered file>: server-side, so a field that another manager owns stops the run instead of being overwritten.
apply() {
    guard
    oc --request-timeout=30s apply --server-side --field-manager="$MARKER" -f - <"$1" >/dev/null 2>"$work/error" && return
    if grep -qi conflict "$work/error"; then
        stop FAIL "Another manager owns a field that Git sets" "Find that writer with: oc get <resource> -o yaml --show-managed-fields. A deployment never forces a change."
    fi
    stop FAIL "The cluster rejected the ${2} resources" "Check permissions and the API, then rerun."
}

# differences <file>: the resources that applying this file would create or change. The API server compares and changes nothing.
# Only names are shown, because values can be private. Exit codes of oc diff: 0 none, 1 some, 2 or more if it could not compare.
differences() {
    local code=0
    KUBECTL_EXTERNAL_DIFF="diff -rqN" oc --request-timeout=60s diff --server-side --force-conflicts --field-manager="$MARKER" -f - <"$1" >"$work/diff" 2>"$work/error" || code=$?
    sed -nE 's#^Files .*/LIVE-[^/]*/([^ ]*) and .*#\1#p' "$work/diff"
    return "$code"
}

# plan_decision <Subscription> <InstallPlan>: "approve", or "wait" or "stop" with the reason.
# The Subscription names its plan by UID and the plan names its owners, so both must agree. The list of plans proves nothing.
# OLM lists every Subscription in the namespace as an owner, so another one beside ours is normal. The plan’s builds decide what it changes.
plan_decision() {
    jq -rn --argjson sub "$1" --argjson plan "$2" --arg pin "$pin" --arg bundle "${bundle:-}" --arg package "$PACKAGE" '
        ($sub.status.installPlanRef // {}) as $ref | ($plan.spec.clusterServiceVersionNames // []) as $builds
        | [$plan.metadata.ownerReferences[]? | select(.kind == "Subscription") | .uid] as $owners
        | if $sub.spec.name != $package or $sub.spec.startingCSV != $pin then "wait the Subscription does not pin this build yet"
          elif $ref.name == null then "wait OLM has not named an InstallPlan"
          elif $plan.metadata.uid == null or $plan.metadata.uid != $ref.uid then "wait InstallPlan \($ref.name) is not the one that the Subscription names"
          elif $plan.spec.approved then "wait InstallPlan \($ref.name) is approved"
          elif ($builds | index($pin)) == null then "wait OLM offers: \($builds | join(", "))"
          elif $builds - [$pin] - ($bundle | split(" ")) != [] then
              "stop The InstallPlan for \($pin) also changes other Operators: \($builds - [$pin] - ($bundle | split(" ")) | join(", "))"
          elif ($owners | index($sub.metadata.uid)) == null then "stop InstallPlan \($ref.name) belongs to another Subscription"
          elif $sub.spec.installPlanApproval != "Manual" or $plan.spec.approval != "Manual" then "stop InstallPlan \($ref.name) does not use Manual approval"
          elif $plan.status.phase != "RequiresApproval" then "wait InstallPlan \($ref.name) is \($plan.status.phase // "new")"
          else "approve" end'
}

# operator_ready: succeed when the build $pin runs for the Subscription $PACKAGE in $OPERATOR_NS.
# Until then, approve its InstallPlan and describe the current state in $last. Whoever starts an approved revision approves the builds that it pins (ADR 0012),
# so plan_decision lets nothing else through.
last=""
operator_ready() {
    local subscription installed phase name plan=null decision reason change latest with
    subscription=$(read_resource Subscription.v1alpha1.operators.coreos.com "$PACKAGE" "$OPERATOR_NS") || return 1
    installed=$(jq -r '.status.installedCSV // ""' <<<"$subscription")
    phase=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$pin" "$OPERATOR_NS" | jq -r '.status.phase // ""') || return 1
    if [[ $installed == "$pin" && $phase == Succeeded ]]; then return 0; fi
    last="installed build: ${installed:-none}, pinned build: ${phase:-not present}"
    [[ $phase != Failed ]] || stop FAIL "$pin failed to install" "Inspect: oc describe csv $pin -n $OPERATOR_NS"
    name=$(jq -r '.status.installPlanRef.name // ""' <<<"$subscription")
    if [[ -n $name ]]; then plan=$(read_resource InstallPlan.v1alpha1.operators.coreos.com "$name" "$OPERATOR_NS") || return 1; fi
    read -r decision reason < <(plan_decision "$subscription" "$plan")
    case "$decision" in
        approve) ;;
        stop) stop FAIL "$reason" "Review it. A deployment approves only our own Subscription’s plan for the pinned build." ;;
        *) last="$last, $reason"; return 1 ;;
    esac
    with=$(jq -r --arg pin "$pin" '.spec.clusterServiceVersionNames - [$pin] | if . == [] then "" else " together with \(join(", "))" end' <<<"$plan")
    guard
    # The API rejects this write if the plan changed after the checks above. The next attempt then checks it again.
    change=$(jq -c '{metadata: {resourceVersion: .metadata.resourceVersion}, spec: {approved: true}}' <<<"$plan")
    if oc --request-timeout=15s patch installplan "$name" -n "$OPERATOR_NS" --type merge -p "$change" >/dev/null 2>"$work/error"; then
        report PASS "Approved InstallPlan $name for $pin$with"
    else
        latest=$(read_resource InstallPlan.v1alpha1.operators.coreos.com "$name" "$OPERATOR_NS") || return 1
        jq -e --argjson plan "$plan" '.metadata.resourceVersion != $plan.metadata.resourceVersion' <<<"$latest" >/dev/null ||
            stop FAIL "InstallPlan $name could not be approved" "Check permissions, then rerun."
    fi
    return 1
}

# ensure_database <namespace> <name> <database> <--plan or ""> [sslmode]: create the credentials of one PostgreSQL instance, unless they exist.
# The password goes through pipes only. A volume is marked once its database has credentials.
# If they are gone later, a person has to find out why. The database never gets new ones.
ensure_database() {
    local found set volume tls=${5:-disable}
    found=$(read_resource Secret "$2" "$1" | jq -r --arg host "@$2.$1.svc:5432/" --arg tls "$tls" 'if . == null then "absent" else (.data // {} | map_values(@base64d)) as $d
        | if .metadata.deletionTimestamp == null and all("user", "password", "database"; ($d[.] // "") != "")
            and $d.uri == "postgresql://\($d.user):\($d.password)\($host)\($d.database)?sslmode=\($tls)" and $d["db-url"] == $d.uri then "present" else "inconsistent" end end') ||
        stop FAIL "The credentials of $2 could not be read" "Resolve access, then rerun."
    [[ $found != inconsistent ]] || stop FAIL "The Secret $2 in $1 is incomplete or contradicts itself" "Find out who changed it and restore it. Nothing was changed."
    if [[ $found == absent ]]; then
        set=$(read_resource StatefulSet.v1.apps "$2" "$1") && volume=$(read_resource PersistentVolumeClaim "data-$2-0" "$1") || stop FAIL "The database $2 could not be read" "Resolve access, then rerun."
        # A first installation has a volume already, but one that never had credentials and comes from no snapshot.
        jq -ne --argjson set "$set" --argjson volume "$volume" '($set.status.readyReplicas // 0) == 0 and $volume.metadata.annotations["rhai-demo/credentials"] == null
            and $volume.spec.dataSourceRef == null' >/dev/null ||
            stop FAIL "The database $2 may have data, but its credentials are gone" "Restore the Secret $2 in $1. Without a copy, ask the owner to decide between new credentials and a new database."
        if [[ ${4:-} == --plan ]]; then report INFO "Would create the credentials of $2"; return; fi
        guard
        openssl rand -hex 24 | jq -Rc --arg ns "$1" --arg name "$2" --arg db "$3" --arg tls "$tls" '"postgresql://\($db):\(.)@\($name).\($ns).svc:5432/\($db)?sslmode=\($tls)" as $uri
            | {apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: $name, namespace: $ns, labels: {"app.kubernetes.io/managed-by": "rhai-demo"}},
               stringData: {user: $db, database: $db, password: ., uri: $uri, "db-url": $uri}}' |
            oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || stop FAIL "The credentials of $2 could not be created" "Check permissions, then rerun."
    fi
    if [[ ${4:-} != --plan ]]; then
        guard
        oc --request-timeout=15s annotate pvc "data-$2-0" -n "$1" rhai-demo/credentials=created --overwrite >/dev/null 2>"$work/error" ||
            stop PENDING "The volume of $2 could not be marked as in use" "Rerun the same command."
    fi
    report PASS "The credentials of $2 exist$([[ $found == absent ]] || echo " and stay unchanged")"
}
# check_ready <subject> <kind.version.group> <name> [namespace] [condition]: for validation. A condition of the resource, Ready by default.
# Kubernetes calls a Deployment without replicas Available, although nothing runs.
check_ready() {
    local state
    state=$(read_resource "$2" "$3" "${4:-}" | jq -r --arg type "${5:-Ready}" 'if . == null then "absent" elif .kind == "Deployment" and .spec.replicas == 0 then "scaled to zero" else
        [.status.conditions[]? | select(.type == $type)][0] | if . == null then "not reported" elif .status == "True" then "True" else .reason // .status end end') || state=unreadable
    if [[ $state == True ]]; then report PASS "$1 is ${5:-Ready}"; else
        report PENDING "$1 is not ${5:-Ready} ($state)" "Inspect: oc describe ${2%%.*} $3${4:+ -n $4}"
    fi
}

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
