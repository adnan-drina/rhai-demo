#!/usr/bin/env bash
# Stages, Applications and components, for every command after the bootstrap. Source it, then call begin. Sourcing changes nothing.

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
MARKER=rhai-demo
PLATFORM=gitops/platform
WHOLE_PLATFORM="the Enterprise AI Platform"

# check_git: stop unless everything in Git is valid.
check_git() {
    "$BASH" "$root/deployment/commands/check-components.sh" >/dev/null 2>"$work/error" && return
    while IFS= read -r line; do report FAIL "$line"; done <"$work/error"
    stop FAIL "The components in Git are not valid" "Fix the findings above. Nothing was changed."
}

# modules: the argocd/ directory of the Platform and of every solution and demo that has components. Each has its own ApplicationSet, so none depends on another here.
modules() { (cd "$root" && for at in gitops/platform gitops/solutions/* demos/*/gitops; do [[ ! -d $at/argocd ]] || echo "$at/argocd"; done); }
# stage_directory <directory>: its path from the repository root, if it is a stage of a module.
stage_directory() {
    local at
    at=$(cd "$1" 2>/dev/null && pwd -P) && at=${at#"$root"/} && [[ $at =~ ^(gitops/platform|gitops/solutions/[^/]+|demos/[^/]+/gitops)/argocd/overlays/[^/]+$ ]] && echo "$at"
}
# generated <stage>: what its ApplicationSet generates, one JSON object {name, path, set, spec} per line.
generated() {
    render "$root/$1" | jq -c '.metadata.name as $set | .spec.template.spec as $spec | .spec.generators[0].list.elements[] | {name, path, set: $set, spec: ($spec * {source: {path}})}'
}
# use_stage <stage>...: judge components as these stages select them. A later stage can give a component another configuration.
use_stage() { export STAGE="$*"; rm -f "$work/components"; }
# component <ID>: the same for one component, as the stage of this run selects it. Otherwise the last stage of its module counts, because it selects every component.
component() {
    local module stages stage
    if [[ ! -f $work/components ]]; then
        for module in $(modules); do
            for stage in ${STAGE:-}; do [[ $stage != "$module"/* ]] || generated "$stage" || return 1; done
            stages=("$root/$module"/overlays/*/)
            stage=${stages[${#stages[@]} - 1]%/}
            generated "${stage#"$root"/}" || return 1
        done >"$work/components"
    fi
    jq -cn --arg id "$1" 'first(inputs | select(.name == $id)) // empty' "$work/components" | grep .
}
# deployed_stages: the stage of each module that the cluster is at. Its ApplicationSet lists the same components with the same directories.
deployed_stages() {
    local module at live
    for module in $(modules); do
        module=$root/$module
        live=$(live_set "$(render "$module/base" | jq -r .metadata.name)") || return 1
        for at in "$module"/overlays/*; do
            generated "${at#"$root"/}" | jq -se --argjson live "$live" 'map({name, path}) == [$live.spec.generators[]?.list.elements[]?]' >/dev/null || continue
            echo "${at#"$root"/}"
            break
        done
    done
}
component_path() { component "$1" | jq -r .path; }
# component_directory <path>: where its README.md is.
component_directory() { sed -E 's#/(operator|instance|aggregate|overlays/[^/]+)$##' <<<"$1"; }
# desired <ID>: the resources that it delivers.
desired() { render "$root/$(component_path "$1")"; }
live_application() { read_resource Application.v1alpha1.argoproj.io "$1" "$INSTANCE_NS"; }
live_set() { read_resource ApplicationSet.v1alpha1.argoproj.io "$1" "$INSTANCE_NS"; }

# A release tag is annotated, so GitHub also lists the commit behind it. A plain tag of the same name is no release.
RELEASE='rhocp-[0-9]+\.[0-9]+-rhoai-[0-9]+\.[0-9]+-r[1-9][0-9]*'
valid_revision() { [[ $1 =~ ^([0-9a-f]{40}|$RELEASE)$ ]]; }
# intend [<release tag or commit SHA>]: set $revision, which the ApplicationSet and every Application must follow, and $expected, the commit that
# Argo CD must report for each. Both hold for the whole run, so a push in between cannot let two commits pass as one. Without a name, main counts.
# A SHA that nobody tagged is a temporary pin and never a release, however healthy it is.
intend() {
    local main commit
    revision=refs/heads/main
    main=$(published refs/heads/main)
    if [[ ${1:-} =~ ^$RELEASE$ ]]; then
        [[ -n $main ]] || stop PENDING "The release $1 could not be read" "Check access to GitHub, then rerun."
        revision=$(published "refs/tags/$1^{}")
        [[ -n $revision ]] || stop FAIL "$1 is not a published release" "A release is an annotated tag. See the demo releases in CONTRIBUTING.md."
    elif [[ -n ${1:-} ]]; then revision=$1; fi
    expected=$main
    [[ -n ${1:-} ]] || return 0
    expected=$revision
    [[ -n $main ]] || stop PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
    for commit in "$main" "$expected"; do
        has_commit "$commit" || stop PENDING "This checkout does not have commit ${commit:0:12}" "Run: git fetch origin. Then review what changed."
    done
    git -C "$root" merge-base --is-ancestor "$expected" "$main" || stop FAIL "Commit ${expected:0:12} is not on the published main" "Name a commit that is. Nothing was changed."
    if [[ $1 == "$revision" ]]; then
        report INFO "Commit ${1:0:12} is a temporary pin and no release. The owner approves its purpose, scope and end (ADR 0017)"
    else report PASS "$1 is a published release at commit ${revision:0:12}"; fi
}
# short <targetRevision>: for messages.
short() { if [[ $1 =~ ^[0-9a-f]{40}$ ]]; then echo "commit ${1:0:12}"; else echo "${1#refs/heads/}"; fi; }

# What decides about a deployment besides its manifests: the commands with their steps and tests, the bootstrap, the protected architecture and the versions.
AUTOMATION="deployment/deploy.sh deployment/commands deployment/lib deployment/tests/functional deployment/bootstrap $PLATFORM/ARCHITECTURE.md versions.yaml"
# source_paths <ID>: the directories that its configuration can come from. An aggregate and an overlay build on the ones beside them.
source_paths() {
    local path part
    path=$(component_path "$1")
    if [[ $path != */aggregate && $path != */overlays/* ]]; then echo "$path"; return; fi
    for part in operator instance aggregate overlays; do echo "$(component_directory "$path")/$part"; done
}
# check_published <FAIL|INFO> <subject> <path>...: Argo CD reads the commit $expected, so what this checkout shows must be the same.
check_published() {
    local level=$1 subject=$2 files
    shift 2
    files=$(unpublished "$expected" "$@")
    [[ -n $files ]] || return 0
    if [[ $level == INFO ]]; then report INFO "$subject is not published as shown here. Argo CD reads commit ${expected:0:12}. Different: $files"; else
        report FAIL "$subject in this checkout differs from commit ${expected:0:12}, which Argo CD reads: $files" "Publish the change or check out that commit."; fi
}
# check_inputs <FAIL|INFO> <stage or ""> <ID>...: the same for everything that decides about these components.
check_inputs() {
    local level=$1 stage=$2 id
    shift 2
    # shellcheck disable=SC2086
    check_published "$level" "The deployment command" $AUTOMATION
    [[ -z $stage ]] || check_published "$level" "The ApplicationSet of ${stage##*/}" "${stage%/overlays/*}"
    # shellcheck disable=SC2046
    for id; do check_published "$level" "$id" $(source_paths "$id"); done
    # A solution or demo is judged together with the whole Platform.
    [[ -z $(outside_platform "$@") ]] || check_published "$level" "The Platform" "$PLATFORM" ':(exclude,glob)**/README.md'
}

# application_status: "<sync> <health> <revision>" plus the types of any errors. Messages can contain private addresses.
# Argo CD warns with SharedResourceWarning when two Applications manage the same resource.
application_status() {
    jq -r '"\(.status.sync.status // "Unknown") \(.status.health.status // "Unknown") \(.status.sync.revision // "none")"
        + ([.status.conditions[]? | select(.type | test("Error$|^SharedResourceWarning$")) | .type] | unique | map(" " + .) | join(""))'
}

# SETTINGS: jq function that drops empty values, because the API can add them, and the revision, which has its own check.
SETTINGS='def settings: walk(if type == "object" then with_entries(select(.value | . != null and . != "" and . != {} and . != [])) else . end)
    | if .template then del(.template.spec.source.targetRevision) else del(.source.targetRevision) end;'
# mismatch <ID>: why this live Application is not the one that Git generates, or nothing. The controller restores any other change.
mismatch() {
    jq -r --argjson git "$(component "$1")" "$SETTINGS"'
        if any(.metadata.ownerReferences[]?; .controller == true and .kind == "ApplicationSet" and .name == $git.set) | not then "The ApplicationSet \($git.set) does not manage it"
        elif (.spec | settings) != ($git.spec | settings) then "Its settings differ from Git"
        elif any(.metadata.finalizers[]?; startswith("resources-finalizer.argocd.argoproj.io")) then "Deleting it would delete its resources" else empty end'
}

# generating <ApplicationSet>: its controller is still working towards the intended revision without an error, so an Application that differs is a delay.
generating() {
    live_set "$1" | jq -e --arg revision "$revision" '.spec.template.spec.source.targetRevision == $revision
        and ([.status.conditions[]? | select(.type == "ResourcesUpToDate" or (.type == "ErrorOccurred" and .status == "True")) | .status] | index("True")) == null' >/dev/null
}
# check_set <stage>: the live ApplicationSet is the one in Git and follows the intended revision, and so does every Application of the stage.
check_set() {
    local want live name states errors target apps wrong late
    want=$(render "$root/$1") && name=$(jq -r .metadata.name <<<"$want")
    if ! live=$(live_set "$name"); then report PENDING "The ApplicationSet $name could not be read" "Resolve access, then rerun."; return; fi
    if [[ $live == null ]]; then report FAIL "The ApplicationSet $name does not exist" "Run: ./deployment/deploy.sh apply ${1##*/}"; return; fi
    if jq -e --argjson want "$want" "$SETTINGS"'(.spec | settings) == ($want.spec | settings) and .metadata.finalizers == $want.metadata.finalizers' <<<"$live" >/dev/null; then
        report PASS "The ApplicationSet $name matches ${1##*/}"
    else report FAIL "The ApplicationSet $name differs from ${1##*/}" "Compare: oc get applicationset $name -n $INSTANCE_NS -o yaml. Then deploy the stage that is deployed again."; fi
    target=$(jq -r '.spec.template.spec.source.targetRevision // "nothing"' <<<"$live")
    [[ $target == "$revision" ]] || report FAIL "The ApplicationSet $name follows $(short "$target"), and this run expects $(short "$revision")" \
        "Name the approved release or pin with --revision, or return to main by deploying without it."
    # One reading of all Applications. Each can be healthy at its own commit, and together they would still be no release.
    if ! apps=$(read_list Application.v1alpha1.argoproj.io "$INSTANCE_NS"); then report PENDING "The Applications could not be read" "Resolve access, then rerun."
    elif [[ -z $expected ]]; then report PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
    else
        IFS='|' read -r wrong late < <(generated "$1" | jq -rs --argjson apps "$apps" --arg revision "$revision" --arg expected "$expected" '
            [.[].name as $id | {id: $id, app: ([$apps.items[] | select(.metadata.name == $id)][0] // {spec: {source: {targetRevision: $revision}}})}] as $all
            | [([$all[] | select(.app.spec.source.targetRevision != $revision) | .id] | join(", ")),
               ([$all[] | select(.app.spec.source.targetRevision == $revision and (.app.status.sync.status != "Synced" or .app.status.sync.revision != $expected)) | .id] | join(", "))] | join("|")')
        if [[ -n $wrong ]] && generating "$name"; then report PENDING "The ApplicationSet has not moved these Applications to $(short "$revision") yet: $wrong" "Allow a minute, then rerun."
        elif [[ -n $wrong ]]; then report FAIL "Mixed revisions. These Applications do not follow $(short "$revision"): $wrong" "Show the difference with: ./deployment/deploy.sh plan ${1##*/}. Deploying it again continues an interrupted move."; fi
        [[ -z $late ]] || report PENDING "These Applications have not reconciled commit ${expected:0:12} yet: $late" "Argo CD checks Git every few minutes. Rerun then."
        [[ -n $wrong$late ]] || report PASS "Every Application follows $(short "$revision") and has reconciled commit ${expected:0:12}"
    fi
    read -r errors states < <(jq -r '[(("ErrorOccurred", "ResourcesUpToDate") as $type | [.status.conditions[]? | select(.type == $type) | .status][0] // "Unknown")] | join(" ")' <<<"$live")
    if [[ $errors == True ]]; then report FAIL "The ApplicationSet $name reports an error" "Inspect: oc describe applicationset $name -n $INSTANCE_NS"
    elif [[ $states != True ]]; then report PENDING "The ApplicationSet $name has not generated every Application yet" "Inspect: oc describe applicationset $name -n $INSTANCE_NS"; fi
}

# The identity that Argo CD gives a resource: "<Application>:<API group>/<kind>:<namespace>/<name>".
IDENTITY='def identity($id): "\($id):\(.apiVersion | if contains("/") then split("/")[0] else "" end)/\(.kind):\(.metadata.namespace // "")/\(.metadata.name)";'
# untracked <ID>: "<kind> <name> <identity>" for each {want, live} that exists without the complete Argo CD identity it has as part of this Application.
untracked() {
    jq -r --arg id "$1" "$IDENTITY"'select(.live != null) | .live.metadata.annotations as $a | .want | identity($id) as $identity
        | select($a["argocd.argoproj.io/tracking-id"] != $identity or $a["argocd.argoproj.io/installation-id"] != "rhai-demo") | "\(.kind) \(.metadata.name) \($identity)"'
}

# The only existing resources that Argo CD may take over, by exact identity. ARCHITECTURE.md records the owner’s approval. Any other needs a new one.
HANDOFFS="platform-rhoai-core:dscinitialization.opendatahub.io/DSCInitialization:/default-dsci
platform-rhoai-core:opendatahub.io/OdhDashboardConfig:redhat-ods-applications/odh-dashboard-config"
# handoff <ID> <identity>: "allowed<tab><fields that Git changes>" from {want, live} if this takeover is approved and nothing owns the resource.
# Argo CD, a controller or a management label counts as an owner. Without output, the resource must not be adopted.
handoff() {
    grep -qxF -- "$2" <<<"$HANDOFFS" || return 0
    jq -r --arg id "$1" --arg identity "$2" "$IDENTITY$CHANGES"'select(.live != null and (.want | identity($id)) == $identity)
        | . as $pair | .live.metadata
        | select(.annotations["argocd.argoproj.io/tracking-id"] == null and (.ownerReferences // []) == [] and .labels["app.kubernetes.io/managed-by"] == null)
        | "allowed\t" + ([$pair | changed_fields | "\(.field) to \(.new | tojson) (now \(if .old == null then "unset" else .old | tojson end))"] | join(", "))'
}

# check_ownership <ID> [--existing]: every resource in Git exists and belongs to this Application alone. With --existing, one may be missing.
check_ownership() {
    local id=$1 kind name found=""
    if ! desired "$id" | compare >"$work/owned"; then : >"$work/owned"; report PENDING "The resources of $id could not be read" "Resolve access, then rerun."; return; fi
    while read -r kind name; do
        [[ -z ${2:-} ]] || continue
        found=true
        report PENDING "$kind $name does not exist" "Allow Argo CD to create it, then rerun."
    done < <(jq -r 'select(.live == null) | "\(.want.kind) \(.want.metadata.name)"' "$work/owned")
    while read -r kind name _; do
        found=true
        report FAIL "Argo CD does not track $kind $name for $id" "Identify its owner before any change."
    done < <(untracked "$id" <"$work/owned")
    [[ -n $found ]] || report PASS "Argo CD tracks all $(grep -c . "$work/owned") resources of $id"
}

# subscriptions <ID>: "<name> <namespace> <pinned build> [<other builds that OLM installs with it>]" for each Operator.
subscriptions() {
    desired "$1" | jq -r 'select(.kind == "Subscription")
        | "\(.metadata.name) \(.metadata.namespace) \(.spec.startingCSV) \(.metadata.annotations["rhai-demo/installs-with"] // "")"'
}

# required_apis <ID>: "<resource> <API>..." for each resource that names the APIs the platform needs from it, in the annotation rhai-demo/required-apis.
# check_operators checks what the installed build declares, and a build can stop declaring an API. This list is in Git, so it does not depend on the build.
required_apis() { desired "$1" | jq -r 'select(.metadata.annotations["rhai-demo/required-apis"] != null) | "\(.metadata.name) \(.metadata.annotations["rhai-demo/required-apis"])"'; }

# Kinds of Kubernetes itself, which Argo CD judges as part of the health of the Application.
NATIVE='["", "apps", "batch", "policy", "autoscaling", "networking.k8s.io", "rbac.authorization.k8s.io", "storage.k8s.io"]'
# Kinds that report no status, because they need none. check_operators judges Subscriptions.
NO_STATUS='["operators.coreos.com/Subscription", "operators.coreos.com/OperatorGroup", "user.openshift.io/Group", "kueue.x-k8s.io/ResourceFlavor",
    "infrastructure.opendatahub.io/HardwareProfile", "opendatahub.io/OdhDashboardConfig"]'
# check_status <ID> [--deployed]: every custom resource of the component reports that it is ready. Argo CD calls a custom resource healthy when it has
# no rule for its kind, so this reads the status itself: the main condition, then the phase. An unknown or missing status is pending and never passes.
# OpenShift reports LoadBalancerReady False for an internal gateway for good, so the step of the gateways judges that.
# It uses the comparison of check_ownership. With --deployed, a model may wait for paused GPU capacity.
check_status() {
    local total=0 waiting=0 kind name namespace reason
    while IFS='|' read -r kind name namespace reason; do
        total=$((total + 1))
        if [[ $kind == LLMInferenceService ]] && gpu_paused "$name"; then
            waiting=$((waiting + 1))
            if [[ ${2:-} == --deployed ]]; then report INFO "$kind $name is deployed and not ready, because GPU capacity is paused"; else
                report PENDING "$kind $name is not ready, because GPU capacity is paused" "Start it with ./deployment/deploy.sh gpu resume, after approval of the cost."; fi
        elif [[ -n $reason ]]; then
            waiting=$((waiting + 1))
            report PENDING "$kind $name is not ready ($reason)" "Inspect: oc describe $kind $name${namespace:+ -n $namespace}"
        fi
    done < <(jq -r --argjson native "$NATIVE" --argjson none "$NO_STATUS" 'select(.live != null)
        | (.want.apiVersion | if contains("/") then split("/")[0] else "" end) as $group | select($native | index($group) == null)
        | select("\($group)/\(.want.kind)" as $kind | $none | index($kind) == null) | .live as $live | (.live.status // {}) as $status
        | [$status.conditions[]?] as $all | ([("Ready", "Available", "Programmed", "Active", "Accepted") as $type | $all[] | select(.type == $type)][0]) as $main
        | ($status.phase // $status.state) as $phase
        | [(if ($status.observedGeneration // $main.observedGeneration // $live.metadata.generation // 0) < ($live.metadata.generation // 0) then "it has not processed the last change" else empty end),
           (if $main == null and $phase == null then "no status that this check knows" else empty end),
           (if $main != null and $main.status != "True" then "\($main.type): \($main.reason // $main.status)" else empty end),
           (if $phase != null and ($phase | ascii_downcase | IN("ready", "bound", "available", "active", "running", "succeeded") | not) then $phase else empty end),
           ($all[] | select(.type == "Degraded" and .status == "True") | "Degraded: \(.reason // "True")"),
           ($all[] | select((.type | IN("Ready", "LoadBalancerReady") | not) and (.type | endswith("Ready")) and .status != "True" and .severity != "Info" and .reason != "Removed") | "waiting for \(.type)")] as $reasons
        | [.want.kind, .want.metadata.name, .want.metadata.namespace // "", ($reasons | join(", "))] | join("|")' "$work/owned")
    ((waiting || !total)) || report PASS "Every custom resource of $1 reports that it is ready ($total)"
}
# gpu_paused <model>: someone paused it, or no node offers a GPU.
gpu_paused() {
    jq -se --arg name "$1" 'any(.[]; .want.kind == "LLMInferenceService" and .want.metadata.name == $name and .live.metadata.annotations["serving.kserve.io/stop"] == "true")' "$work/owned" >/dev/null ||
        read_list Node | jq -e '[.items[] | (.status.allocatable["nvidia.com/gpu"] // "0") | tonumber] | add // 0 | . == 0' >/dev/null
}

# The three outcomes of ADR 0012. The commands apply, validate and test each establish one.
#   deployed   the configuration is applied and everything runs that needs no GPU. --deployed accepts paused capacity, so a stage can follow the previous one.
#   ready      every service and all required capacity work. Paused GPU capacity is pending.
#   validated  the functional tests have shown the outcome that a user wants.
PROFILES=" openshift-ai-foundation models-as-a-service "
# profile <stage>: the profile that this stage completes, if it carries its name.
profile() { local name=${1##*/}; name=${name#[0-9][0-9]-}; [[ $PROFILES != *" $name "* ]] || echo "$name"; }
# validates <stage>: what is validated when all functional tests up to this stage pass: a profile, or a solution or demo at its last stage. Nothing for a part.
validates() {
    local module=${1%/argocd/overlays/*} stages
    if [[ $module == "$PLATFORM" ]]; then profile "$1"; return; fi
    stages=("$root/$module"/argocd/overlays/*/)
    [[ ${stages[${#stages[@]} - 1]%/} != "$root/$1" ]] || { module=${module%/gitops}; echo "${module##*/}"; }
}
# with_test <ID>...: those that have a functional test. The component check makes sure that none is missing that a profile requires.
with_test() { local id; for id; do ! step_file test "$id" >/dev/null || echo "$id"; done; }
# functional_tests <subject> <ID>...: run the functional test of every component of the subject that has one. They write and remove their own test data.
# Whatever did not show anything counts as skipped and is pending, whatever its exit code says.
functional_tests() {
    local subject=$1 id code tests
    shift
    tests=$(with_test "$@")
    [[ -n $tests ]] || { report FAIL "No functional test covers $subject, so nothing was tested" "Check whether it is ready with the command validate."; return; }
    for id in $tests; do
        echo "$id · functional test"
        code=0; run_step test "$id" 2>&1 | tee "$work/tested" || code=$?
        case $code in
            0) grep -q '^  PASS ' "$work/tested" || report PENDING "The functional test of $id showed no result, so it counts as skipped" "Correct the test, then rerun." ;;
            2) pending=$((pending + 1)) ;;
            *) failed=$((failed + 1)) ;;
        esac
    done
}

# ---- What every solution and demo builds on (ADR 0021) ----
# outside_platform <ID>...: those that belong to a solution or a demo.
outside_platform() { local id; for id; do [[ $(component_path "$id") == "$PLATFORM"/* ]] || echo "$id"; done; }
platform_stage() { local stages=("$root/$PLATFORM"/argocd/overlays/*/) at; at=${stages[${#stages[@]} - 1]%/}; echo "${at#"$root"/}"; }
platform_components() { generated "$(platform_stage)" | jq -r .name; }
# missing_from_platform: each component of the protected architecture that no stage deploys yet. Without one, each profile that no stage completes.
missing_from_platform() {
    local id name missing
    missing=$(sed -nE 's/^\| [A-Z]+ \| `([a-z0-9-]+)` \|.*/\1/p' "$root/$PLATFORM/ARCHITECTURE.md" | while IFS= read -r id; do
        grep -qE "name: $id\$" "$root/$PLATFORM"/argocd/overlays/*/applications.yaml || echo "$id"
    done)
    if [[ -z $missing ]]; then missing=$(for name in $PROFILES; do compgen -G "$root/$PLATFORM/argocd/overlays/*-$name" >/dev/null || echo "$name"; done); fi
    echo "${missing//$'\n'/, }"
}
# check_platform [--deployed]: the complete Platform with governed model access, at the same revision as this run.
check_platform() {
    local id missing
    echo "Enterprise AI Platform, which this builds on"
    missing=$(missing_from_platform)
    if [[ -n $missing ]]; then
        report PENDING "The Platform is incomplete. Git does not deploy these parts yet: $missing" "Complete it first. Every solution and demo needs governed model access. See $PLATFORM/ARCHITECTURE.md"
        return
    fi
    check_set "$(platform_stage)"
    for id in $(platform_components); do echo "$id"; check_component "$id" "$@"; done
}

# check_component <ID> [--deployed]: the Application, its resources and its Operators. Most components need no more. A validate step adds outcomes that no status reports.
check_component() {
    local id=$1 live target changed sync health at errors name apis
    shift
    if ! live=$(live_application "$id"); then report PENDING "Application $id could not be read" "Resolve access, then rerun."; return; fi
    if [[ $live == null ]]; then report FAIL "Application $id does not exist" "Deploy the stage that adds it."; return; fi
    target=$(jq -r '.spec.source.targetRevision // ""' <<<"$live")
    changed=$(mismatch "$id" <<<"$live")
    read -r sync health at errors < <(application_status <<<"$live")
    if [[ -n $changed || $target != "$revision" ]] && generating "$(component "$id" | jq -r .set)"; then
        report PENDING "The ApplicationSet has not updated Application $id yet, which follows $(short "$target")" "Allow a minute, then rerun."
    elif [[ -n $changed ]]; then
        report FAIL "Application $id is not the one in Git. $changed" "Find out what changed it, then deploy its stage again."
    elif [[ $target != "$revision" ]]; then
        report FAIL "Application $id follows $(short "$target"), and this run expects $(short "$revision")" "Name the approved release or pin with --revision, or deploy the present stage again."
    elif [[ $health == Degraded ]]; then
        report FAIL "Application $id is Degraded" "Inspect: oc describe applications.argoproj.io $id -n $INSTANCE_NS"
    elif [[ -n $errors && $errors != ComparisonError ]]; then
        report FAIL "Application $id reports $errors" "Inspect: oc describe applications.argoproj.io $id -n $INSTANCE_NS"
    elif [[ $sync != Synced || $health != Healthy ]]; then
        report PENDING "Application $id is $sync and $health${errors:+ ($errors)}" "Inspect: oc describe applications.argoproj.io $id -n $INSTANCE_NS"
    elif [[ -n $errors ]]; then # Argo CD could not compare with Git just now, for example because GitHub is unavailable.
        report PENDING "Application $id reports $errors" "Inspect: oc describe applications.argoproj.io $id -n $INSTANCE_NS"
    elif [[ -z $expected ]]; then
        report PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
    elif [[ $at != "$expected" ]]; then
        report PENDING "Application $id is at ${at:0:12}, not yet at ${expected:0:12}" "Argo CD checks Git every few minutes. Rerun then."
    else
        report PASS "Application $id is Synced and Healthy at ${at:0:12}"
    fi
    check_ownership "$id"
    check_operators "$id"
    while read -r name apis; do
        # shellcheck disable=SC2086
        check_apis "$name that the platform requires" $apis
    done < <(required_apis "$id")
    check_status "$id" "$@"
    check_outcome "$id" "$@"
}
# check_outcome <ID> [--deployed]: what no status reports, such as enforced authentication, from the validate step of the component if it has one.
check_outcome() {
    local id=$1 code=0
    shift
    step_file validate "$id" >/dev/null || return 0
    run_step validate "$id" "$@" || code=$?
    case $code in
        0) ;;
        2) pending=$((pending + 1)) ;;
        *) failed=$((failed + 1)) ;;
    esac
}

# check_operators <ID>: each Subscription matches Git, each pinned build runs and each API that the build declares is served.
check_operators() {
    local want name namespace csv live build changed installed phase updates apis
    while IFS= read -r want <&3; do
        read -r name namespace csv < <(jq -r '"\(.metadata.name) \(.metadata.namespace) \(.spec.startingCSV)"' <<<"$want")
        live=$(read_resource Subscription.v1alpha1.operators.coreos.com "$name" "$namespace") &&
            build=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$csv" "$namespace") &&
            updates=$(read_list InstallPlan.v1alpha1.operators.coreos.com "$namespace" | jq -r --arg csv "$csv" --arg build "${csv%%.*}." '[.items[]
                | select(.spec.approved | not) | .spec.clusterServiceVersionNames[] | select(. != $csv and startswith($build))] | unique | join(", ")') ||
            { report PENDING "The Operator $name could not be read" "Resolve access, then rerun."; continue; }
        installed=$(jq -r '.status.installedCSV // "nothing"' <<<"$live")
        phase=$(jq -r '.status.phase // "absent"' <<<"$build")
        # Only the fields in Git count. OLM and administrators may set others.
        changed=$(jq -r --argjson live "$live" '[.spec | to_entries[] | select($live != null and .value != $live.spec[.key]) | .key] | join(", ")' <<<"$want")
        [[ -z $changed ]] || report FAIL "The Subscription $name differs from Git: $changed" "Find out what changed it. Argo CD restores it while automated sync works."
        if [[ $phase == Failed ]]; then
            report FAIL "$csv failed" "Inspect: oc describe csv $csv -n $namespace"
        elif [[ $installed != "$csv" && $installed != nothing ]]; then
            report FAIL "Git pins $csv, and OLM reports $installed" "Continue the upgrade by deploying its stage again."
        elif [[ $installed != "$csv" || $phase != Succeeded ]]; then
            report PENDING "$csv is not installed yet ($phase)" "Inspect: oc get csv,installplan -n $namespace"
        else
            check_build "$build" "$namespace"
            apis=$(jq -r '[.spec.customresourcedefinitions.owned[]?.name] | unique | join(" ")' <<<"$build")
            # shellcheck disable=SC2086
            [[ -z $apis ]] || check_apis "$csv" $apis
        fi
        [[ -z $updates ]] || report INFO "Update available and not approved: $updates. Plan it under ADR 0015."
    done 3< <(desired "$1" | jq -c 'select(.kind == "Subscription")')
}
