#!/usr/bin/env bash
# Read-only environment preflight. Run it before GitOps bootstrap and after every restart or rebuild.
# deploy.sh and bootstrap.sh call it. Arguments: --environment rhdp-aws [--for-bootstrap]
#   --for-bootstrap  Base the exit code only on findings that affect GitOps bootstrap. The report stays complete.
#
# Side effects: none on the cluster. Responses go to a private temporary directory, removed on exit.
# Reruns are safe and need no cleanup. Endpoints, account names and raw API errors are never printed.
# Exit codes: 0 passed, 1 failed, 2 pending or warnings. Expected absences do not affect the result.
set -euo pipefail
umask 077

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." >/dev/null && pwd -P)
# shellcheck source=../lib/guard.sh
source "$root/deployment/lib/guard.sh"

BOOT="GitOps bootstrap"
ALL="$BOOT and all Platform components"
for_bootstrap=""
passed=0 expected=0 warnings=0 pending=0 failed=0 boot_failed=0 boot_open=0
work= finished=

usage() { echo "Usage: ./deployment/deploy.sh preflight [--environment <a directory in deployment/environments/>]"; }

# ---- Reporting ----

section() { printf '\n%s\n' "$1"; }

# report <PASS|EXPECTED|WARN|PENDING|FAIL> <finding> [affected activity] [next action]
report() {
    printf '  %-9s %s\n' "$1" "$2"
    [[ -z ${3:-} ]] || printf '  %-9s Affects: %s\n' '' "$3"
    [[ -z ${4:-} ]] || printf '  %-9s Action: %s\n' '' "$4"
    case "$1" in
        PASS) passed=$((passed + 1)) ;;
        EXPECTED) expected=$((expected + 1)) ;;
        WARN) warnings=$((warnings + 1)) ;;
        PENDING) pending=$((pending + 1)) ;;
        *) failed=$((failed + 1)) ;;
    esac
    if [[ ${3:-} == "$BOOT"* ]]; then
        case "$1" in
            FAIL) boot_failed=$((boot_failed + 1)) ;;
            WARN | PENDING) boot_open=$((boot_open + 1)) ;;
        esac
    fi
}

finish() {
    finished=true
    section "Summary"
    echo "  $passed passed, $expected expected absences, $warnings warnings, $pending pending, $failed blocking"
    if ((boot_failed)); then
        echo "  Next step: $BOOT is blocked by $boot_failed finding(s)."
    elif ((boot_open)); then
        echo "  Next step: review $boot_open open finding(s) before $BOOT."
    else
        echo "  Next step: no finding blocks $BOOT."
    fi
    if [[ -n $for_bootstrap ]]; then
        if ((boot_failed)); then exit 1; fi
        if ((boot_open)); then exit 2; fi
        exit 0
    fi
    if ((failed)); then exit 1; fi
    if ((warnings + pending)); then exit 2; fi
    exit 0
}

# An unexpected error must not look like a result.
cleanup() {
    local status=$?
    rm -rf "$work"
    [[ -z $finished ]] || exit "$status"
    echo "  Preflight stopped unexpectedly, so its findings are incomplete. $BOOT stays blocked until a rerun completes." >&2
    exit 1
}

stop() {
    report FAIL "$1" "$ALL" "$2"
    echo "  Stopped. The remaining checks did not run."
    finish
}

# ---- Collection ----

oc_get() { oc --request-timeout=15s get "$@"; }

# Collect in parallel, eight requests at a time. Keep a failed request distinct from an empty result.
requests=0
fetch() {
    local key=$1
    shift
    { oc_get "$@" -o json >"$work/$key.part" 2>"$work/$key.err" && mv "$work/$key.part" "$work/$key.json"; } &
    requests=$((requests + 1))
    if ((requests % 8 == 0)); then wait; fi
}

# loaded <key> <description> <affected activity>: report missing evidence without quoting the API error.
loaded() {
    local reason="the request failed"
    [[ ! -s "$work/$1.json" ]] || return 0
    if grep -qi 'forbidden' "$work/$1.err" 2>/dev/null; then
        reason="permission denied"
    elif grep -qiE 'timeout|timed out|deadline|refused|no such host' "$work/$1.err" 2>/dev/null; then
        reason="the API did not respond in time"
    fi
    report PENDING "$2 could not be read, $reason" "$3" "Resolve access, then rerun."
    return 1
}

