#!/usr/bin/env bash
# Shared by deploy.sh, validate.sh and the checks inside each component. Source it. It changes nothing by itself.
# Builds on the cluster guard, reporting and Operator functions that bootstrap uses.

# shellcheck source=../../gitops/bootstrap/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../gitops/bootstrap/common.sh"
MARKER=rhai-demo

# resolve <ID>...: write the selection and its dependencies to $work/plan in deployment order, if everything in Git is valid.
resolve() {
    "$root/deployment/scripts/validate-components.sh" "$@" >"$work/plan" 2>"$work/error" && return
    while IFS= read -r line; do report FAIL "$line"; done <"$work/error"
    stop FAIL "The components in Git are not valid" "Fix the findings above. Nothing was changed."
}

# application <ID>: the Application in Git as JSON.
application() { ruby -ryaml -rjson -e 'puts JSON.generate(YAML.safe_load(File.read(ARGV[0])))' "$root/gitops/applications/$1.yaml"; }
live_application() { read_resource Application.v1alpha1.argoproj.io "$1" "$INSTANCE_NS"; }

# published <targetRevision>: the commit that Argo CD should report, or nothing if GitHub cannot be read.
published() {
    if [[ $1 =~ ^[0-9a-f]{40}$ ]]; then echo "$1"; else
        git ls-remote "$(jq -r '.spec.sourceRepos[0]' <<<"$project")" refs/heads/main 2>/dev/null | cut -f1 || true
    fi
}
project=$(render "$bootstrap/manifests/instance" | jq -c 'select(.kind == "AppProject")')

# application_status: "<sync> <health> <revision>" plus the types of any errors. Messages can contain private addresses.
application_status() {
    jq -r '"\(.status.sync.status // "Unknown") \(.status.health.status // "Unknown") \(.status.sync.revision // "none")"
        + ([.status.conditions[]? | select(.type | test("Error$")) | .type] | unique | map(" " + .) | join(""))'
}

# subscriptions <component directory>: "<name> <namespace> <pinned build>" for each Operator.
subscriptions() { render "$root/$1/manifests" | jq -r 'select(.kind == "Subscription") | "\(.metadata.name) \(.metadata.namespace) \(.spec.startingCSV)"'; }

# check_component <ID> <directory> [--readiness]: the Application first, then the component’s own checks.
check_component() {
    local id=$1 dir=$2 live target expected state sync health revision errors code=0
    shift 2
    if ! live=$(live_application "$id"); then report PENDING "Application $id could not be read" "Resolve access, then rerun."; return; fi
    if [[ $live == null ]]; then report FAIL "Application $id is not registered" "Run: ./deploy.sh --component $id"; return; fi
    target=$(jq -r '.spec.source.targetRevision // ""' <<<"$live")
    # A pinned commit is a valid choice for a release, so compare everything else.
    state=$(application "$id" | jq -c --argjson live "$live" --arg target "$target" '{want: (.spec.source.targetRevision = $target), live: $live}' | judge)
    [[ $state == current* ]] || { report FAIL "Application $id is not the one in Git" "Find out what changed it, then rerun deploy.sh."; return; }
    [[ $target =~ ^(refs/heads/main|[0-9a-f]{40})$ ]] || { report FAIL "Application $id follows an unapproved revision" "Use main or a full commit SHA."; return; }
    expected=$(published "$target")
    read -r sync health revision errors < <(application_status <<<"$live")
    if [[ $health == Degraded ]]; then
        report FAIL "Application $id is Degraded" "Inspect: oc describe application $id -n $INSTANCE_NS"
    elif [[ $sync != Synced || $health != Healthy ]]; then
        report PENDING "Application $id is $sync and $health${errors:+ ($errors)}" "Inspect: oc describe application $id -n $INSTANCE_NS"
    elif [[ -z $expected ]]; then
        report PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
    elif [[ $revision != "$expected" ]]; then
        report PENDING "Application $id is at ${revision:0:12}, not yet at ${expected:0:12}" "Argo CD checks main every few minutes. Rerun then."
    else
        report PASS "Application $id is Synced and Healthy at ${revision:0:12}"
    fi
    "$root/$dir/validate.sh" "$@" || code=$?
    case $code in
        0) ;;
        2) pending=$((pending + 1)) ;;
        *) failed=$((failed + 1)) ;;
    esac
}

# check_operators <component directory> <API>...: for a component’s validate.sh. Each pinned build runs and each API is served.
check_operators() {
    local dir=$1 name namespace csv installed phase unready updates api established
    shift
    while read -r name namespace csv <&3; do
        installed=$(read_resource Subscription.v1alpha1.operators.coreos.com "$name" "$namespace" | jq -r '.status.installedCSV // "nothing"') &&
            phase=$(read_resource ClusterServiceVersion.v1alpha1.operators.coreos.com "$csv" "$namespace" | jq -r '.status.phase // "absent"') &&
            unready=$(read_list Deployment.v1.apps "$namespace" | jq -r --arg csv "$csv" '[.items[] | select(.metadata.labels["olm.owner"] == $csv)
                | select((.status.availableReplicas // 0) < (.spec.replicas // 1)) | .metadata.name] | join(", ")') &&
            updates=$(read_list InstallPlan.v1alpha1.operators.coreos.com "$namespace" | jq -r --arg csv "$csv" --arg build "${csv%%.*}." '[.items[]
                | select(.spec.approved | not) | .spec.clusterServiceVersionNames[] | select(. != $csv and startswith($build))] | unique | join(", ")') ||
            { report PENDING "The Operator $name could not be read" "Resolve access, then rerun."; continue; }
        if [[ $phase == Failed ]]; then
            report FAIL "$csv failed" "Inspect: oc describe csv $csv -n $namespace"
        elif [[ $installed != "$csv" && $installed != nothing ]]; then
            report FAIL "Git pins $csv, and OLM reports $installed" "Continue the upgrade with deploy.sh."
        elif [[ $installed != "$csv" || $phase != Succeeded ]]; then
            report PENDING "$csv is not installed yet ($phase)" "Inspect: oc get csv,installplan -n $namespace"
        elif [[ -n $unready ]]; then
            report PENDING "$csv is installed, but not available: $unready" "Inspect: oc get pods -n $namespace"
        else
            report PASS "$csv is installed and available"
        fi
        [[ -z $updates ]] || report INFO "Update available and not approved: $updates. Plan it under ADR 0015."
    done 3< <(subscriptions "$dir")
    for api; do
        established=$(read_resource CustomResourceDefinition.v1.apiextensions.k8s.io "$api" |
            jq -r '[.status.conditions[]? | select(.type == "Established")][0].status // "absent"') || established=unreadable
        if [[ $established == True ]]; then report PASS "The API $api is served"; else
            report PENDING "The API $api is not served ($established)" "Inspect the Operator, then rerun."
        fi
    done
}
