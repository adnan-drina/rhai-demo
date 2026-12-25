#!/usr/bin/env bash
# Reporting, guarded cluster access and Operator checks for bootstrap and components. Source it, then call begin. Sourcing changes nothing.
# The caller sets MARKER, our managed-by label. Operator functions use PACKAGE, OPERATOR_NS, pin and approve, and bundle if Git lists
# the builds that OLM installs together with the pinned one. Plugin functions use PLUGIN.

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." >/dev/null && pwd -P)
# shellcheck source=guard.sh
source "$root/deployment/lib/guard.sh"

INSTANCE_NS=openshift-gitops
# Tests shorten these.
POLL_SECONDS=${BOOTSTRAP_POLL_SECONDS:-5}
WAIT_SECONDS=${BOOTSTRAP_WAIT_SECONDS:-600}
failed=0 pending=0 finished=
work="" forward_pid=""
# begin: open the private temporary directory $work and remove it at the end, also after an interruption.
begin() {
    umask 077
    work=$(mktemp -d "${TMPDIR:-/tmp}/rhai-demo.XXXXXX")
    trap cleanup EXIT
    trap 'exit 1' INT TERM
}

# An unexpected error must not look like a result.
cleanup() {
    local status=$?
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
    finished=true
    ((failed == 0)) || exit 1
    ((pending == 0)) || exit 2
    exit 0
}

stop() { report "$@"; finish; }
bad_usage() { echo "These options do not fit together. See: ./deployment/deploy.sh help" >&2; finished=true; exit 1; }

