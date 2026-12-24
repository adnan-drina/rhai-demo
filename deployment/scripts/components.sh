#!/usr/bin/env bash
# Shared by deploy.sh, validate.sh and the checks inside each component. Source it. It changes nothing by itself.

# shellcheck source=operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/operations.sh"
MARKER=rhai-demo

# resolve <ID>...: write the selection and its dependencies to $work/plan in deployment order, if everything in Git is valid.
resolve() {
    "$root/deployment/scripts/validate-components.sh" "$@" >"$work/plan" 2>"$work/error" && return
    while IFS= read -r line; do report FAIL "$line"; done <"$work/error"
    stop FAIL "The components in Git are not valid" "Fix the findings above. Nothing was changed."
}

# application <component directory>: the Application in Git as JSON. desired: the resources that it delivers, from manifests/ or an overlay in it.
application() { ruby -ryaml -rjson -e 'puts JSON.generate(YAML.safe_load(File.read(ARGV[0])))' "$root/$1/application.yaml"; }
desired() { render "$root/$(application "$1" | jq -r '.spec.source.path')"; }
live_application() { read_resource Application.v1alpha1.argoproj.io "$1" "$INSTANCE_NS"; }

# published <targetRevision>: the commit that Argo CD should report, or nothing if GitHub cannot be read.
published() {
    if [[ $1 =~ ^[0-9a-f]{40}$ ]]; then echo "$1"; else
        git ls-remote "$(jq -r '.spec.sourceRepos[0]' <<<"$project")" refs/heads/main 2>/dev/null | cut -f1 || true
    fi
}
project=$(render "$root/gitops/bootstrap/manifests/instance" | jq -c 'select(.kind == "AppProject")')

# application_status: "<sync> <health> <revision>" plus the types of any errors. Messages can contain private addresses.
# Argo CD warns with SharedResourceWarning when two Applications manage the same resource.
application_status() {
    jq -r '"\(.status.sync.status // "Unknown") \(.status.health.status // "Unknown") \(.status.sync.revision // "none")"
        + ([.status.conditions[]? | select(.type | test("Error$|^SharedResourceWarning$")) | .type] | unique | map(" " + .) | join(""))'
}