# Definitions shared by the queries below.
JQ_DEFS='
def condition($t): [.status.conditions[]? | select(.type == $t) | .status][0] // "Unknown";
def accelerated: test("^[gp][0-9]");
def instance: .metadata.labels["node.kubernetes.io/instance-type"] // "unknown";
def controlplane: .metadata.labels | has("node-role.kubernetes.io/control-plane") or has("node-role.kubernetes.io/master");
def gpunode: (instance | accelerated) or ((.status.capacity["nvidia.com/gpu"] // "0") | tonumber > 0);
def baseworker: (controlplane | not) and (gpunode | not);
def gpuset: ((.metadata.annotations["machine.openshift.io/GPU"] // "0") | tonumber > 0)
    or ((.spec.template.spec.providerSpec.value.instanceType // "") | accelerated);
def tracked: (.metadata.annotations["argocd.argoproj.io/tracking-id"] // "") != "";
def repo: sub("^git@(?<h>[^:]+):"; "https://\(.h)/") | sub("\\.git$"; "") | ascii_downcase;
def repos: [.spec.source.repoURL?, .spec.sources[]?.repoURL?] | map(strings | repo);
def copied: (.metadata.labels // {} | has("olm.copiedFrom")) or .status.reason == "Copied";
def packages: [(.metadata.labels // {} | keys[] | select(startswith("operators.coreos.com/")) | ltrimstr("operators.coreos.com/")),
    (.metadata.annotations["operatorframework.io/properties"] // "{}" | fromjson? | .properties[]? | select(.type == "olm.package") | .value.packageName)];
def names($package; $ns): . == $package or . == ("\($package).\($ns)" | .[:63] | sub("[-._]+$"; ""));
def build($package): .metadata.name | . == $package or (split(".") | .[0] == ($builds[$package] // $package) and (.[1] // "" | test("^v?[0-9]")));
def installs($package): select(copied | not) | .metadata.namespace as $ns | packages as $known
    | select(any($known[]; names($package; $ns)) or ($known == [] and build($package)));
def counted: group_by(.) | map("\(length) × \(.[0])") | join(", ");
'
# query <key> <filter> [jq arguments]
query() {
    local key=$1 filter=$2
    shift 2
    jq -r --argjson builds "$builds" "$@" "$JQ_DEFS $filter" "$work/$key.json"
}

has_crd() { grep -qE "/($1)\$" "$work/crds"; }

# Verified HTTPS only. Fall back to the cluster’s published ingress CA for a self-signed chain.
probe() {
    local url=$1 code status=0
    set -- --silent --output /dev/null --write-out '%{http_code}' --proto '=https' --connect-timeout 5 --max-time 15
    # -q ignores a local curlrc that could disable verification.
    code=$(curl -q "$@" "$url" 2>/dev/null) || status=$?
    trust="publicly trusted certificate"
    if [[ $status == 60 && -s "$work/ingress-ca.crt" ]]; then
        status=0
        code=$(curl -q "$@" --cacert "$work/ingress-ca.crt" "$url" 2>/dev/null) || status=$?
        trust="cluster ingress CA"
    fi
    case "$status" in
        0) [[ $code == [23]?? ]] && return 0; problem="HTTP $code" ;;
        6) problem="DNS lookup failed" ;;
        35 | 60) problem="certificate verification failed" ;;
        *) problem="no connection or timeout" ;;
    esac
    return 1
}

# ---- Local tooling, configuration and target ----

# Inspect the active cluster locally. A missing skip flag means verification is on.
api_tls_mode() {
    oc config view --minify -o json 2>/dev/null |
        jq -er '
            select((.clusters | length) == 1) | .clusters[0].cluster
            | select(.server | type == "string" and startswith("https://"))
            | if .["insecure-skip-tls-verify"] == true then "skipped"
              elif (has("insecure-skip-tls-verify") | not) or .["insecure-skip-tls-verify"] == false then "verified"
              else empty end' 2>/dev/null
}

check_local() {
    local tool missing="" file
    section "Local access and target"
    for tool in oc jq ruby curl git; do
        command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
    done
    [[ -z $missing ]] || stop "Missing local tools:$missing" "Install them, then rerun."

    for file in "$environment_file" "$root/versions.yaml"; do
        ruby -ryaml -rjson -e 'puts JSON.generate(YAML.safe_load(File.read(ARGV[0])))' "$file" \
            >"$work/$(basename "$file" .yaml).json" 2>/dev/null ||
            stop "${file#"$root"/} is missing or invalid YAML" "Restore the file from Git."
    done
    jq -e --arg name "$environment" '.name == $name and (.cloud | type == "string")
        and (.cluster.controlPlaneNodes | type == "number") and (.cluster.baseWorkers.count | type == "number")
        and (.cluster.baseWorkers.instanceType | type == "string")
        and (.options.enableOpenShiftLightspeed | type == "boolean") and (.options.precreateUsers | type == "boolean")' \
        "$work/environment.json" >/dev/null ||
        stop "environment.yaml lacks an expected field" "Compare it with the rhdp-aws definition."
    # Some Operators name their builds differently from their package. The builds pinned in Git show how. RHDP supplies cert-manager, so Git has no pin for it.
    builds=$(ruby -E UTF-8 -ryaml -rjson -e 'found = Dir[ARGV[0]].flat_map { |f| YAML.load_stream(File.read(f)).select { |r| r.is_a?(Hash) && r["kind"] == "Subscription" } }
        puts JSON.generate(found.to_h { |r| [r["spec"]["name"], r["spec"]["startingCSV"].split(".")[0]] }.merge("openshift-cert-manager-operator" => "cert-manager-operator"))' \
        "$root/{deployment/bootstrap,gitops/{platform,solutions/*}/*/*}/operator/**/*.yaml" 2>/dev/null) || stop "An Operator Subscription in Git is invalid" "Restore the file from Git."
    jq -e '.products.openshift.version | type == "string"' "$work/versions.json" >/dev/null ||
        stop "versions.yaml has no approved OpenShift release" "Ask the project owner to select a target."
    report PASS "Tools, environment definition and version catalog are available"

    load_env 2>/dev/null || stop "This checkout has no usable .env" "Copy env.example to .env and set both guard values."
    api_tls=$(api_tls_mode) || stop "Cannot determine API certificate verification" "Check the active oc configuration."
    if [[ $api_tls == skipped ]]; then
        [[ $environment == rhdp-aws ]] ||
            stop "The oc login skips API certificate verification outside rhdp-aws" "Use a trusted cluster CA."
        printf '  %-9s %s\n' INFO "RHDP demo login skips API certificate verification. Server identity is unverified."
    fi
    check_oc_logged_in 2>/dev/null ||
        stop "The active login does not match this checkout’s expected server and user" \
            "Check .env, then log in to the intended cluster."
    report PASS "Login matches the expected server URL and user"

    case "$(oc --request-timeout=15s auth can-i '*' '*' --all-namespaces 2>/dev/null || true)" in
        yes) report PASS "The supplied administrator has cluster-admin access" ;;
        no) report FAIL "The current user lacks cluster-admin access" "$ALL" "Log in as the RHDP-supplied administrator." ;;
        *) report PENDING "Administrator access could not be checked" "$ALL" "Resolve access, then rerun." ;;
    esac
}

collect() {
    local product package
    fetch clusterversion clusterversions.config.openshift.io version
    fetch clusteroperators clusteroperators.config.openshift.io
    fetch infrastructure infrastructures.config.openshift.io cluster
    fetch nodes nodes
    fetch csrs certificatesigningrequests.certificates.k8s.io
    fetch machinesets machinesets.machine.openshift.io -n openshift-machine-api
    fetch oauth oauths.config.openshift.io cluster
    fetch users users.user.openshift.io
    fetch groups groups.user.openshift.io
    fetch storageclasses storageclasses.storage.k8s.io
    fetch volumes persistentvolumes
    fetch ingress ingresscontrollers.operator.openshift.io -n openshift-ingress-operator
    fetch routes routes.route.openshift.io -n openshift-console
    # Never extend trust to another endpoint using a CA from an unverified API.
    if [[ $api_tls == verified ]]; then
        fetch ingressca configmaps default-ingress-cert -n openshift-config-managed
    fi
    fetch registry configs.imageregistry.operator.openshift.io cluster
    fetch catalogs catalogsources.operators.coreos.com -n openshift-marketplace
    fetch catalogpods pods -n openshift-marketplace
    fetch subscriptions subscriptions.operators.coreos.com --all-namespaces
    fetch csvs clusterserviceversions.operators.coreos.com --all-namespaces -l '!olm.copiedFrom'
    fetch certmanager deployments.apps -n cert-manager
    while read -r product; do
        package=$(package_for "$product")
        [[ -z $package ]] || fetch "package-$product" packagemanifests.packages.operators.coreos.com "$package" -n openshift-marketplace
    done < <(jq -r '.products | to_entries[] | select(.value | has("channel")) | .key' "$work/versions.json")
    # Only the name is kept. The Secret content is never written or printed.
    { oc_get secrets kubeadmin -n kube-system --ignore-not-found -o name >"$work/kubeadmin.part" 2>/dev/null &&
        mv "$work/kubeadmin.part" "$work/kubeadmin"; } &
    { oc_get customresourcedefinitions.apiextensions.k8s.io -o name >"$work/crds.part" 2>/dev/null &&
        mv "$work/crds.part" "$work/crds"; } &
    wait
    [[ ! -s "$work/ingressca.json" ]] || query ingressca '.data["ca-bundle.crt"] // empty' >"$work/ingress-ca.crt"

    # These APIs exist only after their Operator is installed.
    [[ -s "$work/crds" ]] || return 0
    if has_crd 'argocds\.argoproj\.io'; then fetch argocds argocds.argoproj.io --all-namespaces; fi
    if has_crd 'applications\.argoproj\.io'; then fetch applications applications.argoproj.io --all-namespaces; fi
    if has_crd 'clusterissuers\.cert-manager\.io'; then fetch issuers clusterissuers.cert-manager.io; fi
    if has_crd 'clusterpolicies\.nvidia\.com'; then fetch clusterpolicies clusterpolicies.nvidia.com; fi
    if has_crd 'olsconfigs\.ols\.openshift\.io'; then fetch olsconfigs olsconfigs.ols.openshift.io --show-managed-fields; fi
    wait
}

# ---- Supplied by RHDP ----

check_cluster() {
    local target version channel client bad settling unclear
    section "Supplied by RHDP · OpenShift release and health"
    target=$(jq -r '.products.openshift.version' "$work/versions.json")
    if loaded clusterversion "The OpenShift version" "$ALL"; then
        version=$(query clusterversion '.status.desired.version')
        channel=$(query clusterversion '.spec.channel // ""')
        if [[ $version == "$target".* ]]; then
            report PASS "OpenShift $version matches the approved $target release"
        else
            report FAIL "OpenShift $version does not match the approved $target release" "$ALL" \
                "Order the approved release or ask the project owner to review versions.yaml."
        fi
        if [[ $channel == *-"$target" ]]; then
            report PASS "Update channel is $channel"
        else
            report WARN "Update channel ${channel:-(none)} does not follow $target" "OpenShift updates" \
                "Confirm the channel with the project owner. Preflight changes nothing."
        fi
        case "$(query clusterversion '[condition("Available"), condition("Failing"), condition("Progressing")] | join(" ")')" in
            "True False False") report PASS "The cluster version is available and settled" ;;
            "True False "*) report WARN "An OpenShift update is still progressing" "$ALL" "Wait for it to finish, then rerun." ;;
            *) report FAIL "The cluster version is unavailable or failing" "$ALL" "Inspect: oc get clusterversion" ;;
        esac
        # Clients downloaded from the web console report only a build version, such as 5.0.0-<build>.
        client=$(oc version --client -o json 2>/dev/null \
            | jq -r '.releaseClientVersion // .clientVersion.gitVersion // "" | split("-")[0] // ""' || true)
        if [[ ! $client =~ ^[0-9]+\.[0-9]+(\.|$) || ! $version =~ ^[0-9]+\.[0-9]+(\.|$) ]]; then
            report PENDING "The oc client and cluster releases cannot be compared" "Later deployment scripts" \
                "Check oc version, then install an oc client for $target if needed."
        elif jq -en --arg c "$client" --arg s "$version" \
            'def minor: split(".")[:2] | map(tonumber); ($c | minor) < ($s | minor)' >/dev/null; then
            report WARN "The oc client $client is older than the cluster" "Later deployment scripts" \
                "Install the $target client from the web console."
        else
            report PASS "The oc client $client is not older than the cluster"
        fi
    fi
    if loaded clusteroperators "Cluster Operators" "$ALL"; then
        bad=$(query clusteroperators '[.items[] | select(condition("Available") != "True" or condition("Degraded") == "True") | .metadata.name] | join(", ")')
        settling=$(query clusteroperators '[.items[] | select(condition("Progressing") == "True") | .metadata.name] | join(", ")')
        unclear=$(query clusteroperators '[.items[] | select(any(condition("Degraded", "Progressing"); . == "Unknown")) | .metadata.name] | join(", ")')
        if [[ -n $bad || $(query clusteroperators '.items | length') == 0 ]]; then
            report FAIL "Unavailable or degraded cluster Operators: ${bad:-none reported}" "$ALL" \
                "After a restart, wait a few minutes and rerun. Otherwise inspect: oc get clusteroperators"
        elif [[ -n $unclear ]]; then
            report PENDING "Cluster Operators with incomplete status: $unclear" "$ALL" "Inspect: oc get clusteroperators"
        elif [[ -n $settling ]]; then
            report WARN "Cluster Operators still progressing: $settling" "$ALL" "Wait after a restart, then rerun."
        else
            report PASS "All $(query clusteroperators '.items | length') cluster Operators are available"
        fi
    fi
}

# compare_nodes <label> <actual> <expected>
compare_nodes() {
    if (($2 == $3)); then
        report PASS "$2 $1 as requested"
    elif (($2 < $3)); then
        report FAIL "Only $2 of $3 requested $1" "Platform capacity" "Raise the difference with RHDP."
    else
        report WARN "$2 $1, more than the $3 requested" "Platform capacity" "Identify who added them before continuing."
    fi
}

check_infrastructure() {
    local cloud actual region type other bad count short
    section "Supplied by RHDP · AWS infrastructure and base nodes"
    if loaded infrastructure "The infrastructure provider" "$ALL"; then
        cloud=$(jq -r '.cloud | ascii_upcase' "$work/environment.json")
        actual=$(query infrastructure '.status.platformStatus.type // ""')
        region=$(query infrastructure '.status.platformStatus.aws.region // ""')
        if [[ -z $actual ]]; then
            report PENDING "The cluster does not report its infrastructure provider" "$ALL" "Inspect: oc get infrastructure cluster"
        elif [[ $(tr '[:lower:]' '[:upper:]' <<<"$actual") == "$cloud" ]]; then
            report PASS "Runs on $actual${region:+ in $region}"
            [[ -n $region ]] || report PENDING "The cluster does not report its $actual region" \
                "platform-gpu-workers" "Confirm the region with RHDP before checking quota or adding workers."
        else
            report FAIL "Runs on $actual instead of $cloud" "$ALL" "Check that .env names the intended cluster."
        fi
    fi
    if loaded nodes "Nodes" "$ALL"; then
        compare_nodes "control-plane nodes" "$(query nodes '[.items[] | select(controlplane)] | length')" \
            "$(jq '.cluster.controlPlaneNodes' "$work/environment.json")"
        compare_nodes "base workers" "$(query nodes '[.items[] | select(baseworker)] | length')" \
            "$(jq '.cluster.baseWorkers.count' "$work/environment.json")"
        type=$(jq -r '.cluster.baseWorkers.instanceType' "$work/environment.json")
        other=$(query nodes '[.items[] | select(baseworker) | instance | select(. != $type)] | counted' --arg type "$type")
        if [[ -z $other ]]; then
            report PASS "Base workers use $type. Control plane uses $(query nodes '[.items[] | select(controlplane) | instance] | counted')"
        else
            report WARN "Base workers differ from the requested $type: $other" "Platform capacity" "Raise the difference with RHDP."
        fi
        # GPU workers are judged separately because bootstrap does not depend on them.
        bad=$(query nodes '[.items[] | select((gpunode | not) and condition("Ready") != "True")] | length')
        if ((bad)); then
            report FAIL "$bad node(s) are not Ready" "$ALL" "After a restart, check nodes and pending certificate requests."
        else
            report PASS "All $(query nodes '[.items[] | select(gpunode | not)] | length') control-plane and base worker nodes are Ready"
        fi
        count=$(query nodes '[.items[] | select((gpunode | not) and .spec.unschedulable == true)] | length')
        if ((count)); then
            report WARN "$count node(s) are cordoned" "$ALL" "Follow the documented restart procedure to restore scheduling."
        fi
    fi
    if loaded csrs "Certificate requests" "Node recovery after a restart"; then
        count=$(query csrs '[.items[] | select((.status.conditions // []) | length == 0)] | length')
        if ((count)); then
            report WARN "$count certificate request(s) await approval" "Node recovery after a restart" \
                "Review each request before an administrator approves it."
        else
            report PASS "No certificate requests are pending"
        fi
    fi
    if loaded machinesets "Compute MachineSets" "platform-gpu-workers"; then
        short=$(query machinesets '[.items[] | select((.status.readyReplicas // 0) < (.spec.replicas // 0))] | length')
        if [[ $(query machinesets '[.items[] | select(gpuset | not)] | length') == 0 ]]; then
            report PENDING "No base MachineSet to use as a reference" "platform-gpu-workers" "Confirm how this cluster provisions machines."
        elif ((short)); then
            report WARN "$short MachineSet(s) have fewer ready machines than requested" "Platform capacity" \
                "Inspect: oc -n openshift-machine-api get machinesets,machines"
        else
            report PASS "All $(query machinesets '.items | length') MachineSets have their requested machines"
        fi
    fi
}

check_identity() {
    local providers issuer total personas users groups=""
    section "Supplied by RHDP · Identity"
    if loaded oauth "Identity providers" "platform-access"; then
        providers=$(query oauth '[.spec.identityProviders[]?.type] | counted')
        if [[ -n $providers ]]; then
            report PASS "Identity providers to preserve: $providers"
        else
            report EXPECTED "No identity provider yet. platform-access configures one."
        fi
        while read -r issuer; do
            if probe "${issuer%/}/.well-known/openid-configuration"; then
                report PASS "OpenID sign-in service answers over verified HTTPS ($trust)"
            else
                report WARN "OpenID sign-in service check failed, $problem" "New logins and platform-access" \
                    "Check the identity service before the current session expires."
            fi
        done < <(query oauth '.spec.identityProviders[]? | select(.type == "OpenID") | .openID.issuer')
        if [[ ! -f "$work/kubeadmin" ]]; then
            report PENDING "The kubeadmin account could not be checked" "Administrator recovery" "Resolve access, then rerun."
        elif [[ -s "$work/kubeadmin" ]]; then
            report PASS "kubeadmin remains available for administrator recovery"
        elif [[ -n $providers ]]; then
            report PASS "kubeadmin is absent, so administrator login depends on the identity provider"
        else
            report FAIL "Neither kubeadmin nor an identity provider exists" "platform-access and every new login" \
                "Restore administrator access with RHDP before the current session expires."
        fi
    fi
    # Names show that a record exists. They never prove sign-in, group membership or permissions.
    personas='[.items[].metadata.name | select(. == "ai-admin" or . == "ai-developer")] | sort | join(", ")'
    if loaded groups "Groups" "platform-access"; then
        groups=$(query groups "$personas")
        [[ -z $groups ]] || report PASS "Groups recorded: $groups. Membership and permissions were not tested"
    fi
    if loaded users "Users" "platform-access"; then
        total=$(query users '.items | length')
        users=$(query users "$personas")
        if [[ $users == "ai-admin, ai-developer" ]]; then
            report PASS "Users recorded: $users. Sign-in and permissions were not tested"
        elif [[ -n $users ]]; then
            report WARN "Only one demo user is recorded: $users" "platform-access" "Check the identity configuration and first sign-in of the other user."
        elif [[ -n $groups ]]; then
            report PENDING "Demo groups exist without the ai-admin and ai-developer users" "platform-access" \
                "Check who owns the groups. Users can be missing until their first sign-in."
        elif ((total <= 1)) || [[ $(jq '.options.precreateUsers' "$work/environment.json") == true ]]; then
            report EXPECTED "Demo identities are not configured ($total user recorded). platform-access provisions them."
        else
            report WARN "$total users exist although pre-created users were not requested" "platform-access" \
                "Identify them and preserve existing access."
        fi
    fi
}

check_storage_and_network() {
    local defaults class bound host state index
    section "Supplied by RHDP · Storage, network and registry"
    if loaded storageclasses "Storage classes" "Platform persistent storage"; then
        defaults=$(query storageclasses '[.items[] | select(.metadata.annotations["storageclass.kubernetes.io/is-default-class"] == "true")] | length')
        class=$(query storageclasses '[.items[] | select(.metadata.annotations["storageclass.kubernetes.io/is-default-class"] == "true") | .metadata.name] | join(", ")')
        if [[ $defaults == 0 ]]; then
            report FAIL "No default storage class among $(query storageclasses '.items | length')" "platform-rhoai-operator and persistent services" \
                "Restore exactly one default class with dynamic provisioning."
        elif [[ $defaults != 1 ]]; then
            report WARN "Several default storage classes: $class" "Platform persistent storage" "Keep exactly one default."
        elif [[ $(query storageclasses '.items[] | select(.metadata.name == $class) | .provisioner' --arg class "$class") == kubernetes.io/no-provisioner ]]; then
            report FAIL "Default storage class $class cannot provision volumes" "platform-rhoai-operator and persistent services" \
                "Select a default class with dynamic provisioning."
        elif loaded volumes "Persistent volumes" "Platform persistent storage"; then
            bound=$(query volumes '[.items[] | select(.spec.storageClassName == $class and .status.phase == "Bound")] | length' --arg class "$class")
            if ((bound)); then
                report PASS "$class is the only default storage class and serves $bound bound volume(s)"
            else
                report PENDING "$class is the only default storage class, with no bound volume to prove provisioning" \
                    "Platform persistent storage" "Verify the first claim when a component creates one."
            fi
        fi
    fi
    if loaded ingress "The ingress controller" "$ALL"; then
        state=$(query ingress '[.items[] | select(.metadata.name == "default")][0] // {}
            | [condition("Available"), condition("Degraded"), condition("DNSReady"), condition("LoadBalancerReady")] | join(" ")')
        if [[ $state == "True False True True" ]]; then
            report PASS "Default ingress, its DNS record and load balancer are ready"
        else
            report FAIL "Default ingress is not ready (Available, Degraded, DNS, load balancer: $state)" "$ALL" \
                "After a restart, wait a few minutes and rerun. Otherwise inspect: oc -n openshift-ingress-operator get ingresscontroller default"
        fi
    fi
    if loaded routes "The console route" "Console and demo access"; then
        host=$(query routes '[.items[] | select(.metadata.name == "console") | .spec.host][0] // ""')
        if [[ -z $host ]]; then
            report PENDING "No console route to test from this workstation" "Console and demo access" "Test another published route."
        elif probe "https://$host/"; then
            report PASS "The web console answers this workstation over verified HTTPS ($trust)"
        else
            report WARN "Web console check failed from this workstation, $problem" "Console and demo access" \
                "Check local DNS, network and certificate trust."
        fi
    fi
    if loaded catalogpods "Catalog pods" "$ALL"; then
        index=$(query catalogpods '[.items[] | select(.metadata.labels["olm.catalogSource"] == "redhat-operators")
            | (.status.initContainerStatuses[]?, .status.containerStatuses[]?) | .imageID // "" | select(contains("registry.redhat.io/"))] | length')
        if ((index)); then
            report PASS "The cluster pulled its Red Hat catalog from registry.redhat.io"
        else
            report PENDING "No running catalog pod proves access to registry.redhat.io" "$ALL" \
                "Confirm image pulls when the first Operator installs."
        fi
    fi
    if loaded registry "The internal image registry" "Workbench and application image builds"; then
        state=$(query registry '"\(.spec.managementState // "unknown") \(condition("Available"))"')
        case "$state" in
            "Managed True") report PASS "The internal image registry is managed and available" ;;
            "Managed Unknown") report PENDING "The internal image registry does not report its availability" \
                "Workbench and application image builds" "Inspect: oc get clusteroperator image-registry" ;;
            "Managed "*) report WARN "The internal image registry is unavailable" "Workbench and application image builds" \
                "Inspect: oc get clusteroperator image-registry" ;;
            *) report WARN "The internal image registry is ${state% *}" "Workbench and application image builds" "Confirm whether selected components need it." ;;
        esac
    fi
}

# ---- Operators ----

package_for() {
    case "$1" in
        openshift-gitops) echo openshift-gitops-operator ;;
        openshift-ai) echo rhods-operator ;;
        connectivity-link) echo rhcl-operator ;;
        kueue) echo kueue-operator ;;
        cluster-observability) echo cluster-observability-operator ;;
        opentelemetry) echo opentelemetry-product ;;
        tempo) echo tempo-product ;;
        openshift-data-foundation) echo odf-operator ;;
        node-feature-discovery) echo nfd ;;
        nvidia-gpu-operator) echo gpu-operator-certified ;;
    esac
}

