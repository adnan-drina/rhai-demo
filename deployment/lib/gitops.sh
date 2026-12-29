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
# modules: the last stage of the Platform and of each solution and demo that Git has. It names every component of its module.
modules() {
    local module at
    for module in "$root"/gitops/platform "$root"/gitops/solutions/* "$root"/demos/*/gitops; do
        at=$(printf '%s\n' "$module"/argocd/overlays/* | tail -1)
        [[ ! -d $at ]] || echo "${at#"$root"/}"
    done
}
# module_with <ID>: the last stage of the module that has this component.
module_with() { local at; for at in $(modules); do ! STAGE=$at in_stage "$1" || { echo "$at"; return; }; done; return 1; }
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
    files=$(changed_since "$expected" gitops deployment ":(glob)demos/*/gitops/**" ":(glob)demos/*/repositories/**")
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
# delivers_stopped_model <ID>: a model that a person stopped together with the GPU belongs to this component.
delivers_stopped_model() {
    desired "$1" | jq -se --argjson stopped "$(stopped_models)" 'any(.[]; .kind == "LLMInferenceService" and ("\(.metadata.namespace)/\(.metadata.name)" | IN($stopped[])))' >/dev/null
}
# check_application <ID> [--deployed]: with --deployed, such a model is accepted.
check_application() {
    local live sync health at errors look="Inspect: oc describe applications.argoproj.io $1 -n $INSTANCE_NS"
    if ! generated "$1"; then
        if [[ $live == null ]]; then report FAIL "Application $1 does not exist" "Deploy the stage that adds it."; else
            report PENDING "Application $1 does not have the directory and revision in Git yet" "Allow a minute. Otherwise deploy its stage again."; fi
        return
    fi
    read -r sync health at errors < <(application_status <<<"$live")
    if [[ "$sync $health $at$errors" == "Synced Suspended $expected" ]] && delivers_stopped_model "$1"; then
        if [[ ${2:-} == --deployed ]]; then report INFO "Application $1 is Synced at ${at:0:12}. Its model is stopped, because GPU capacity is paused"; else
            report PENDING "The model of $1 is stopped, because its GPU is paused" "Start it with ./deployment/deploy.sh gpu resume, for a candidate with --candidate, after approval of the cost."; fi
    elif [[ $health == Degraded ]]; then report "${degraded:-FAIL}" "Application $1 is Degraded" "$look"
    elif [[ $sync != Synced || $health != Healthy || $at != "$expected" || -n $errors ]]; then
        report PENDING "Application $1 is $sync and $health at ${at:0:12}, expected ${expected:0:12}${errors:+ ($errors)}" "Argo CD checks Git every few minutes. $look"
    else report PASS "Application $1 is Synced and Healthy at ${at:0:12}"; fi
}

# ---- Resources ----
# delivered <ID>: a JSON list of those resources of the component that exist. An API that the cluster does not serve yet has none.
delivered() {
    local api names='def api: (.apiVersion | split("/")) as [$group, $version] | "\(.kind).\($version).\($group)";'
    desired "$1" >"$work/desired" || return 1
    if ! read_desired; then
        : >"$work/absent"
        for api in $(jq -r "$names"' select(.apiVersion | contains("/")) | api' "$work/desired" | sort -u); do ! not_served "$api" || echo "$api" >>"$work/absent"; done
        [[ -s $work/absent ]] || return 1
        jq -c --rawfile absent "$work/absent" "$names"' select(api as $api | $absent | split("\n") | index($api) == null)' "$work/desired" >"$work/served"
        mv "$work/served" "$work/desired"
        read_desired || return 1
    fi
    jq -s 'map(if .kind == "List" then .items[] else . end)' "$work/delivered"
}
read_desired() {
    if [[ ! -s $work/desired ]]; then : >"$work/delivered"; return; fi
    oc --request-timeout=60s get --ignore-not-found -f - -o json <"$work/desired" >"$work/delivered" 2>"$work/error"
}
# The only existing resources that Argo CD may take over. ARCHITECTURE.md records the owner’s approval, and any other needs a new one.
HANDOFFS="platform-rhoai-core:dscinitialization.opendatahub.io/DSCInitialization:/default-dsci
platform-rhoai-core:opendatahub.io/OdhDashboardConfig:redhat-ods-applications/odh-dashboard-config
platform-maas-operators:operator.openshift.io/IngressController:openshift-ingress-operator/default"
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

# Plain settings of Kubernetes and OLM, which never report a status
SETTINGS='^(v1$|(operators\.coreos\.com|rbac\.authorization\.k8s\.io|networking\.k8s\.io|user\.openshift\.io)/)'
# These custom resources never report whether they work, but their consumer does: the queue of a ResourceFlavor, the model of the HardwareProfile, the
# dashboard of OdhDashboardConfig, the MCPGatewayExtension behind the ReferenceGrant, and the functional test that lists the tools of an MCPVirtualServer.
# Any other custom resource without a status counts as pending. Add a kind only together with the consumer that shows it.
SHOWN_BY_CONSUMER="ResourceFlavor HardwareProfile OdhDashboardConfig ReferenceGrant MCPVirtualServer"
# check_status <ID> [--deployed]: the custom resources that Argo CD has no health for. It calls them healthy, so their own condition decides, for the
# configuration that they have now. For all others check_application has the result of Argo CD. MaaS reports the missing route of a stopped model with
# the reasons below. Only these are accepted with --deployed. Any other reason has another cause and stays a finding, as does a degraded or outdated status.
check_status() {
    local resources judged waiting stopped="[]"
    resources=$(delivered "$1") && judged=$(live_application "$1" | jq -c '[.status.resources[]? | select(.health.status != null) | "\(.kind) \(.namespace // "")/\(.name)"]') ||
        { report PENDING "The resources of $1 could not be read" "Resolve access, then rerun."; return; }
    [[ $resources != *LLMInferenceService* ]] || stopped=$(stopped_models) || stopped="[]"
    waiting=$(jq -r --argjson stopped "$stopped" --argjson judged "$judged" --arg settings "$SETTINGS" --arg consumer "$SHOWN_BY_CONSUMER" 'def name: "\(.metadata.namespace // "")/\(.metadata.name)";
        [.[] | select(.kind == "MaaSModelRef" and .spec.modelRef.kind == "LLMInferenceService" and ("\(.metadata.namespace)/\(.spec.modelRef.name)" | IN($stopped[]))) | name] as $references
        | .[] | select((.apiVersion | test($settings) | not) and (.kind | IN($consumer | split(" ")[]) | not) and ("\(.kind) \(name)" | IN($judged[]) | not)) | .status as $s
        | (first(("Ready", "Available", "Active", "Accepted", "Deployed") as $type | $s.conditions[]? | select(.type == $type)) // null) as $main
        | ($s.chePhase // $s.overallStatus) as $phase # CheCluster and OLSConfig have no such condition.
        | (if any($s.conditions[]?; .type == "Degraded" and .status == "True") then "Degraded"
           elif ([$main.observedGeneration, $s.observedGeneration] | max) as $seen | $seen != null and $seen < .metadata.generation then "last change not processed"
           elif $main != null then (if $main.status == "True" then empty else "\($main.type): \($main.reason // $main.status)" end)
           elif $phase != null then (if $phase | IN("Active", "Ready") then empty else $phase end)
           else "no status" end) as $reason
        | (if .kind == "MaaSModelRef" then (name | IN($references[])) and $reason == "Ready: BackendNotReady"
           elif .kind == "MaaSSubscription" then $reason == "Ready: ReconcileFailed" and (.spec.modelRefs // [] | . != [] and all(.[]; "\(.namespace)/\(.name)" | IN($references[])))
               and ([$s.modelRefStatuses[]?, $s.tokenRateLimitStatuses[]?, $s.flowControlStatuses[]?] | . != [] and all(.[]; .ready or (.reason | IN("NotFound", "BackendNotReady", "PoolPending"))))
           else false end) as $paused
        | "\(if $paused then "model" else "other" end) \(.kind) \(.metadata.name) \($reason)"' <<<"$resources") ||
        { report PENDING "The status of $1 could not be judged" "Rerun."; return; }
    if [[ -z $waiting ]]; then report PASS "Its custom resources are ready, as far as their kinds report it"
    elif ! grep -qv '^model ' <<<"$waiting"; then
        if [[ ${2:-} == --deployed ]]; then report INFO "Waiting for a stopped model: $(cut -d ' ' -f 2,3 <<<"$waiting" | paste -sd ',' -)"; else
            report PENDING "Waiting for a stopped model: $(cut -d ' ' -f 2,3 <<<"$waiting" | paste -sd ',' -)" "Start it with ./deployment/deploy.sh gpu resume, for a candidate with --candidate, after approval of the cost."; fi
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
# count_step <step> <ID> [<option>...]: run a step in its own process. Its exit code counts and stays in $step_code.
count_step() {
    step_code=0
    "$BASH" "$root/deployment/commands/step.sh" "$@" 2>&1 || step_code=$?
    case $step_code in 0) ;; 2) pending=$((pending + 1)) ;; *) failed=$((failed + 1)) ;; esac
}
