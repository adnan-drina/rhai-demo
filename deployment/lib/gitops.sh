#!/usr/bin/env bash
# Stages, components and what Argo CD, OLM and the products report about them. Source it, then call begin. Sourcing changes nothing.

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
MARKER=rhai-demo
# The steps that some components need beside their manifests. A step is a function with the ID of its component, such as configure_platform_mlflow.
for file in "$root"/deployment/lib/*/*.sh; do
    # shellcheck disable=SC1090 # They only define functions and names.
    source "$file"
done

# ---- Stages. Kustomize composes the ApplicationSet of each one, and every stage includes the earlier ones. ----
# stage_directory <directory>: its path from the repository root, if it is a stage.
stage_directory() {
    local at
    at=$(cd "$1" 2>/dev/null && pwd -P) && at=${at#"$root"/} && [[ $at == */argocd/overlays/* ]] && echo "$at"
}
# components <stage>: {name, path} of each component, one JSON object per line.
components() { render "$root/$1" | jq -c '.spec.generators[].list.elements[]'; }
set_name() { render "$root/$1" | jq -r .metadata.name; }
live_set() { read_resource ApplicationSet.v1alpha1.argoproj.io "$1" "$INSTANCE_NS"; }
# deployed_stage <stage>: the one stage of this module that selects exactly the components and paths of the live ApplicationSet.
# Nothing if nothing is deployed, and "unknown" if no stage or more than one matches. Then a person has to compare them.
deployed_stage() {
    local live at
    live=$(live_set "$(set_name "$1")") || return 1
    [[ $live != null ]] || return 0
    for at in "$root/${1%/*}"/*; do
        at=${at#"$root"/}
        components "$at" | jq -sc --arg at "$at" '{at: $at, components: (map({name, path}) | sort)}'
    done | jq -rs --argjson live "$live" '([$live.spec.generators[].list.elements[] | {name, path}] | sort) as $now
        | map(select(.components == $now).at) | if length == 1 then .[0] else "unknown" end'
}
# STAGE is the stage whose configuration counts. A later stage can give a component another directory.
component_path() { components "$STAGE" | jq -r --arg id "$1" 'select(.name == $id) | .path' | grep .; }
in_stage() { component_path "$1" >/dev/null; }
# desired <ID>: the resources that it delivers.
desired() { local path; path=$(component_path "$1") && render "$root/$path"; }

# ---- Revision. Argo CD reads GitHub, so what counts is the published commit. ----
RELEASE='rhocp-[0-9]+\.[0-9]+-rhoai-[0-9]+\.[0-9]+-r[1-9][0-9]*'
valid_revision() { [[ $1 =~ ^([0-9a-f]{40}|$RELEASE)$ ]]; }
# follow [<release tag or commit SHA>]: set $revision, which the ApplicationSet follows, and $expected, the commit that every Application must report.
follow() {
    revision=refs/heads/main
    if [[ ${1:-} =~ ^$RELEASE$ ]]; then
        revision=$(published "refs/tags/$1^{}") # The commit behind an annotated tag.
        [[ -n $revision ]] || stop FAIL "$1 is not a published release" "See the demo releases in CONTRIBUTING.md."
    elif [[ -n ${1:-} ]]; then
        revision=$1
        report INFO "Commit ${1:0:12} is a temporary pin and no release. The owner approves its purpose, scope and end (ADR 0017)"
    fi
    expected=$(published "$revision")
    [[ -n $expected ]] || stop PENDING "The published revision could not be read" "Check access to GitHub, then rerun."
    git -C "$root" cat-file -e "$expected^{commit}" 2>/dev/null || stop PENDING "This checkout does not have commit ${expected:0:12}" "Run: git fetch origin. Then review what changed."
    [[ $revision == refs/heads/main ]] || git -C "$root" merge-base --is-ancestor "$expected" "$(published refs/heads/main)" 2>/dev/null ||
        stop FAIL "Commit ${expected:0:12} is not on the published main" "Name a commit that is. Nothing was changed."
}
# check_published <FAIL|INFO>: this checkout and the commit that Argo CD reads must be the same.
check_published() {
    local files
    files=$(changed_since "$expected" gitops deployment versions.yaml)
    [[ -z $files ]] || report "$1" "This checkout differs from commit ${expected:0:12}, which Argo CD reads: $files" "Publish the change or check out that commit."
}

# ---- Applications ----
live_application() { read_resource Application.v1alpha1.argoproj.io "$1" "$INSTANCE_NS"; }
# application_status: "<sync> <health> <commit>" and the types of any errors. Their messages can contain private addresses.
application_status() {
    jq -r '"\(.status.sync.status // "Unknown") \(.status.health.status // "Unknown") \(.status.sync.revision // "none")"
        + ([.status.conditions[]? | select(.type | test("Error$|^SharedResourceWarning$")) | .type] | unique | map(" " + .) | join(""))'
}
# generated <ID>: the ApplicationSet has given this Application the directory and the revision that Git selects. Sets $live.
generated() {
    live=$(live_application "$1") && jq -e --arg path "$(component_path "$1")" --arg revision "$revision" '.spec.source? | .path == $path and .targetRevision == $revision' <<<"$live" >/dev/null
}
# only_models_stopped <ID>: all its models are stopped with the GPU, and nothing else of it is suspended. Argo CD calls every such case Suspended.
only_models_stopped() {
    local stopped
    stopped=$(stopped_models) && [[ $stopped != "[]" ]] && delivered "$1" | jq -e --argjson stopped "$stopped" '
        [.[] | select(.kind == "LLMInferenceService") | "\(.metadata.namespace)/\(.metadata.name)"] as $models
        | $models != [] and $models - $stopped == [] and all(.[]; .spec.paused != true and .spec.suspend != true)' >/dev/null
}
# check_application <ID> [--deployed]: with --deployed, a model that a person stopped together with the GPU is accepted.
check_application() {
    local live sync health at errors look="Inspect: oc describe applications.argoproj.io $1 -n $INSTANCE_NS"
    if ! generated "$1"; then
        if [[ $live == null ]]; then report FAIL "Application $1 does not exist" "Deploy the stage that adds it."; else
            report PENDING "Application $1 does not have the directory and revision in Git yet" "Allow a minute. Otherwise deploy its stage again."; fi
        return
    fi
    read -r sync health at errors < <(application_status <<<"$live")
    if [[ "$sync $health $at$errors" == "Synced Suspended $expected" ]] && only_models_stopped "$1"; then
        if [[ ${2:-} == --deployed ]]; then report INFO "Application $1 is Synced at ${at:0:12}. Its model is stopped, because GPU capacity is paused"; else
            report PENDING "The model of $1 is stopped, because GPU capacity is paused" "Start it with ./deployment/deploy.sh gpu resume, after approval of the cost."; fi
    elif [[ $health == Degraded ]]; then report "${degraded:-FAIL}" "Application $1 is Degraded" "$look"
    elif [[ $sync != Synced || $health != Healthy || $at != "$expected" || -n $errors ]]; then
        report PENDING "Application $1 is $sync and $health at ${at:0:12}, expected ${expected:0:12}${errors:+ ($errors)}" "Argo CD checks Git every few minutes. $look"
    else report PASS "Application $1 is Synced and Healthy at ${at:0:12}"; fi
}

# ---- Resources ----
# delivered <ID>: a JSON list of those resources of the component that exist. An API that the cluster does not serve yet has none.
delivered() {
    desired "$1" >"$work/desired" || return 1
    oc --request-timeout=60s get --ignore-not-found -f - -o json <"$work/desired" >"$work/delivered" 2>"$work/error" ||
        ! grep -vE 'no matches for kind|ensure CRDs are installed first' "$work/error" >/dev/null || return 1
    jq -s 'map(if .kind == "List" then .items[] else . end)' "$work/delivered"
}
# The only existing resources that Argo CD may take over. ARCHITECTURE.md records the owner’s approval, and any other needs a new one.
HANDOFFS="platform-rhoai-core:dscinitialization.opendatahub.io/DSCInitialization:/default-dsci
platform-rhoai-core:opendatahub.io/OdhDashboardConfig:redhat-ods-applications/odh-dashboard-config"
# untracked <ID>: "<kind> <name> <Argo CD identity> <free|owned>" of each resource that exists and that this Application does not track.
# Argo CD would take it over without asking. "owned" means that something else already manages it.
untracked() {
    delivered "$1" | jq -r --arg id "$1" '.[] | .metadata as $m | (.apiVersion | if contains("/") then split("/")[0] else "" end) as $group
        | "\($id):\($group)/\(.kind):\($m.namespace // "")/\($m.name)" as $identity | $m.annotations["argocd.argoproj.io/tracking-id"] as $tracked
        | select($tracked != $identity)
        | "\(.kind) \($m.name) \($identity) \(if $tracked == null and ($m.ownerReferences // []) == [] and $m.labels["app.kubernetes.io/managed-by"] == null then "free" else "owned" end)"'
}

# subscriptions <ID>: "<name> <namespace> <pinned build> [<other builds that OLM installs with it>]" for each Operator.
subscriptions() {
    desired "$1" | jq -r 'select(.kind == "Subscription")
        | "\(.metadata.name) \(.metadata.namespace) \(.spec.startingCSV) \(.metadata.annotations["rhai-demo/installs-with"] // "")"'
}
# check_operators <ID>: OLM has installed each pinned build and reports that it runs.
check_operators() {
    local name namespace csv installed phase
    while read -r name namespace csv _ <&3; do
        installed=$(read_resource Subscription.v1alpha1.operators.coreos.com "$name" "$namespace" | jq -r '.status.installedCSV // "nothing"') &&
            phase=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$csv" "$namespace" | jq -r '.status.phase // "absent"') ||
            { report PENDING "The Operator $name could not be read" "Resolve access, then rerun."; continue; }
        if [[ $installed == "$csv" && $phase == Succeeded ]]; then report PASS "$csv is installed"
        elif [[ $phase == Failed ]]; then report FAIL "$csv failed" "Inspect: oc describe csv $csv -n $namespace"
        else report PENDING "Git pins $csv ($phase), and OLM reports $installed" "Deploy its stage again. Inspect: oc get csv,installplan -n $namespace"; fi
    done 3< <(subscriptions "$1")
}

# Argo CD judges the kinds of Kubernetes itself, and these others report no status, because they need none.
NO_STATUS='["", "apps", "batch", "policy", "autoscaling", "networking.k8s.io", "rbac.authorization.k8s.io", "storage.k8s.io", "operators.coreos.com", "user.openshift.io", "route.openshift.io",
    "ResourceFlavor", "HardwareProfile", "OdhDashboardConfig", "ReferenceGrant", "MCPVirtualServer"]'
# check_status <ID> [--deployed]: every custom resource reports that it is ready. Argo CD calls a resource healthy if it has no rule for its kind.
# With --deployed, these may wait for paused GPU capacity: a stopped model, its reference in MaaS and a subscription that offers nothing else. Policies may not.
# MaaS reports a stopped model by its missing route: BackendNotReady, NotFound in the subscription and PoolPending for its priority. Any other reason stays a finding.
check_status() {
    local resources waiting stopped="[]"
    resources=$(delivered "$1") || { report PENDING "The resources of $1 could not be read" "Resolve access, then rerun."; return; }
    [[ $resources != *LLMInferenceService* ]] || stopped=$(stopped_models) || stopped="[]"
    waiting=$(jq -r --argjson none "$NO_STATUS" --argjson stopped "$stopped" '[.[] | (.apiVersion | if contains("/") then split("/")[0] else "" end) as $group
        | select(([$group, .kind] - $none) == [$group, .kind]) | .status as $s
        | (first(("Ready", "Available", "Programmed", "Active", "Accepted") as $type | $s.conditions[]? | select(.type == $type)) // null) as $main
        | (if any($s.conditions[]?; .type == "Degraded" and .status == "True") then "Degraded"
           elif $main != null then (if $main.status == "True" then empty else "\($main.type): \($main.reason // $main.status)" end)
           elif ($s.phase // $s.state // $s.chePhase // $s.overallStatus // "none" | ascii_downcase | IN("ready", "bound", "available", "active", "running", "succeeded")) then empty
           else $s.phase // $s.state // $s.chePhase // $s.overallStatus // "no status yet" end) as $reason | {kind, name: .metadata.name, id: "\(.metadata.namespace)/\(.metadata.name)", spec, status: $s, $reason}]
        | [.[] | select(.kind == "MaaSModelRef" and .spec.modelRef.kind == "LLMInferenceService") | select("\(.id | split("/")[0])/\(.spec.modelRef.name)" | IN($stopped[])) | .id] as $refs
        | .[] | ((.kind == "LLMInferenceService" and .reason != "Degraded" and (.id | IN($stopped[]))) or (.kind == "MaaSModelRef" and (.id | IN($refs[])) and .reason == "Ready: BackendNotReady"
                and all(.status.conditions[]?; .status != "False" or (.type | IN("Ready", "RuntimeReady"))))
            or (.kind == "MaaSSubscription" and ([.spec.modelRefs[]? | "\(.namespace)/\(.name)"] | . != [] and . - $refs == [])
                and (.status.modelRefStatuses // [] | . != [] and all(.[]; .ready == false and .reason == "NotFound"))
                and all(.status | .tokenRateLimitStatuses[]?, .flowControlStatuses[]?; .ready or (.reason | IN("BackendNotReady", "PoolPending"))))) as $model
        | "\(if $model then "model" else "other" end) \(.kind) \(.name) \(.reason)"' <<<"$resources") ||
        { report PENDING "The status of $1 could not be judged" "Rerun."; return; }
    if [[ -z $waiting ]]; then report PASS "Its custom resources report that they are ready"
    elif ! grep -qv '^model ' <<<"$waiting"; then
        if [[ ${2:-} == --deployed ]]; then report INFO "Deployed and waiting, because GPU capacity is paused: $(cut -d ' ' -f 2,3 <<<"$waiting" | paste -sd ',' -)"; else
            report PENDING "The model is stopped, because GPU capacity is paused" "Start it with ./deployment/deploy.sh gpu resume, after approval of the cost."; fi
    else report PENDING "Not ready: $(cut -d ' ' -f 2- <<<"$waiting" | paste -sd ',' -)" "Inspect: oc describe <kind> <name>"; fi
}

# ---- Components ----
# check_component <ID> [--deployed]: its Application, Operators and custom resources, then its own validate step for what no status reports.
check_component() {
    check_application "$@"
    check_operators "$1"
    check_status "$@"
    ! has_step validate "$1" || count_step validate "$@"
}
# count_step <step> <ID> [<option>...]: run a step in its own process and count its exit code.
count_step() {
    local code=0
    "$BASH" "$root/deployment/commands/step.sh" "$@" 2>&1 || code=$?
    case $code in 0) passed=$((passed + 1)) ;; 2) pending=$((pending + 1)) ;; *) failed=$((failed + 1)) ;; esac
}