product_activity() {
    case "$1" in
        openshift-gitops) echo "$BOOT" ;;
        openshift-ai) echo platform-rhoai-operator ;;
        connectivity-link) echo platform-maas-operators ;;
        kueue) echo platform-kueue ;;
        cluster-observability | opentelemetry | tempo) echo platform-observability-operators ;;
        openshift-data-foundation) echo platform-object-storage ;;
        node-feature-discovery | nvidia-gpu-operator) echo "platform-$1" ;;
        *) echo "$1" ;;
    esac
}

# api_for <package>: a definition that shows this Operator was installed, where a leftover would mislead.
api_for() {
    case "$1" in
        openshift-gitops-operator) echo '[a-z]+\.argoproj\.io' ;;
        gpu-operator-certified) echo '(clusterpolicies|nvidiadrivers)\.nvidia\.com' ;;
        lightspeed-operator) echo '(olsconfigs\.ols|agenticolsconfigs\.agentic)\.openshift\.io' ;;
    esac
}

# operator_state <package>: channel, CSV phase and Argo CD tracking of one installation, or a single word.
#   absent     no subscription, installed version or API
#   unknown    apparently absent, but the APIs could not be read
#   leftover   only APIs remain
#   orphaned   installed without a subscription
#   conflicting  no subscription, but a CSV named like a build of this package identifies another one
#   ambiguous  several subscriptions, or an installed version outside the subscription's namespace
#   mismatched the subscription references a CSV whose package metadata names another Operator
#   unproven   the subscription references a CSV whose package cannot be established
# Copied CSVs never count, so a subscription that references only a copy is NotInstalled.
# OLM labels each installed CSV with its package and namespace, cut to the 63 characters that a label allows. Without that evidence, the name of the build counts.
operator_state() {
    local state api
    state=$(jq -rn --arg package "$1" --argjson builds "$builds" --slurpfile subs "$work/subscriptions.json" --slurpfile csvs "$work/csvs.json" "$JQ_DEFS"'
        [$subs[0].items[] | select(.spec.name == $package)] as $found
        | [$csvs[0].items[] | installs($package)] as $installed
        | if $found == [] then (if $installed != [] then "orphaned" elif any($csvs[0].items[]; (copied | not) and build($package)) then "conflicting" else "absent" end)
          else $found[0] as $s
          | if ($found | length) > 1 or any($installed[]; .metadata.namespace != $s.metadata.namespace) then "ambiguous"
            else [$csvs[0].items[] | select(.metadata.name == $s.status.installedCSV and .metadata.namespace == $s.metadata.namespace and (copied | not))][0] as $csv
            | if $csv != null and any($csv | packages[]; names($package; $s.metadata.namespace) | not) then "mismatched"
              elif $csv != null and all($installed[]; .metadata.name != $csv.metadata.name) then "unproven"
              else "\($s.spec.channel // "default") \($csv.status.phase // "NotInstalled") \($s | tracked)" end
            end
          end')
    api=$(api_for "$1")
    if [[ $state == absent && -n $api ]]; then
        if [[ ! -s "$work/crds" ]]; then
            state=unknown
        elif has_crd "$api"; then
            state=leftover
        fi
    fi
    echo "$state"
}

# unresolved <package> <state> <affected activity>: report evidence that cannot be judged as one installation.
unresolved() {
    local found
    case "$2" in
        ambiguous)
            found=$(query subscriptions '[.items[] | select(.spec.name == $package) | .spec.channel // "default"]
                | if length > 1 then "\(length) subscriptions request \($package), on: \(unique | join(", "))"
                  else "\($package) is also installed outside its subscription’s namespace" end' --arg package "$1")
            report WARN "$found" "$3" "Identify the intended subscription and its owner. Preflight changes neither." ;;
        orphaned)
            found=$(query csvs '[.items[] | installs($package) | .status.phase // "unknown"] | unique | join(", ")' --arg package "$1")
            report WARN "$1 is installed ($found) without a subscription" "$3" "Identify what installed it and who owns it. Preflight removes nothing." ;;
        conflicting) report WARN "A CSV named like a build of $1 identifies another package" "$3" "Identify that Operator and its owner. Both can define the same APIs." ;;
        mismatched) report WARN "The $1 subscription references a CSV that identifies another package" "$3" "Inspect the subscription and its installed CSV. Preflight changes neither." ;;
        unproven) report PENDING "The package of the CSV that the $1 subscription references is not established" "$3" "Inspect the CSV’s package label and properties." ;;
        leftover) report WARN "APIs of $1 remain without an installed version" "$3" "Identify the earlier installation and its remaining resources." ;;
        unknown) report PENDING "The absence of $1 could not be confirmed" "$3" "Resolve access to the cluster’s API definitions, then rerun." ;;
        *) return 1 ;;
    esac
}