# deviations <component directory>: the settings of a live Application that differ from Git, except its revision. The complete spec counts, because Argo CD adds
# nothing to it and an extra field can turn reconciliation off. The finalizer would delete the resources together with the Application.
deviations() {
    jq -r --argjson git "$(application "$1")" '
        def value($path): try getpath($path) catch null;
        (.spec | if .syncPolicy.automated.enabled == true then del(.syncPolicy.automated.enabled) else . end) as $live
        | ($git.spec | .source.targetRevision = $live.source.targetRevision) as $want
        | [([$live, $want | paths(type != "object" and type != "array")] | unique[] | . as $path
                | select(($live | value($path)) != ($want | value($path))) | "spec." + (.[:(map(type == "number") | index(true))] | join("."))),
            (.metadata.finalizers[]? | select(startswith("resources-finalizer.argocd.argoproj.io")) | "metadata.finalizers"),
            (select(.metadata.annotations["argocd.argoproj.io/skip-reconcile"] == "true") | "metadata.annotations.argocd.argoproj.io/skip-reconcile")]
        | unique | join(", ")'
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
# Select fields by type, as the check of Core does. paths(scalars) would skip every field that Git sets to false or null.
# Argo CD, a controller or a management label counts as an owner. Without output, the resource must not be adopted.
handoff() {
    grep -qxF -- "$2" <<<"$HANDOFFS" || return 0
    jq -r --arg id "$1" --arg identity "$2" "$IDENTITY"'select(.live != null and (.want | identity($id)) == $identity)
        | .live as $live | .want as $want | .live.metadata
        | select(.annotations["argocd.argoproj.io/tracking-id"] == null and (.ownerReferences // []) == [] and .labels["app.kubernetes.io/managed-by"] == null)
        | ["allowed", ([$want | paths(type != "object" and type != "array") | select(.[0] == "spec") | . as $path
            | select((try ($live | getpath($path)) catch null) != ($want | getpath($path))) | map(tostring) | join(".")] | join(", "))] | @tsv'
}

# check_ownership <ID> <directory> [--existing]: every resource in Git exists and belongs to this Application alone. With --existing, one may be missing.
check_ownership() {
    local id=$1 kind name found=""
    if ! desired "$2" | compare >"$work/owned"; then report PENDING "The resources of $id could not be read" "Resolve access, then rerun."; return; fi
    while read -r kind name; do
        [[ -z ${3:-} ]] || continue
        found=true
        report PENDING "$kind $name does not exist" "Allow Argo CD to create it, then rerun."
    done < <(jq -r 'select(.live == null) | "\(.want.kind) \(.want.metadata.name)"' "$work/owned")
    while read -r kind name _; do
        found=true
        report FAIL "Argo CD does not track $kind $name for $id" "Identify its owner before any change."
    done < <(untracked "$id" <"$work/owned")
    [[ -n $found ]] || report PASS "Argo CD tracks all $(grep -c . "$work/owned") resources of $id"
}

# subscriptions <component directory>: "<name> <namespace> <pinned build> [<other builds that OLM installs with it>]" for each Operator.
subscriptions() {
    desired "$1" | jq -r 'select(.kind == "Subscription")
        | "\(.metadata.name) \(.metadata.namespace) \(.spec.startingCSV) \(.metadata.annotations["rhai-demo/installs-with"] // "")"'
}

# check_component <ID> <directory> [--readiness]: the Application and its resources first, then the component’s own checks.
check_component() {
    local id=$1 dir=$2 live target expected state changed sync health revision errors code=0
    shift 2
    if ! live=$(live_application "$id"); then report PENDING "Application $id could not be read" "Resolve access, then rerun."; return; fi
    if [[ $live == null ]]; then report FAIL "Application $id is not registered" "Run: ./deployment/scripts/deploy.sh --component $id"; return; fi
    target=$(jq -r '.spec.source.targetRevision // ""' <<<"$live")
    state=$(application "$dir" | jq -c --argjson live "$live" '{want: ., live: $live}' | judge)
    [[ $state != foreign* ]] || { report FAIL "Application $id is not the one in Git" "Identify its owner before any change."; return; }
    # A pinned commit is a valid choice for a release, so compare everything else.
    changed=$(deviations "$dir" <<<"$live")
    [[ -z $changed ]] || report FAIL "Application $id is not the one in Git: $changed" "Find out what changed it. Then rerun deploy.sh, which names any setting that you have to remove yourself."
    [[ $target =~ ^(refs/heads/main|[0-9a-f]{40})$ ]] || { report FAIL "Application $id follows an unapproved revision" "Use main or a full commit SHA."; return; }
    expected=$(published "$target")
    read -r sync health revision errors < <(application_status <<<"$live")
    if [[ $health == Degraded ]]; then
        report FAIL "Application $id is Degraded" "Inspect: oc describe application $id -n $INSTANCE_NS"
    elif [[ -n $errors && $errors != ComparisonError ]]; then
        report FAIL "Application $id reports $errors" "Inspect: oc describe application $id -n $INSTANCE_NS"
    elif [[ $sync != Synced || $health != Healthy ]]; then
        report PENDING "Application $id is $sync and $health${errors:+ ($errors)}" "Inspect: oc describe application $id -n $INSTANCE_NS"
    elif [[ -n $errors ]]; then # Argo CD could not compare with Git just now, for example because GitHub is unavailable.
        report PENDING "Application $id reports $errors" "Inspect: oc describe application $id -n $INSTANCE_NS"
    elif [[ -z $expected ]]; then
        report PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
    elif [[ $revision != "$expected" ]]; then
        report PENDING "Application $id is at ${revision:0:12}, not yet at ${expected:0:12}" "Argo CD checks main every few minutes. Rerun then."
    else
        report PASS "Application $id is Synced and Healthy at ${revision:0:12}"
    fi
    check_ownership "$id" "$dir"
    "$root/$dir/validate.sh" "$@" || code=$?
    case $code in
        0) ;;
        2) pending=$((pending + 1)) ;;
        *) failed=$((failed + 1)) ;;
    esac
}

# check_operators <component directory> <API>...: for a component’s validate.sh. Each Subscription matches Git, each pinned build runs and each API is served.
check_operators() {
    local dir=$1 want name namespace csv live build changed installed phase updates api established
    shift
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
            report FAIL "Git pins $csv, and OLM reports $installed" "Continue the upgrade with deploy.sh."
        elif [[ $installed != "$csv" || $phase != Succeeded ]]; then
            report PENDING "$csv is not installed yet ($phase)" "Inspect: oc get csv,installplan -n $namespace"
        else
            check_build "$build" "$namespace"
        fi
        [[ -z $updates ]] || report INFO "Update available and not approved: $updates. Plan it under ADR 0015."
    done 3< <(desired "$dir" | jq -c 'select(.kind == "Subscription")')
    for api; do
        established=$(read_resource CustomResourceDefinition.v1.apiextensions.k8s.io "$api" |
            jq -r '[.status.conditions[]? | select(.type == "Established")][0].status // "absent"') || established=unreadable
        if [[ $established == True ]]; then report PASS "The API $api is served"; else
            report PENDING "The API $api is not served ($established)" "Inspect the Operator, then rerun."
        fi
    done
}