# Some components need a step beside their manifests. It is a function that carries the ID of the component, such as configure_platform_mlflow.
step_name() { echo "$1_${2//-/_}"; }
# step_file <preflight|configure|validate|test> <ID>: the file that defines this step, or 1 if the component needs none.
step_file() {
    local at
    for at in "$root/deployment/tests/functional/$2.sh" "$root"/deployment/lib/*/*.sh; do
        [[ -f $at ]] && grep -q "^$(step_name "$1" "$2")() {" "$at" || continue
        echo "$at"
        return
    done
    return 1
}
run_step() { "$BASH" "$root/deployment/commands/step.sh" "$@"; }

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

approved_repository() { render "$root/deployment/bootstrap/instance" | jq -r 'select(.kind == "AppProject") | .spec.sourceRepos[0]'; }
# published <targetRevision>: the commit that Argo CD should report, or nothing if GitHub cannot be read.
published() {
    if [[ $1 =~ ^[0-9a-f]{40}$ ]]; then echo "$1"; else git ls-remote "$(approved_repository)" "$1" 2>/dev/null | cut -f1 || true; fi
}
has_commit() { git -C "$root" cat-file -e "$1^{commit}" 2>/dev/null; }
# unpublished <commit> <path>...: the files below these paths that differ from this commit, up to three by name. git diff knows only tracked files, so
# ls-files adds every other one, also those that .gitignore hides, because Kustomize and Bash would read them.
unpublished() {
    local commit=$1 files
    shift
    files=$(git -C "$root" diff --name-only --no-renames "$commit" -- "$@" 2>/dev/null && git -C "$root" ls-files --others --exclude=.DS_Store -- "$@" 2>/dev/null) ||
        files="Git could not compare them"
    [[ -z $files ]] || jq -Rrs 'split("\n") | map(select(. != "")) | (.[:3] | join(", ")) + (if length > 3 then " and \(length - 3) more" else "" end)' <<<"$files"
}

# Judge each comparison: <state> <kind> <name>. Only the fields in Git count, because the cluster adds its own.
#   absent   not on the cluster          foreign  without our label, or managed by an Argo CD Application
#   current  matches Git                 drifted  ours, but different
# The AppProject must match completely. The cluster adds nothing to it, and an extra sync window would stop reconciliation.
judge() {
    jq -r --arg marker "$MARKER" '
        def covers($want): if ($want | type) == "object" and type == "object"
            then . as $live | all($want | keys[]; . as $key | $live[$key] | covers($want[$key])) else . == $want end;
        (if .live == null then "absent"
         elif .live.metadata.labels["app.kubernetes.io/managed-by"] != $marker
            or .live.metadata.annotations["argocd.argoproj.io/tracking-id"] != null then "foreign"
         elif (.want as $want | .live | covers($want)) and (.want.kind != "AppProject" or .live.spec == .want.spec) then "current" else "drifted" end)
        + " \(.want.kind) \(.want.metadata.name)"'
}

# CHANGES: jq functions for one {want, live}. changed_fields gives each setting that applying Git changes, as {field, old, new}.
# Every value counts, also false and an empty one. A missing field equals null, as in Kubernetes. A list counts as one value, because it is replaced as a whole.
# shellcheck disable=SC2034 # The callers read it.
CHANGES='def changes($live; $path):
        if type == "object" and length > 0 and ($live | type | . == "object" or . == "null") then to_entries[] | .key as $key | .value | changes($live[$key]; $path + [$key])
        elif . == $live or (. == {} and ($live | type) == "object") then empty
        else {field: ($path | join(".")), old: $live, new: .} end;
    def changed_fields: .live as $live | .want | del(.apiVersion, .kind, .metadata, .status) | changes($live; []);'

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
        stop FAIL "Another manager owns a field that Git sets" "Find that writer with: oc get <resource> -o yaml --show-managed-fields. A deployment never forces a change."
    fi
    stop FAIL "The cluster rejected the ${2} resources" "Check permissions and the API, then rerun."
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
# Until then, approve its InstallPlan if $approve names that build, and describe the current state in $last.
# A caller can define may_approve for its own last checks. It runs right before the approval, returns 1 to wait and explains why in $last.
last=""
operator_ready() {
    local subscription installed phase name plan=null decision reason change with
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
    if [[ " $approve " != *" $pin "* ]]; then
        stop PENDING "InstallPlan $name waits for approval to install $pin$with" \
            "Review it, then rerun with: --approve-install-plan $pin"
    fi
    if declare -F may_approve >/dev/null; then may_approve || return 1; fi
    guard
    # The API rejects this write if the plan changed after the checks above. The next attempt then checks it again.
    change=$(jq -c '{metadata: {resourceVersion: .metadata.resourceVersion}, spec: {approved: true}}' <<<"$plan")
    if oc --request-timeout=15s patch installplan "$name" -n "$OPERATOR_NS" --type merge -p "$change" >/dev/null 2>"$work/error"; then
        report PASS "Approved InstallPlan $name for $pin$with"
    elif ! grep -q 'the object has been modified' "$work/error"; then
        stop FAIL "InstallPlan $name could not be approved" "Check permissions, then rerun."
    fi
    return 1
}

# check_workloads <subject> <required names> <workloads> <namespace> [starting]: for validation. Names and workloads are JSON.
# A required workload that is missing or scaled to zero does not recover by waiting, so it fails, unless the subject is still starting.
check_workloads() {
    local missing stopped unready
    IFS='|' read -r missing stopped unready < <(jq -r --argjson required "$2" 'def names: map(.metadata.name) | join(", ");
        [($required - [.items[].metadata.name] | join(", ")),
         ([.items[] | select(.spec.replicas == 0 and (.metadata.name | IN($required[])))] | names),
         ([.items[] | select(.spec.replicas != 0) | select(([.status.availableReplicas // 0, .status.updatedReplicas // 0] | min) < (.spec.replicas // 1)
            or (.status.observedGeneration // 0) < (.metadata.generation // 0))] | names)] | join("|")' <<<"$3")
    if [[ -n $missing && -n ${5:-} ]]; then
        report PENDING "$1 is still creating $missing" "Allow a few minutes, then rerun."
    elif [[ -n $missing ]]; then
        report FAIL "$1 has no $missing" "Inspect: oc get deployments,statefulsets -n $4"
    fi
    [[ -z $stopped ]] || report FAIL "$1 is scaled to zero: $stopped" "Find out who stopped it, then restore its replicas."
    [[ -z $unready ]] || report PENDING "$1 is installed, but not available: $unready" "Inspect: oc get pods -n $4"
    [[ -n $missing$stopped$unready ]] || report PASS "$1 is installed and available"
}

# ensure_database <namespace> <name> <database> [--plan]: create the credentials of one PostgreSQL instance, unless they exist.
# The password goes through pipes only. Without credentials, a database that runs or has older data is never given new ones, because someone has to know why they are gone.
ensure_database() {
    local found set volume
    found=$(read_resource Secret "$2" "$1" | jq -r --arg host "@$2.$1.svc:5432/" 'if . == null then "absent" else (.data // {} | map_values(@base64d)) as $d
        | if .metadata.deletionTimestamp == null and all("user", "password", "database"; ($d[.] // "") != "")
            and $d.uri == "postgresql://\($d.user):\($d.password)\($host)\($d.database)?sslmode=disable" and $d["db-url"] == $d.uri then "present" else "inconsistent" end end') ||
        stop FAIL "The credentials of $2 could not be read" "Resolve access, then rerun."
    if [[ $found == present ]]; then report PASS "The credentials of $2 exist and stay unchanged"; return; fi
    [[ $found == absent ]] || stop FAIL "The Secret $2 in $1 is incomplete or contradicts itself" "Find out who changed it and restore it. Nothing was changed."
    set=$(read_resource StatefulSet.v1.apps "$2" "$1") && volume=$(read_resource PersistentVolumeClaim "data-$2-0" "$1") || stop FAIL "The database $2 could not be read" "Resolve access, then rerun."
    # A first installation creates the volume after its StatefulSet, and the database waits for its credentials.
    jq -ne --argjson set "$set" --argjson volume "$volume" '($set.status.readyReplicas // 0) == 0 and ($volume == null or ($set != null and $volume.metadata.creationTimestamp >= $set.metadata.creationTimestamp))' >/dev/null ||
        stop FAIL "The database $2 has data, but its credentials are gone" "Restore the Secret $2 in $1. Without a copy, ask the owner to decide between new credentials and a new database."
    if [[ ${4:-} == --plan ]]; then report INFO "Would create the credentials of $2"; return; fi
    guard
    openssl rand -hex 24 | jq -Rc --arg ns "$1" --arg name "$2" --arg db "$3" '"postgresql://\($db):\(.)@\($name).\($ns).svc:5432/\($db)?sslmode=disable" as $uri
        | {apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: $name, namespace: $ns, labels: {"app.kubernetes.io/managed-by": "rhai-demo"}},
           stringData: {user: $db, database: $db, password: ., uri: $uri, "db-url": $uri}}' |
        oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || stop FAIL "The credentials of $2 could not be created" "Check permissions, then rerun."
    report PASS "Created the credentials of $2"
}
# check_ready <subject> <kind.version.group> <name> [namespace] [condition]: for validation. A condition of the resource, Ready by default.
check_ready() {
    local state
    state=$(read_resource "$2" "$3" "${4:-}" | jq -r --arg type "${5:-Ready}" 'if . == null then "absent" else
        [.status.conditions[]? | select(.type == $type)][0] | if . == null then "not reported" elif .status == "True" then "True" else .reason // .status end end') || state=unreadable
    if [[ $state == True ]]; then report PASS "$1 is ${5:-Ready}"; else
        report PENDING "$1 is not ${5:-Ready} ($state)" "Inspect: oc describe ${2%%.*} $3${4:+ -n $4}"
    fi
}

# check_apis <subject> <API>...: for validation. The cluster serves each of these CustomResourceDefinitions, which one call reads.
check_apis() {
    local subject=$1 missing
    shift
    missing=$(oc --request-timeout=30s get customresourcedefinitions.apiextensions.k8s.io "$@" -o json --ignore-not-found 2>"$work/error" |
        jq -rs '[.[] | (.items // [.])[] | select(any(.status.conditions[]?; .type == "Established" and .status == "True")) | .metadata.name] as $served
            | $ARGS.positional - $served | join(", ")' --args "$@") || { report PENDING "The APIs of $subject could not be read" "Resolve access, then rerun."; return; }
    if [[ -z $missing ]]; then report PASS "The cluster serves the $# API(s) of $subject"; else
        report PENDING "The cluster does not serve these APIs of $subject: $missing" "Inspect the Operator, then rerun."
    fi
}

# check_build <ClusterServiceVersion> <namespace>: every Deployment that an installed build defines. OLM labels each with its build.
check_build() {
    local name required workloads
    IFS=$'\t' read -r name required < <(jq -r '[.metadata.name, ([.spec.install.spec.deployments[]?.name] | tojson)] | join("\t")' <<<"$1")
    if [[ $required == "[]" ]]; then report FAIL "$name does not define a Deployment" "Inspect: oc describe csv $name -n $2"; return; fi
    workloads=$(read_list Deployment.v1.apps "$2" | jq -c --arg csv "$name" '.items |= map(select(.metadata.labels["olm.owner"] == $csv))') ||
        { report PENDING "The Deployments of $name could not be read" "Resolve access, then rerun."; return; }
    check_workloads "$name" "$required" "$workloads" "$2"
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