check_catalog() {
    local source state affects product version channel package offered
    section "Supplied by RHDP · Operator catalog"
    if loaded catalogs "Catalog sources" "$ALL"; then
        for source in redhat-operators certified-operators; do
            affects="$ALL"
            [[ $source == redhat-operators ]] || affects=platform-nvidia-gpu-operator
            state=$(query catalogs '[.items[] | select(.metadata.name == $source) | .status.connectionState.lastObservedState][0] // "missing"' --arg source "$source")
            if [[ $state == READY ]]; then
                report PASS "Catalog $source is ready"
            else
                report FAIL "Catalog $source is $state" "$affects" "Inspect: oc -n openshift-marketplace get catalogsources,pods"
            fi
        done
    fi
    while IFS=$'\t' read -r product version channel; do
        affects=$(product_activity "$product")
        package=$(package_for "$product")
        if [[ -z $package ]]; then
            report PENDING "No Operator package is known for $product" "$affects" "Add its package name to deployment/commands/preflight.sh."
        elif [[ $version == null || $channel == null ]]; then
            report PENDING "No approved release or channel for $product" "$affects" "Ask the project owner to select a target."
        elif grep -qi notfound "$work/package-$product.err" 2>/dev/null && [[ ! -s "$work/package-$product.json" ]]; then
            report FAIL "The catalog does not offer $package" "$affects" "Check catalog health and the approved release."
        elif loaded "package-$product" "Catalog entry for $package" "$affects"; then
            offered=$(query "package-$product" '[.status.channels[] | select(.name == $channel) | .currentCSVDesc.version][0] // ""' --arg channel "$channel")
            if [[ $offered == "$version".* ]]; then
                report PASS "$product $version is available on $channel (current build $offered)"
            else
                report FAIL "$product $version is not on $channel (offers ${offered:-nothing})" "$affects" \
                    "Review the target with the project owner under ADR 0015."
            fi
        fi
    done < <(jq -r '.products | to_entries[] | select(.value | has("channel")) | [.key, .value.version // "null", .value.channel // "null"] | @tsv' "$work/versions.json")
}

check_cert_manager() {
    local state channel phase ready issuers unready affects="platform-kueue and platform-rhoai-core"
    section "Supplied by RHDP · cert-manager"
    if loaded subscriptions "Operator subscriptions" "$affects" && loaded csvs "Installed Operators" "$affects" &&
        loaded certmanager "cert-manager workloads" "$affects"; then
        state=$(operator_state openshift-cert-manager-operator)
        ready=$(query certmanager '[.items[] | select(.metadata.name == "cert-manager" or .metadata.name == "cert-manager-webhook" or .metadata.name == "cert-manager-cainjector")
            | select((.status.availableReplicas // 0) >= 1)] | length')
        read -r channel phase _ <<<"$state"
        if [[ $state == absent && $(query certmanager '.items | length') == 0 ]]; then
            report FAIL "cert-manager is not installed" "$affects" "Agree its owner before Kueue. GitOps bootstrap does not need it."
            return
        elif [[ $state == absent ]]; then
            report WARN "cert-manager runs without the Red Hat Operator" "$affects" "Identify its owner and support status."
        elif unresolved openshift-cert-manager-operator "$state" "$affects"; then
            ((ready == 3)) || report FAIL "Only $ready of 3 cert-manager workloads are available" "$affects" "Inspect: oc -n cert-manager get pods"
        elif [[ $phase == Succeeded && $ready == 3 ]]; then
            report PASS "cert-manager Operator on $channel, controller, webhook and CA injector are ready"
        else
            report FAIL "cert-manager is not ready (Operator $phase, $ready of 3 workloads available)" "$affects" \
                "Inspect: oc -n cert-manager get pods"
        fi
    else
        return 0
    fi
    if [[ ! -s "$work/crds" ]] || ! has_crd 'clusterissuers\.cert-manager\.io'; then
        report PENDING "Certificate issuers could not be checked" "$affects" "Confirm that the cert-manager APIs are served."
    elif loaded issuers "Certificate issuers" "$affects"; then
        issuers=$(query issuers '.items | length')
        unready=$(query issuers '[.items[] | select(condition("Ready") != "True")] | length')
        if ((issuers == 0)); then
            report PENDING "No cluster issuer exists, so certificate issuance is unproven" "Components that request certificates" \
                "Confirm which issuer they use."
        elif ((unready)); then
            report WARN "$unready of $issuers cluster issuers are not ready" "Certificate renewal" "Inspect: oc get clusterissuers"
        else
            report PASS "$issuers cluster issuer(s) ready"
        fi
    fi
}

# ---- Provisioned later by this project ----

# responsible_controller: the namespace of the only Argo CD instance, if it is available. Otherwise nothing.
responsible_controller() {
    [[ -s "$work/argocds.json" ]] || return 0
    query argocds 'if (.items | length) == 1 and .items[0].status.phase == "Available" then .items[0].metadata.namespace else "" end'
}

project_repo() { git -C "$root" remote get-url origin 2>/dev/null || true; }

check_gitops() {
    local state channel phase approved count=0 namespaces unavailable controller total=0 ours=0 outside=0 own="" affects=$BOOT
    section "Provisioned by this project · GitOps"
    loaded subscriptions "Operator subscriptions" "$BOOT" && loaded csvs "Installed Operators" "$BOOT" || return 0
    if [[ ! -s "$work/crds" ]]; then
        report PENDING "Existing Argo CD APIs could not be checked" "$BOOT" "Resolve access, then rerun."
        return
    fi
    state=$(operator_state openshift-gitops-operator)
    if [[ $(operator_state argocd-operator) != absent ]]; then
        report WARN "The community Argo CD Operator is installed" "$BOOT" "Identify its owner before adding OpenShift GitOps."
    fi
    if [[ $state == absent ]]; then
        report EXPECTED "OpenShift GitOps is not installed. Bootstrap installs it with no existing owner to reconcile."
        return
    fi
    # The bootstrap labels its Subscription. It finishes, repairs or upgrades its own installation, so these findings must not block it.
    if [[ $(query subscriptions '[.items[] | select(.spec.name == "openshift-gitops-operator")] | length == 1 and .[0].metadata.namespace == "openshift-gitops-operator"
        and .[0].metadata.labels["app.kubernetes.io/managed-by"] == "rhai-demo-bootstrap"') == true ]]; then
        own=true affects="Argo CD Applications and all Platform components"
    fi
    if [[ $state == leftover ]]; then
        report WARN "Argo CD APIs exist without the OpenShift GitOps Operator" "$BOOT" "Identify the existing installation and its owner."
    elif ! unresolved openshift-gitops-operator "$state" "$BOOT"; then
        read -r channel phase _ <<<"$state"
        approved=$(jq -r '.products["openshift-gitops"].channel // ""' "$work/versions.json")
        if [[ -n $own && $phase != Succeeded && $phase != Failed ]]; then
            report PENDING "This project’s OpenShift GitOps installation is unfinished ($phase)" "$affects" "Rerun: ./deployment/deploy.sh bootstrap"
        elif [[ $phase != Succeeded ]]; then
            report FAIL "OpenShift GitOps on $channel is $phase" "$BOOT" "Repair the existing installation first."
        elif [[ $channel != "$approved" ]]; then
            report WARN "OpenShift GitOps follows $channel instead of $approved" "$affects" "Review the difference with the project owner."
        else
            report PASS "The OpenShift GitOps Operator is installed on the approved channel $channel"
        fi
    fi

    # Only a single available instance can be named as the responsible controller.
    if ! has_crd 'argocds\.argoproj\.io'; then
        report WARN "The Argo CD instance API is missing, so the installation is incomplete" "$affects" \
            "Repair or identify the existing installation first."
    elif loaded argocds "Argo CD instances" "$BOOT"; then
        count=$(query argocds '.items | length')
        namespaces=$(query argocds '[.items[].metadata.namespace] | unique | join(", ")')
        unavailable=$(query argocds '[.items[] | select(.status.phase != "Available")] | length')
        if ((count == 0)); then
            report WARN "No Argo CD instance exists, so nothing reconciles Applications" "$affects" \
                "Check whether the default instance was disabled or removed, and who decided that."
        elif ((unavailable)); then
            report FAIL "$unavailable of $count Argo CD instance(s) are not available" "$affects" "Inspect: oc get argocds -A"
        else
            report PASS "Argo CD instances available: $count, in $namespaces"
        fi
        if ((count > 1)); then
            report WARN "$count Argo CD instances exist, so the responsible controller is ambiguous" "$BOOT" \
                "Agree which instance owns the platform before bootstrap changes any of them."
        fi
    fi

    # A repository URL alone never proves ownership. The responsible instance must also be known.
    controller=$(responsible_controller)
    if has_crd 'applications\.argoproj\.io'; then
        loaded applications "Argo CD Applications" "$BOOT" || return 0
        read -r total ours outside < <(query applications '
            [.items[] | {namespace: .metadata.namespace, repos: repos}]
            | "\(length) \(map(select((.repos | length) > 0 and all(.repos[]; . == ($origin | repo)))) | length) \(map(select(.namespace != $controller)) | length)"' \
            --arg origin "$(project_repo)" --arg controller "$controller")
    fi
    if ((total == 0)); then
        if [[ -n $own && $count == 1 ]]; then
            if [[ $(query argocds '.items[0] | "\(.metadata.namespace) \(.spec.installationID // "")"') == "openshift-gitops rhai-demo" ]]; then
                report PASS "This project’s bootstrap owns the Argo CD instance. No Applications exist yet"
            else
                report PENDING "This project’s bootstrap has not configured the Argo CD instance yet" "$affects" "Rerun: ./deployment/deploy.sh bootstrap"
            fi
            return 0
        fi
        ((count == 0)) || report PENDING "No Application shows who owns this Argo CD" "$BOOT" "Confirm the existing owner before bootstrap changes it."
        return 0
    fi
    if ((total != ours)); then
        report WARN "$((total - ours)) of $total Applications use another repository" "$BOOT" "Agree ownership before bootstrap changes this Argo CD."
    fi
    if [[ -z $controller ]]; then
        report WARN "$total Application(s) exist, but their responsible Argo CD instance is not identified" "$BOOT" \
            "Identify the responsible controller. Matching repository URLs do not prove it."
    elif ((outside)); then
        report WARN "$outside of $total Applications are outside $controller, so their controller is unclear" "$BOOT" \
            "Check which instance reconciles them."
    elif ((total == ours)); then
        report PASS "All $total Applications use this project’s repository and the only instance, in $controller"
    fi
}

# Judge capacity from the nodes and ClusterPolicy. Unresolved Operator evidence is a separate finding and never hides a failure.
check_gpu_capacity() {
    local nodes=$1 ready=$2 operator=unreadable policy=unreadable serving capacity affects="platform-nvidia-gpu-operator and GPU workloads"
    capacity=$(query nodes '[.items[] | select(gpunode) | .status.allocatable["nvidia.com/gpu"] // "0" | tonumber] | add // 0')
    serving=$(query nodes '[.items[] | select(gpunode and condition("Ready") == "True" and ((.status.allocatable["nvidia.com/gpu"] // "0") | tonumber > 0))] | length')
    if loaded subscriptions "Operator subscriptions" "$affects" && loaded csvs "Installed Operators" "$affects"; then
        operator=$(operator_state gpu-operator-certified)
        case "$operator" in
            absent | leftover) ;;
            unknown) operator=unreadable ;;
            orphaned | conflicting | ambiguous | mismatched | unproven) operator=unresolved ;;
            *) read -r _ operator _ <<<"$operator" ;;
        esac
    fi
    if [[ ! -s "$work/crds" ]]; then
        report PENDING "The NVIDIA ClusterPolicy API could not be checked" "$affects" "Resolve access, then rerun."
    elif ! has_crd 'clusterpolicies\.nvidia\.com'; then
        policy=missing
    elif loaded clusterpolicies "The NVIDIA ClusterPolicy" "$affects"; then
        policy=$(query clusterpolicies '.items | map(.status.state // "unknown") | unique | if . == [] then "missing" else join(", ") end')
    fi

    if ((serving < ready)) && [[ $policy == ready ]]; then
        report FAIL "Only $serving of $ready Ready GPU worker(s) offer allocatable GPUs although the ClusterPolicy is ready" "$affects" \
            "Inspect the driver and device plugin pods: oc -n nvidia-gpu-operator get pods"
    elif [[ $operator == absent && $policy == missing && $capacity == 0 ]]; then
        report EXPECTED "GPU workers await the NVIDIA GPU Operator. platform-nvidia-gpu-operator installs it."
    elif [[ $operator == absent || $operator == leftover ]]; then
        report WARN "GPU software exists without an NVIDIA GPU Operator subscription ($capacity GPU(s) allocatable)" "$affects" \
            "Identify how it was installed before adding the Operator."
    elif ((ready == 0)); then
        report PENDING "GPU capacity cannot be judged until a GPU worker is Ready" "$affects" "Restore the workers, then rerun."
    elif ((serving == nodes)) && [[ $policy == ready && $operator =~ ^(Succeeded|unresolved|unreadable)$ ]]; then
        report PASS "$capacity GPU(s) allocatable across all $nodes GPU worker(s), and the ClusterPolicy is ready"
    elif [[ $policy != unreadable && $operator != unreadable ]]; then
        report WARN "GPU installation is incomplete: Operator $operator, ClusterPolicy $policy, GPUs on $serving of $nodes worker(s)" "$affects" \
            "Allow a few minutes after an installation or restart, then inspect: oc get clusterpolicies"
    fi
}

# MachineSets and nodes are separate evidence, so an unreadable one never hides findings from the other.
check_gpu_workers() {
    local sets="" nodes ready untracked cordoned
    section "Provisioned by this project · GPU capacity"
    if loaded machinesets "GPU MachineSets" "platform-gpu-workers"; then
        sets=$(query machinesets '[.items[] | select(gpuset)] | length')
        untracked=$(query machinesets '[.items[] | select(gpuset and (tracked | not))] | length')
        if ((untracked)); then
            report WARN "$untracked GPU MachineSet(s) have no Argo CD owner" "platform-gpu-workers" "Identify the owner before adopting them."
        fi
    fi
    loaded nodes "GPU nodes and their capacity" "platform-gpu-workers and GPU workloads" || return 0
    nodes=$(query nodes '[.items[] | select(gpunode)] | length')
    ready=$(query nodes '[.items[] | select(gpunode and condition("Ready") == "True")] | length')
    if ((nodes == 0)) && [[ -z $sets ]]; then
        return 0
    elif ((nodes + sets == 0)); then
        report EXPECTED "No GPU workers or MachineSets. platform-gpu-workers provisions them."
        report PENDING "Regional AWS GPU quota and capacity are unverified. Cluster state cannot show them" "platform-gpu-workers" \
            "Check the vCPU quota for the chosen instance family in the cluster’s region with AWS or RHDP."
        return
    elif ((nodes == 0 || ready < nodes)); then
        report WARN "$ready of $nodes GPU workers are Ready, from ${sets:-an unknown number of} GPU MachineSet(s)" "platform-gpu-workers" \
            "Check machine status, AWS quota and capacity."
    else
        report PASS "$ready GPU worker(s) Ready ($(query nodes '[.items[] | select(gpunode) | instance] | counted')). Quota for more was not checked"
    fi
    cordoned=$(query nodes '[.items[] | select(gpunode and .spec.unschedulable == true)] | length')
    if ((cordoned)); then
        report WARN "$cordoned GPU worker(s) are cordoned" "GPU workloads" "Find out why before restoring scheduling."
    fi
    if ((nodes)); then check_gpu_capacity "$nodes" "$ready"; fi
}

check_platform_components() {
    local package component approved state channel phase owned absent="" missing="" found=" "
    section "Provisioned by this project · Operators and services"
    if loaded subscriptions "Operator subscriptions" "Platform" && loaded csvs "Installed Operators" "Platform"; then
        while read -r package component approved; do
            state=$(operator_state "$package")
            if [[ $state == absent ]]; then
                missing="$missing$component $package"$'\n'
                continue
            fi
            found="$found$component "
            if unresolved "$package" "$state" "$component"; then continue; fi
            read -r channel phase owned <<<"$state"
            if [[ $phase != Succeeded ]]; then
                report FAIL "$package on $channel is $phase" "$component" "Inspect its Subscription and InstallPlan."
            elif [[ $approved != - && $channel != "$approved" ]]; then
                report WARN "$package follows $channel instead of $approved" "$component" "Review the difference with the project owner."
            elif [[ $owned != true ]]; then
                report WARN "$package already runs on $channel without an Argo CD owner" "$component" "Identify the owner and plan a handoff."
            else
                report PASS "$package runs on $channel, tracked by Argo CD. Its Application was not verified"
            fi
        done < <(jq -r '.products as $p | def channel($k): $p[$k].channel // "-";
            "rhods-operator platform-rhoai-operator \(channel("openshift-ai"))",
            "rhcl-operator platform-maas-operators \(channel("connectivity-link"))",
            "kueue-operator platform-kueue \(channel("kueue"))",
            "odf-operator platform-object-storage \(channel("openshift-data-foundation"))",
            "nfd platform-node-feature-discovery \(channel("node-feature-discovery"))",
            "gpu-operator-certified platform-nvidia-gpu-operator \(channel("nvidia-gpu-operator"))",
            "cluster-observability-operator platform-observability-operators \(channel("cluster-observability"))",
            "opentelemetry-product platform-observability-operators \(channel("opentelemetry"))",
            "tempo-product platform-observability-operators \(channel("tempo"))"' "$work/versions.json")
        # A component without any of its Operators awaits its deployment. One with only some of them is incomplete.
        while read -r state component package; do
            if [[ $state == partly ]]; then
                report WARN "$component is partly installed. Missing: $package" "$component" "Rerun its deployment if it was interrupted. Otherwise find out what removed the Operator."
            else
                absent="$absent, $component"
            fi
        done < <(jq -rn --arg missing "$missing" --arg found "$found" '[$missing | split("\n")[] | select(. != "") | split(" ")] as $all
            | reduce $all[][0] as $c ([]; if index($c) then . else . + [$c] end) | .[] as $c
            | "\(if $found | contains(" \($c) ") then "partly" else "absent" end) \($c) \([$all[] | select(.[0] == $c) | .[1]] | join(", "))"')
        [[ -z $absent ]] || report EXPECTED "Operators not installed yet: ${absent#, }."
    fi
    if [[ ! -s "$work/crds" ]]; then
        report PENDING "Object storage and MLflow APIs could not be checked" "platform-object-storage and platform-mlflow" "Resolve access, then rerun."
        return
    fi
    if [[ $found == *" platform-object-storage "* ]]; then
        : # Reported above with its Operator.
    elif has_crd '[a-z.]*(objectbucket|noobaa)\.io'; then
        report WARN "Object storage APIs already exist" "platform-object-storage" "Identify the provider and owner before adding another."
    else
        report EXPECTED "No object storage service. platform-object-storage provisions it."
    fi
    if grep -qi mlflow "$work/crds"; then
        report PASS "MLflow APIs are served. Service readiness was not tested"
    else
        report EXPECTED "No MLflow service. platform-mlflow provisions it after Core."
    fi
}

# ---- Optional solution: AI Ops ----

# ownership <label> <response key> <group/Kind> <filter for the resource>
# A tracking annotation can be copied or name any Application. AI Ops owns a resource only when the annotation identifies it,
# the only Argo CD instance runs the named Application, that Application uses this repository inside gitops/solutions/ai-ops/ (ADR 0020),
# targets this cluster and lists the exact resource, and no other Application claims it (ADR 0012).
# Component IDs are not defined yet, so none is assumed.
ownership() {
    local label=$1 key=$2 kind=$3 resource=$4 app writers controller identity own="[]" verdict claims="" affects="AI Ops only"
    app=$(query "$key" "$resource"' | . as $r | .metadata.annotations["argocd.argoproj.io/tracking-id"] // "" | if . == "" then "untracked:" else
        ([capture("^(?<app>[a-z0-9._-]+):(?<kind>[^:]+):(?<ns>[^/:]*)/(?<name>[^/:]+)$")
            | select(.kind == $kind and .name == $r.metadata.name and ($r.metadata.namespace == null or .ns == $r.metadata.namespace)) | .app][0] // "invalid:") end' --arg kind "$kind")
    if [[ $app == untracked: ]]; then
        writers=$(query "$key" "$resource"' | [.metadata.managedFields[]? | select(.subresource != "status") | .manager] | unique | join(", ")')
        report WARN "$label has no Argo CD owner${writers:+. Recorded writers: $writers}" "$affects" "Identify what installed it. Agree a handoff to AI Ops and its rollback first."
        return
    elif ! has_crd 'applications\.argoproj\.io'; then
        verdict=missing
        [[ $app != invalid: ]] || verdict=invalid
    elif ! loaded applications "$label ownership evidence" "$affects"; then
        return 0
    else
        identity=$(query "$key" "$resource"' | .metadata | {name, namespace}')
        # An installation ID distinguishes instances that use the same Application names.
        controller=$(responsible_controller)
        if [[ -n $controller && $(query argocds '.items[0].spec.installationID // ""') != \
            $(query "$key" "$resource"' | .metadata.annotations["argocd.argoproj.io/installation-id"] // ""') ]]; then
            controller=""
        fi
        # The cluster reports its own API URLs. A destination name other than in-cluster needs a cluster Secret, which preflight never reads.
        [[ ! -s "$work/infrastructure.json" ]] ||
            own=$(query infrastructure '[.status.apiServerURL, .status.apiServerInternalURI | strings | select(. != "")] | tojson')
        # Argo CD writes <namespace>_<name> for an Application outside its own namespace.
        read -r verdict claims < <(query applications '
            def paths: [.spec.source.path?, .spec.sources[]?.path?] | map(strings);
            def url: ascii_downcase | sub("/+$"; "") | sub(":443$"; "");
            def target: (.spec.destination.server // "") as $server | (.spec.destination.name // "") as $name
                | if ($server == "") == ($name == "") then "unclear"
                  elif $name != "" then (if $name == "in-cluster" then "local" else "unclear" end)
                  elif ($server | url) == "https://kubernetes.default.svc" or any($own[]; url == ($server | url)) then "local"
                  elif $own == [] then "unclear" else "remote" end;
            def lists: any(.status.resources[]?; "\(.group)/\(.kind)" == $kind and .name == $resource.name
                and ($resource.namespace == null or .namespace == $resource.namespace));
            def id: "\(.metadata.namespace)/\(.metadata.name)";
            ($app | split("_")) as $id | (if ($id | length) == 2 then $id[0] else $controller end) as $ns | ($origin | repo) as $ours
            | [.items[] | select(.metadata.name == $id[-1] and ($ns == "" or .metadata.namespace == $ns))] as $found | $found[0] as $a
            | ($found | map(id)) as $tracker | [.items[] | select(lists)] as $listing
            | [$listing[] | select(target == "local") | id] as $claims
            | if ($claims | length) > 1 or ($app != "invalid:" and $claims - $tracker != []) then
                "conflict \($claims + (if $app == "invalid:" then [] elif $found == [] then [$id[-1]] else $tracker end) | unique | join(", "))"
              elif $app == "invalid:" then "invalid"
              elif $found == [] then "missing"
              elif all($found[]; target == "remote") then "remote"
              elif $ours != "" and all($found[]; any(repos[]; . != $ours)) then "foreign"
              elif $controller == "" or $ns != $controller then "controller"
              elif $ours == "" or ($a | repos) == [] or ($a | paths) == [] then "source"
              elif any($a | paths[]; startswith("gitops/solutions/ai-ops/") | not) then "module"
              elif ($a | target) != "local" then "destination"
              elif any($listing[]; target == "unclear") then "overlap"
              elif $claims == $tracker then "project"
              else "unlisted" end' --arg app "$app" --arg controller "$controller" --arg origin "$(project_repo)" --argjson own "$own" \
            --arg kind "$kind" --argjson resource "$identity")
        app=${app#*_}
    fi
    case "$verdict" in
        project) report PASS "$label belongs to AI Ops through Application $app" ;;
        conflict) report WARN "$label is claimed by several Applications: $claims" "$affects" "Agree on one Application for this resource. Preflight changes neither." ;;
        remote) report WARN "$label is tracked by Application $app, which targets another cluster" "$affects" "Check the Application’s destination and what manages the resource here." ;;
        foreign) report WARN "$label is managed by Application $app from another repository" "$affects" "Agree a handoff to AI Ops and its rollback before AI Ops writes anything." ;;
        module) report WARN "$label is managed by Application $app outside gitops/solutions/ai-ops/" "$affects" "AI Ops owns the complete Lightspeed lifecycle. Resolve the second owner." ;;
        invalid) report PENDING "$label carries tracking that does not identify it" "$affects" "Find out whether the annotation was copied from another resource." ;;
        destination) report PENDING "The destination cluster of Application $app, which tracks $label, is not established" "$affects" "Check the Application’s destination in Argo CD." ;;
        overlap) report PENDING "Another Application also lists $label, but its destination cluster is not established" "$affects" "Check that Application’s destination in Argo CD." ;;
        missing) report PENDING "$label names an Application that was not found" "$affects" "Identify the Argo CD instance or cluster that manages it." ;;
        controller) report PENDING "$label is tracked by Application $app, but its responsible Argo CD instance is not identified" "$affects" "Identify the responsible instance first." ;;
        source) report PENDING "The source of Application $app, which tracks $label, could not be compared" "$affects" "Check the Application source and this checkout’s origin." ;;
        *) report PENDING "Application $app does not list $label among its resources" "$affects" "Wait for the Application to reconcile, then rerun." ;;
    esac
}

check_lightspeed() {
    local state channel phase count status affects="AI Ops only"
    section "Provisioned by this project · AI Ops"
    if [[ $(jq '.options.enableOpenShiftLightspeed' "$work/environment.json") == true ]]; then
        report WARN "The environment definition requests Lightspeed from the provider" "$affects" \
            "Set enableOpenShiftLightspeed to false. AI Ops owns the installation."
    fi
    loaded subscriptions "Operator subscriptions" "$affects" && loaded csvs "Installed Operators" "$affects" || return 0
    if [[ ! -s "$work/crds" ]]; then
        report PENDING "The Lightspeed API could not be checked" "$affects" "Resolve access, then rerun."
        return
    fi
    state=$(operator_state lightspeed-operator)
    if [[ $state == absent ]]; then
        report EXPECTED "Lightspeed is not installed. AI Ops provisions it after a model is approved."
        return
    fi
    if [[ $state == leftover ]]; then
        report WARN "The Lightspeed API exists without its Operator subscription" "$affects" "Identify what installed it before AI Ops writes anything."
    elif ! unresolved lightspeed-operator "$state" "$affects"; then
        read -r channel phase _ <<<"$state"
        if [[ $phase != Succeeded ]]; then
            report WARN "Lightspeed Operator on $channel is $phase" "$affects" "Inspect its Subscription and InstallPlan."
        else
            report PASS "Lightspeed Operator runs on $channel"
        fi
        ownership "Lightspeed Operator" subscriptions operators.coreos.com/Subscription '.items[] | select(.spec.name == "lightspeed-operator")'
    fi
    if ! has_crd 'olsconfigs\.ols\.openshift\.io'; then
        report PENDING "The OLSConfig API is not served yet" "$affects" "Wait for the Operator, then rerun."
        return
    fi
    loaded olsconfigs "Lightspeed configuration" "$affects" || return 0
    count=$(query olsconfigs '.items | length')
    if ((count == 0)); then
        report PENDING "Lightspeed has no OLSConfig" "$affects" "Configure it only after an approved model is published through MaaS."
        return
    fi
    if ((count > 1)); then
        report WARN "$count OLSConfig resources exist, so neither readiness nor ownership can be judged" "$affects" "Lightspeed uses one, named cluster. Identify who added the others."
        return
    fi
    status=$(query olsconfigs '.items[0].status.overallStatus // "unknown"')
    if [[ $status == Ready ]]; then
        report PASS "OLSConfig is Ready with provider type: $(query olsconfigs '[.items[0].spec.llm.providers[]?.type] | counted'). Its MaaS route was not tested"
    else
        report WARN "OLSConfig status is $status" "$affects" "Inspect: oc get olsconfig cluster"
    fi
    ownership "OLSConfig" olsconfigs ols.openshift.io/OLSConfig '.items[0]'
}

# ---- Main ----

environment=
while (($#)); do
    case "$1" in
        --environment)
            environment=${2:-}
            shift $(($# > 1 ? 2 : 1))
            ;;
        --for-bootstrap) for_bootstrap=true; shift ;;
        -h | --help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done
if [[ ! $environment =~ ^[a-z0-9]+(-[a-z0-9]+)*$ || ! -f "$root/deployment/environments/$environment/environment.yaml" ]]; then
    echo "Unknown environment." >&2
    usage >&2
    exit 1
fi
environment_file="$root/deployment/environments/$environment/environment.yaml"
work=$(mktemp -d "${TMPDIR:-/tmp}/rhai-preflight.XXXXXX")
trap cleanup EXIT
trap 'exit 1' INT TERM

echo "Environment preflight · $environment · read-only"
check_local
collect
check_cluster
check_infrastructure
check_identity
check_storage_and_network
check_catalog
check_cert_manager
check_gitops
check_gpu_workers
check_platform_components
check_lightspeed

# A login change during the run would mix evidence from two targets.
final_tls=$(api_tls_mode) && [[ $final_tls == "$api_tls" ]] ||
    stop "API certificate verification changed or became unreadable during the run" "Check the login and rerun."
check_oc_logged_in 2>/dev/null || stop "The login changed or expired during the run" "Log in to the intended cluster, then rerun."
finish
