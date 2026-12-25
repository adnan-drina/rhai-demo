#!/usr/bin/env bash
# Offline tests of deployment/deploy.sh preflight. Uses synthetic data, fake oc and curl clients and disposable directories.
# Usage: bash .agents/tools/check-harness.sh --targeted preflight [<scenario name prefix>...]
# Side effects: temporary files only, removed on exit. Never contacts a cluster. Exit codes: 0 passed, 1 failed.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." >/dev/null && pwd -P)
only=$*
tmp=$(mktemp -d "${TMPDIR:-/tmp}/rhai-preflight-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# ---- Clients. The tests see only these commands, so the real oc is unreachable. ----

mkdir -p "$tmp/bin"
for tool in bash basename cat dirname grep jq mkdir mktemp mv tr; do
    ln -s "$(type -P "$tool")" "$tmp/bin/$tool"
done
# Isolate helper caches (e.g. macOS xcrun_db) from the preflight cleanup check.
for tool in git rm ruby; do
    options=""
    [[ $tool != ruby ]] || options=--disable-gems
    printf '#!/bin/bash\nTMPDIR="$FIXTURE" PATH=%q exec %q %s "$@"\n' "$PATH" "$(type -P "$tool")" "$options" >"$tmp/bin/$tool"
done
git init -q "$tmp/template"
git -C "$tmp/template" remote add origin https://git.demo.invalid/project.git
cat >"$tmp/bin/oc" <<'OC'
#!/bin/bash
# Read-only fake. Any other verb fails and is recorded.
case "${1:-}" in --request-timeout=*) shift ;; esac
echo "$*" >>"$FIXTURE/calls"
state() { jq -r "$@" "$FIXTURE/state.json"; }
case "$*" in
    "config view --minify -o json")
        if [[ $(state '.laterTLS != null') == true && $(grep -c '^config view' "$FIXTURE/calls") -gt 1 ]]; then
            state '{clusters: [{cluster: {server, "insecure-skip-tls-verify": .laterTLS}}]}'
            exit
        fi
        state '. as $s | {clusters: [{cluster: ({server: $s.server} +
            (if $s.insecure == null then {} else {"insecure-skip-tls-verify": $s.insecure} end))}]}' ;;
    "whoami --show-server") state .server ;;
    whoami) # The identity can change after the first check.
        if [[ $(grep -c '^whoami$' "$FIXTURE/calls") == 1 ]]; then state .user; else state '.laterUser // .user'; fi ;;
    "auth can-i * * --all-namespaces") state .admin ;;
    "version --client -o json") state '{releaseClientVersion: .client, clientVersion: {gitVersion: .clientBuild}}' ;;
    get\ *)
        resource=${2%%.*} name=${3:-}
        [[ $resource != packagemanifests ]] || resource="$resource/$name"
        response=missing
        [[ ! -f "$FIXTURE/api/${resource/\//-}" ]] || response=$(<"$FIXTURE/api/${resource/\//-}")
        case "$response" in
            missing) echo "Error from server (NotFound): not found at https://api.demo.invalid:6443" >&2; exit 1 ;;
            forbidden) echo "Error from server (Forbidden): denied at https://api.demo.invalid:6443" >&2; exit 1 ;;
            timeout) echo "Unable to connect to https://api.demo.invalid:6443: context deadline exceeded" >&2; exit 1 ;;
            "") ;;
            *) case "$resource" in
                secrets | customresourcedefinitions) printf '%s\n' $response ;;
                *) printf '%s\n' "$response" ;;
            esac ;;
        esac ;;
    *) echo "unexpected: $*" >>"$FIXTURE/violations"; exit 99 ;;
esac
OC
cat >"$tmp/bin/curl" <<'CURL'
#!/bin/bash
# Fake. Rejects unverified requests, then returns the configured result.
[[ $1 == -q ]] || echo "curl without -q" >>"$FIXTURE/violations"
for arg; do case "$arg" in -k | --insecure) echo "unverified curl" >>"$FIXTURE/violations" ;; esac; done
key=curl
case " $* " in *" --cacert "*) key=curlWithCA ;; esac
read -r code status < <(jq -r --arg k "$key" '.[$k]' "$FIXTURE/state.json")
printf '%s' "$code"
exit "$status"
CURL
for tool in "$tmp"/bin/*; do [[ -L $tool ]] || chmod +x "$tool"; done

# ---- Synthetic fresh cluster: base nodes and cert-manager only. ----

jq -n '
def ready($s): {conditions: [{type: "Ready", status: $s}]};
def node($name; $role; $type): {metadata: {name: $name, labels: {"node.kubernetes.io/instance-type": $type, ("node-role.kubernetes.io/" + $role): ""}}, spec: {}, status: ready("True")};
def package($channel; $version): {status: {channels: [{name: $channel, currentCSVDesc: {version: $version}}]}};
def workload: {metadata: {name: .}, status: {availableReplicas: 1}};
{insecure: false, server: "https://api.demo.invalid:6443", user: "demo-operator", admin: "yes", client: "9.1.2", curl: "200 0", curlWithCA: "200 0",
 api: {
  clusterversions: {spec: {channel: "stable-9.1"}, status: {desired: {version: "9.1.4"}, conditions: [{type: "Available", status: "True"}, {type: "Failing", status: "False"}, {type: "Progressing", status: "False"}]}},
  clusteroperators: {items: [{metadata: {name: "dns"}, status: {conditions: [{type: "Available", status: "True"}, {type: "Degraded", status: "False"}, {type: "Progressing", status: "False"}]}}]},
  infrastructures: {status: {apiServerURL: "https://api.demo.invalid:6443", apiServerInternalURI: "https://api-int.demo.invalid:6443", platformStatus: {type: "AWS", aws: {region: "test-region-1"}}}},
  nodes: {items: [(range(3) | node("control-\(.)"; "control-plane"; "m6a.4xlarge")), (range(4) | node("worker-\(.)"; "worker"; "m5a.4xlarge"))]},
  certificatesigningrequests: {items: []},
  machinesets: {items: [{metadata: {name: "base", annotations: {"machine.openshift.io/GPU": "0"}}, spec: {replicas: 4, template: {spec: {providerSpec: {value: {instanceType: "m5a.4xlarge"}}}}}, status: {readyReplicas: 4}}]},
  oauths: {spec: {identityProviders: [{type: "OpenID", openID: {issuer: "https://sso.demo.invalid/realm"}}]}},
  users: {items: [{metadata: {name: "demo-operator"}}]}, groups: {items: []}, secrets: [],
  storageclasses: {items: [{metadata: {name: "gp3-csi", annotations: {"storageclass.kubernetes.io/is-default-class": "true"}}, provisioner: "ebs.csi.aws.com"}]},
  persistentvolumes: {items: [{spec: {storageClassName: "gp3-csi"}, status: {phase: "Bound"}}]},
  ingresscontrollers: {items: [{metadata: {name: "default"}, status: {conditions: [{type: "Available", status: "True"}, {type: "Degraded", status: "False"}, {type: "DNSReady", status: "True"}, {type: "LoadBalancerReady", status: "True"}]}}]},
  routes: {items: [{metadata: {name: "console"}, spec: {host: "console.demo.invalid"}}]},
  configmaps: {data: {"ca-bundle.crt": "synthetic CA"}},
  configs: {spec: {managementState: "Managed"}, status: {conditions: [{type: "Available", status: "True"}]}},
  catalogsources: {items: ["redhat-operators", "certified-operators" | {metadata: {name: .}, status: {connectionState: {lastObservedState: "READY"}}}]},
  pods: {items: [{metadata: {labels: {"olm.catalogSource": "redhat-operators"}}, status: {initContainerStatuses: [{imageID: "registry.redhat.io/redhat/index@sha256:0"}]}}]},
  subscriptions: {items: [{metadata: {namespace: "cert-manager-operator"}, spec: {name: "openshift-cert-manager-operator", channel: "stable-v1"}, status: {installedCSV: "cert-manager.v1"}}]},
  clusterserviceversions: {items: [{metadata: {namespace: "cert-manager-operator", name: "cert-manager.v1", labels: {"operators.coreos.com/openshift-cert-manager-operator.cert-manager-operator": ""}}, status: {phase: "Succeeded"}}]},
  deployments: {items: ["cert-manager", "cert-manager-webhook", "cert-manager-cainjector" | workload]},
  clusterissuers: {items: [{status: ready("True")}]},
  customresourcedefinitions: ["customresourcedefinition.apiextensions.k8s.io/clusterissuers.cert-manager.io"],
  "packagemanifests/openshift-gitops-operator": package("gitops-7.7"; "7.7.1"),
  "packagemanifests/rhods-operator": package("stable-8.8"; "8.8.0")
 }}' >"$tmp/fresh.json"

# Reusable changes to the fresh cluster.
defs='
def tracking: {"argocd.argoproj.io/tracking-id": "app"};
def crd($name): .api.customresourcedefinitions += ["customresourcedefinition.apiextensions.k8s.io/" + $name];
def csv($package; $namespace): {metadata: {namespace: $namespace, name: $package, labels: {"operators.coreos.com/\($package).\($namespace)": ""}}, status: {phase: "Succeeded"}};
def install($package; $channel): .api.subscriptions.items += [{metadata: {namespace: $package, name: $package, annotations: tracking}, spec: {name: $package, channel: $channel}, status: {installedCSV: $package}}]
    | .api.clusterserviceversions.items += [csv($package; $package)];
# Uninstalling takes two steps. The first alone leaves a running Operator behind.
def unsubscribe($package): .api.subscriptions.items |= map(select(.spec.name != $package));
def uninstall($package): unsubscribe($package) | .api.clusterserviceversions.items |= map(select(.metadata.name != $package));
def residual($package): .api.clusterserviceversions.items += [csv($package; $package)];
def gitops($repo): install("openshift-gitops-operator"; "gitops-7.7") | crd("argocds.argoproj.io") | crd("applications.argoproj.io")
    | .api.argocds = {items: [{metadata: {namespace: "openshift-gitops"}, status: {phase: "Available"}}]}
    | .api.applications = {items: (if $repo == "" then [] else [{metadata: {namespace: "openshift-gitops"}, spec: {source: {repoURL: $repo}}}] end)};
# Argo CD records <Application>:<group>/<kind>:<namespace>/<name>. Application names here are synthetic.
def tracks($app; $resource): {"argocd.argoproj.io/tracking-id": "\($app):\($resource)"};
def operatorby($app): tracks($app; "operators.coreos.com/Subscription:lightspeed-operator/lightspeed-operator");
def configby($app): tracks($app; "ols.openshift.io/OLSConfig:openshift-lightspeed/cluster");
def lightspeed($operator; $config): install("lightspeed-operator"; "stable") | .api.subscriptions.items[-1].metadata.annotations = $operator | crd("olsconfigs.ols.openshift.io")
    | .api.olsconfigs = {items: [{metadata: {name: "cluster", annotations: $config, managedFields: [{manager: "rhdp-installer"}]}, spec: {llm: {providers: [{type: "openai", url: "https://llm.demo.invalid"}]}}, status: {overallStatus: "Ready"}}]};
# Each Application lists only the resources it is given.
def operator: {group: "operators.coreos.com", kind: "Subscription", namespace: "lightspeed-operator", name: "lightspeed-operator"};
def config: {group: "ols.openshift.io", kind: "OLSConfig", name: "cluster"};
def application($name; $repo; $path; $resources): .api.applications.items += [{metadata: {namespace: "openshift-gitops", name: $name},
    spec: {source: {repoURL: $repo, path: $path}, destination: {server: "https://kubernetes.default.svc"}}, status: {resources: $resources}}];
def gpuworker($annotations; $gpus): .api.nodes.items += [.api.nodes.items[-1] | .metadata.labels["node.kubernetes.io/instance-type"] = "g6.xlarge" | .status.allocatable = {"nvidia.com/gpu": $gpus}]
    | .api.machinesets.items += [{metadata: {annotations: ({"machine.openshift.io/GPU": "1"} + $annotations)}, spec: {replicas: 1}, status: {readyReplicas: 1}}];
def gpuoperator($policies): install("gpu-operator-certified"; "stable") | crd("clusterpolicies.nvidia.com") | .api.clusterpolicies = {items: ($policies | map({status: {state: .}}))};
def gpu($annotations): gpuworker($annotations; "1") | gpuoperator(["ready"]);
# A healthy cluster before bootstrap, so that only the change under test affects the result.
def settled: gpu(tracking);
# An installation by deployment/bootstrap/bootstrap.sh, before any Application.
def bootstrapped: gitops("") | (.api.subscriptions.items[] | select(.spec.name == "openshift-gitops-operator") | .metadata) |= (.labels = {"app.kubernetes.io/managed-by": "rhai-demo-bootstrap"} | .annotations = {})
    | .api.argocds.items[0].spec.installationID = "rhai-demo";
def ours: gitops("https://git.demo.invalid/project");
def project($name; $path; $resources): application($name; "https://git.demo.invalid/project.git"; $path; $resources);
def foreign($name; $resources): application($name; "https://git.other.invalid/else"; "gitops/solutions/ai-ops/copy/manifests"; $resources);
def lightspeedby($operator; $config): settled | ours | lightspeed(operatorby($operator); configby($config));
def aiops: lightspeedby("synthetic"; "synthetic") | project("synthetic"; "gitops/solutions/ai-ops/synthetic/manifests"; [operator, config]);
def destination($value): .api.applications.items[-1].spec.destination = $value;
def duplicate($package; $channel): .api.subscriptions.items += [.api.subscriptions.items[] | select(.spec.name == $package) | .metadata.namespace = "elsewhere" | .spec.channel = $channel];
def editcsv($package; change): .api.clusterserviceversions.items |= map(if .metadata.name == $package then change else . end);
# A CSV under another name, still referenced by its subscription.
def renamecsv($package; $name): editcsv($package; .metadata.name = $name) | (.api.subscriptions.items[] | select(.spec.name == $package) | .status.installedCSV) = $name;
def othercsv($package): editcsv($package; .metadata.labels = {"operators.coreos.com/unrelated.\($package)": ""});
def reversed: .api.subscriptions.items |= reverse;
def halfinstalled($package): .api.subscriptions.items += [{metadata: {namespace: "elsewhere", name: $package}, spec: {name: $package, channel: "beta"}, status: {}}];
def nogpus: .api.nodes.items[-1].status.allocatable = {};
def records($names): {items: ($names | map({metadata: {name: .}}))};
# The three observability Operators as OLM records them. Two name their builds differently from their package.
def named($package): {"cluster-observability-operator": "cluster-observability-operator.v1.5.8", "opentelemetry-product": "opentelemetry-operator.v0.158.0-1", "tempo-product": "tempo-operator.v0.22.0-7"}[$package];
def observe($package): install($package; "stable") | renamecsv($package; named($package));
def observability: settled | observe("cluster-observability-operator") | observe("opentelemetry-product") | observe("tempo-product");
def remove($package): unsubscribe($package) | .api.clusterserviceversions.items |= map(select(.metadata.name != named($package)));
# A CSV that outlived its Subscription and lost its package label.
def leftbehind($name): .api.clusterserviceversions.items += [{metadata: {namespace: "elsewhere", name: $name}, status: {phase: "Succeeded"}}];
def property($package): {"operatorframework.io/properties": ({properties: [{type: "olm.package", value: {packageName: $package}}]} | tojson)};
'

# ---- Runner ----

scenario_env=test-env lightspeed_requested=false

# setup <name> <jq change to the fresh cluster>
setup() {
    local dir="$tmp/$1" env_name=$scenario_env key value
    mkdir -p "$dir/api" "$dir/repo/deployment/lib" "$dir/repo/deployment/commands" "$dir/repo/deployment/environments/$env_name" "$dir/private"
    cp "$root/deployment/deploy.sh" "$dir/repo/deployment/"
    cp "$root"/deployment/lib/*.sh "$dir/repo/deployment/lib/"; cp "$root/deployment/commands/preflight.sh" "$dir/repo/deployment/commands/"
    jq "$defs $2" "$tmp/fresh.json" >"$dir/state.json"
    # One file per API response. Launching jq for every request would dominate the run time.
    while IFS=$'\t' read -r key value; do
        printf '%s\n' "$value" >"$dir/api/${key/\//-}"
    done < <(jq -r '.api | to_entries[] | select(.value != null)
        | "\(.key)\t\(.value | if type == "string" then . elif type == "array" and length > 0 then join(" ") elif . == [] then "" else tojson end)"' "$dir/state.json")
    : >"$dir/calls"
    printf 'OPENSHIFT_API_URL=https://api.demo.invalid:6443\nOPENSHIFT_ADMIN_USER=demo-operator\n' >"$dir/repo/.env"
    cat >"$dir/repo/versions.yaml" <<'YAML'
products:
  openshift: {version: "9.1"}
  openshift-gitops: {version: "7.7", channel: "gitops-7.7"}
  openshift-ai: {version: "8.8", channel: "stable-8.8"}
YAML
    cat >"$dir/repo/deployment/environments/$env_name/environment.yaml" <<YAML
name: $env_name
cloud: aws
cluster: {controlPlaneNodes: 3, baseWorkers: {count: 4, instanceType: m5a.4xlarge}}
options: {precreateUsers: false, enableOpenShiftLightspeed: $lightspeed_requested}
YAML
    cp -R "$tmp/template/.git" "$dir/repo/.git"
    # The pinned builds in Git tell how each package names its CSV.
    mkdir -p "$dir/repo/$observability"
    cp "$root/$observability/"*-subscription.yaml "$dir/repo/$observability/"
}
observability=gitops/platform/components/observability-operators/operator

run() {
    local dir="$tmp/$1" code=0
    # Start through Bash because macOS scans each newly copied executable, which slows the suite.
    env -i PATH="${TEST_PATH:-$tmp/bin}" HOME="$dir" TMPDIR="$dir/private" FIXTURE="$dir" \
        bash "$dir/repo/deployment/deploy.sh" preflight "${@:2}" >"$dir/out" 2>&1 || code=$?
    echo "$code" >"$dir/code"
}

# verify <name> <exit code> <expected text>... A leading ! means the text must be absent.
verify() {
    local name=$1 want=$2 dir="$tmp/$1" text errors=""
    shift 2
    [[ $(cat "$dir/code") == "$want" ]] || errors="$errors
    exit $(cat "$dir/code"), expected $want"
    for text; do
        case "$text" in
            !*) if grep -qF -- "${text#!}" "$dir/out"; then errors="$errors
    unexpected: ${text#!}"; fi ;;
            *) grep -qF -- "$text" "$dir/out" || errors="$errors
    missing: $text" ;;
        esac
    done
    if grep -qE 'demo\.invalid|demo-operator|synthetic CA' "$dir/out"; then errors="$errors
    printed a private value"; fi
    if [[ -s "$dir/violations" ]]; then errors="$errors
    $(cat "$dir/violations")"; fi
    if [[ -n $(ls -A "$dir/private") ]]; then errors="$errors
    left temporary files"; fi
    if [[ -n $errors ]]; then
        echo "FAIL $name$errors" >"$dir/result"
        sed 's/^/    | /' "$dir/out" >>"$dir/result"
    else
        echo "ok   $name" >"$dir/result"
    fi
}

# selected <name>: whether to run it. Without arguments, all run. Remembers which prefixes match a scenario.
matched=" "
selected() {
    local prefix code=1
    [[ -n $only ]] || return 0
    for prefix in $only; do [[ $1 != "$prefix"* ]] || { matched="$matched$prefix "; code=0; }; done
    return "$code"
}
# scenario <name> <exit code> <jq change> <expected text>... Ten run at a time.
names=""
scenario() {
    selected "$1" || return 0
    names="$names $1"
    { setup "$1" "$3"; run "$1" --environment "$scenario_env"; verify "$1" "$2" "${@:4}"; } &
    while (($(jobs -rp | grep -c .) >= 10)); do sleep 0.1; done
}

# ---- Scenarios ----

PROCEEDS="no finding blocks GitOps bootstrap"
BLOCKED="GitOps bootstrap is blocked"
REVIEW="open finding(s) before GitOps bootstrap"

scenario fresh 2 . "$PROCEEDS" "0 blocking" "EXPECTED  Lightspeed is not installed. AI Ops provisions it" "!requests Lightspeed from the provider" \
    "EXPECTED  OpenShift GitOps is not installed" "EXPECTED  No GPU workers" "EXPECTED  No MLflow" "EXPECTED  No object storage" "PENDING   Regional AWS GPU quota"
scenario operators-listed-once 2 . "platform-nvidia-gpu-operator, platform-observability-operators." "!platform-observability-operators, platform-observability-operators"
scenario complete 0 aiops \
    "0 warnings, 0 pending, 0 blocking" "All 2 Applications use this project" "1 GPU(s) allocatable"
scenario default-tls 2 'del(.insecure)' "$PROCEEDS" "!skips API certificate verification"
scenario bad-tls 1 '.insecure = "false"' "Cannot determine API certificate verification" "$BLOCKED"
scenario insecure-login 1 '.insecure = true' "skips API certificate verification" "Stopped" "$BLOCKED"
scenario wrong-user 1 '.user = "someone-else"' "does not match" "Stopped" "!someone-else"
scenario wrong-server 1 '.server = "https://api.other.invalid:6443"' "does not match" "!other.invalid"
scenario login-changed 1 '.laterUser = "someone-else"' "login changed or expired during the run" "$BLOCKED"
scenario not-admin 1 '.admin = "no"' "lacks cluster-admin" "$BLOCKED"
scenario wrong-release 1 '.api.clusterversions.status.desired.version = "9.10.1"' "does not match the approved 9.1 release" "$BLOCKED"
scenario old-client 2 '.client = "8.20.0"' "older than the cluster" "$PROCEEDS"
scenario after-restart 1 '.api.nodes.items[6].status.conditions[0].status = "Unknown" | .api.certificatesigningrequests.items = [{status: {}}]
    | .api.clusteroperators.items[0].status.conditions[1].status = "True"' "1 node(s) are not Ready" "1 certificate request(s) await" "degraded cluster Operators: dns" "$BLOCKED"
scenario fewer-workers 1 'del(.api.nodes.items[6])' "Only 3 of 4 requested base workers" "$PROCEEDS"
scenario no-default-storage 1 '.api.storageclasses.items[0].metadata.annotations = {}' "No default storage class" "$PROCEEDS"
scenario two-defaults 2 '.api.storageclasses.items += [.api.storageclasses.items[0] | .metadata.name = "gp2-csi"]' "Several default storage classes" "$PROCEEDS"
scenario no-gitops-channel 1 'del(.api["packagemanifests/openshift-gitops-operator"])' "does not offer openshift-gitops-operator" "$BLOCKED"
scenario no-ai-channel 1 '.api["packagemanifests/rhods-operator"].status.channels[0].name = "fast"' "openshift-ai 8.8 is not on stable-8.8" "$PROCEEDS"
scenario catalog-down 1 '.api.catalogsources.items[0].status.connectionState.lastObservedState = "TRANSIENT_FAILURE"' "Catalog redhat-operators is TRANSIENT_FAILURE" "$BLOCKED"
scenario no-cert-manager 1 '.api.subscriptions.items = [] | .api.clusterserviceversions.items = [] | .api.deployments.items = []' "cert-manager is not installed" "$PROCEEDS"
scenario unreadable 2 '.api.nodes = "forbidden" | .api.customresourcedefinitions = "timeout" | .api.subscriptions = "timeout"' \
    "Nodes could not be read, permission denied" "did not respond in time" "review" "!EXPECTED  OpenShift GitOps" "!EXPECTED  No GPU"
scenario unreadable-applications 2 'gitops("") | .api.applications = "forbidden"' "Argo CD Applications could not be read" "review" "Summary"
scenario foreign-gitops 2 'gitops("https://git.other.invalid/else")' "use another repository" "review"
scenario unowned-gitops 2 'gitops("")' "No Application shows who owns" "review"
scenario unowned-gpu 2 'gpu({})' "GPU MachineSet(s) have no Argo CD owner" "4 base workers as requested" "$PROCEEDS"
scenario lightspeed-handoff 2 'lightspeed({}; {})' "Recorded writers: rhdp-installer" "$PROCEEDS"
scenario lightspeed-absent 0 'gpu(tracking)' "EXPECTED  Lightspeed is not installed. AI Ops provisions it" "$PROCEEDS" "0 warnings, 0 pending, 0 blocking"
scenario lightspeed-owned 0 aiops "PASS      Lightspeed Operator runs on stable" "Its MaaS route was not tested" "PASS      Lightspeed Operator belongs to AI Ops through Application synthetic" \
    "PASS      OLSConfig belongs to AI Ops through Application synthetic" "0 warnings, 0 pending, 0 blocking" "$PROCEEDS"
scenario lightspeed-foreign-operator 2 'aiops | (.api.subscriptions.items[] | select(.spec.name == "lightspeed-operator") | .metadata.annotations) = {}' \
    "WARN      Lightspeed Operator has no Argo CD owner" "Affects: AI Ops only" "$PROCEEDS"
scenario lightspeed-foreign-config 2 'aiops | .api.olsconfigs.items[0].metadata.annotations = {}' "WARN      OLSConfig has no Argo CD owner" "Affects: AI Ops only" "$PROCEEDS"
scenario lightspeed-api-only 2 'aiops | uninstall("lightspeed-operator")' \
    "WARN      The Lightspeed API exists without its Operator subscription" "$PROCEEDS" "!EXPECTED  Lightspeed is not installed"
scenario lightspeed-failed 2 'aiops | (.api.clusterserviceversions.items[] | select(.metadata.name == "lightspeed-operator") | .status.phase) = "Failed"' \
    "WARN      Lightspeed Operator on stable is Failed" "PASS      Lightspeed Operator belongs to AI Ops" "$PROCEEDS" "!PASS      Lightspeed Operator runs"
scenario self-signed-ingress 2 '.curl = "000 60"' "(cluster ingress CA)" "!certificate verification failed"
scenario untrusted-ingress 2 '.curl = "000 60" | .curlWithCA = "000 60"' "certificate verification failed" "$PROCEEDS"
lightspeed_requested=true
scenario lightspeed-requested 2 'gpu(tracking)' "WARN      The environment definition requests Lightspeed from the provider" "EXPECTED  Lightspeed is not installed" "$PROCEEDS"
lightspeed_requested=false
scenario malformed-response 1 '.api.clusterversions = "[]"' "Preflight stopped unexpectedly" "!Summary"
scenario dns-failure 2 '.curl = "000 6"' "DNS lookup failed"

# GitOps installation and ownership.
scenario gitops-healthy 0 'settled | ours' "PASS      Argo CD instances available: 1, in openshift-gitops" "PASS      All 1 Applications use this project" "$PROCEEDS"
# Our own bootstrap must be able to finish, repair and upgrade what it installed.
scenario bootstrap-complete 0 'settled | bootstrapped' "PASS      The OpenShift GitOps Operator is installed" "PASS      This project’s bootstrap owns the Argo CD instance" "$PROCEEDS"
scenario bootstrap-with-applications 0 'settled | bootstrapped | project("demo"; "deployment/bootstrap/demo"; [])' "PASS      All 1 Applications use this project" "$PROCEEDS"
scenario bootstrap-unapproved 2 'settled | bootstrapped | del(.api.argocds, .api.applications) | .api.customresourcedefinitions |= map(select(contains("argoproj") | not)) | .api.clusterserviceversions.items |= map(select(.metadata.name != "openshift-gitops-operator"))' \
    "PENDING   This project’s OpenShift GitOps installation is unfinished (NotInstalled)" "$PROCEEDS" "!GitOps bootstrap and" "!FAIL"
scenario bootstrap-installing 2 'settled | bootstrapped | editcsv("openshift-gitops-operator"; .status.phase = "Installing")' "installation is unfinished (Installing)" "$PROCEEDS"
scenario bootstrap-unconfigured 2 'settled | bootstrapped | del(.api.argocds.items[0].spec)' "PENDING   This project’s bootstrap has not configured the Argo CD instance yet" "$PROCEEDS"
scenario bootstrap-restarting 1 'settled | bootstrapped | .api.argocds.items[0].status.phase = "Pending"' "FAIL      1 of 1 Argo CD instance(s) are not available" "$PROCEEDS"
scenario bootstrap-upgrade 2 'settled | bootstrapped | (.api.subscriptions.items[] | select(.spec.name == "openshift-gitops-operator") | .spec.channel) = "gitops-7.6"' "WARN      OpenShift GitOps follows gitops-7.6 instead of gitops-7.7" "$PROCEEDS"
scenario bootstrap-failed 1 'settled | bootstrapped | editcsv("openshift-gitops-operator"; .status.phase = "Failed")' "FAIL      OpenShift GitOps on gitops-7.7 is Failed" "$BLOCKED"
scenario bootstrap-second-instance 2 'settled | bootstrapped | .api.argocds.items += [{metadata: {namespace: "team-gitops"}, status: {phase: "Available"}}]' "WARN      2 Argo CD instances exist" "$REVIEW" "!bootstrap owns"
scenario bootstrap-foreign-applications 2 'settled | bootstrapped | foreign("else"; [])' "WARN      1 of 1 Applications use another repository" "$REVIEW"
scenario gitops-unowned 2 'settled | bootstrapped | del(.api.subscriptions.items[].metadata.labels)' "PENDING   No Application shows who owns this Argo CD" "$REVIEW" "!bootstrap owns"
scenario gitops-no-instance 2 'settled | gitops("") | .api.argocds.items = []' "WARN      No Argo CD instance exists" "$REVIEW" "!PASS      Argo CD instances"
scenario gitops-no-instance-apps 2 'settled | ours | .api.argocds.items = []' "WARN      No Argo CD instance exists" "responsible Argo CD instance is not identified" "$REVIEW" "!PASS      All 1 Applications"
scenario gitops-no-instance-api 2 'settled | ours | del(.api.argocds) | .api.customresourcedefinitions |= map(select(contains("argocds") | not))' \
    "WARN      The Argo CD instance API is missing" "responsible Argo CD instance is not identified" "$REVIEW" "!PASS      All 1 Applications"
scenario gitops-unreadable-instances 2 'settled | ours | .api.argocds = "forbidden"' "Argo CD instances could not be read, permission denied" "is not identified" "$REVIEW" "!PASS      All 1 Applications"
scenario gitops-ambiguous 2 'settled | ours | .api.argocds.items += [{metadata: {namespace: "team-gitops"}, status: {phase: "Available"}}]' \
    "WARN      2 Argo CD instances exist, so the responsible controller is ambiguous" "$REVIEW" "!PASS      All 1 Applications"
scenario gitops-other-namespace 2 'settled | ours | .api.applications.items[0].metadata.namespace = "team-apps"' "WARN      1 of 1 Applications are outside openshift-gitops" "$REVIEW" "!PASS      All 1 Applications"
scenario gitops-unavailable 1 'settled | ours | .api.argocds.items[0].status.phase = "Pending"' "FAIL      1 of 1 Argo CD instance(s) are not available" "$BLOCKED" "!PASS      All 1 Applications"
scenario gitops-conflicting-subscriptions 2 'settled | ours | duplicate("openshift-gitops-operator"; "latest")' \
    "WARN      2 subscriptions request openshift-gitops-operator, on: gitops-7.7, latest" "$REVIEW" "!installed on the approved channel"
scenario other-conflicting-subscriptions 2 'aiops | duplicate("openshift-cert-manager-operator"; "tech-preview") | duplicate("lightspeed-operator"; "alpha")' \
    "2 subscriptions request openshift-cert-manager-operator" "2 subscriptions request lightspeed-operator" "$PROCEEDS" "!PASS      cert-manager Operator" "!PASS      Lightspeed Operator"

# GPU readiness never affects bootstrap.
scenario gpu-healthy 0 settled "PASS      1 GPU(s) allocatable across all 1 GPU worker(s)" "0 warnings, 0 pending, 0 blocking" "$PROCEEDS"
scenario gpu-awaiting-operator 0 'gpuworker(tracking; "0")' "EXPECTED  GPU workers await the NVIDIA GPU Operator" "$PROCEEDS" "!GPU(s) allocatable"
scenario gpu-no-capacity 1 'settled | .api.nodes.items[-1].status.allocatable = {}' "FAIL      Only 0 of 1 Ready GPU worker(s) offer allocatable GPUs" \
    "Affects: platform-nvidia-gpu-operator" "$PROCEEDS" "!PASS      0 GPU" "!EXPECTED  GPU workers await"
scenario gpu-partial-capacity 1 'settled | gpuworker(tracking; "0")' "FAIL      Only 1 of 2 Ready GPU worker(s) offer allocatable GPUs" "$PROCEEDS" "!GPU(s) allocatable across"
scenario gpu-rolling-out 2 'settled | .api.nodes.items[-1].status.allocatable = {} | .api.clusterpolicies.items[0].status.state = "notReady"' \
    "WARN      GPU installation is incomplete: Operator Succeeded, ClusterPolicy notReady, GPUs on 0 of 1" "$PROCEEDS"
scenario gpu-no-policy 2 'gpuworker(tracking; "0") | gpuoperator([])' "WARN      GPU installation is incomplete: Operator Succeeded, ClusterPolicy missing" "$PROCEEDS"
scenario gpu-worker-down 2 'settled | .api.nodes.items[-1].status.conditions[0].status = "False"' "WARN      0 of 1 GPU workers are Ready" "PENDING   GPU capacity cannot be judged" "$PROCEEDS" "!GPU(s) allocatable"
scenario gpu-worker-cordoned 2 'settled | .api.nodes.items[-1].spec.unschedulable = true' "WARN      1 GPU worker(s) are cordoned" "$PROCEEDS"
scenario gpu-unknown-provider 2 'gpuworker(tracking; "1")' "WARN      GPU software exists without an NVIDIA GPU Operator subscription (1 GPU(s) allocatable)" "$PROCEEDS" "!GPU(s) allocatable across"

# A missing subscription never proves that an Operator is absent.
scenario gitops-residual-csv 2 'settled | residual("openshift-gitops-operator")' "WARN      openshift-gitops-operator is installed (Succeeded) without a subscription" "$REVIEW" "!EXPECTED  OpenShift GitOps"
scenario gitops-residual-csv-and-api 2 'settled | ours | unsubscribe("openshift-gitops-operator")' "WARN      openshift-gitops-operator is installed (Succeeded) without a subscription" "$REVIEW" \
    "!installed on the approved channel" "!EXPECTED  OpenShift GitOps"
scenario gitops-residual-api 2 'settled | crd("argocds.argoproj.io") | .api.argocds = {items: []}' "WARN      Argo CD APIs exist without the OpenShift GitOps Operator" "$REVIEW" "!EXPECTED  OpenShift GitOps"
scenario gitops-residual-renamed 2 'settled | residual("openshift-gitops-operator") | .api.clusterserviceversions.items[-1].metadata.name = "renamed.v1"' "openshift-gitops-operator is installed" "$REVIEW"
scenario gitops-residual-property 2 'settled | residual("openshift-gitops-operator") | .api.clusterserviceversions.items[-1].metadata |= (.name = "renamed.v1" | .labels = {}
    | .annotations = {"operatorframework.io/properties": ({properties: [{type: "olm.package", value: {packageName: "openshift-gitops-operator"}}]} | tojson)})' "openshift-gitops-operator is installed" "$REVIEW"
scenario gitops-residual-unlabeled 2 'settled | .api.clusterserviceversions.items += [{metadata: {namespace: "a", name: "openshift-gitops-operator.v7.7.1"}, status: {phase: "Failed"}}]' \
    "WARN      openshift-gitops-operator is installed (Failed) without a subscription" "$REVIEW"
scenario gitops-other-package 0 'settled | residual("openshift-gitops-operator-extras")' "EXPECTED  OpenShift GitOps is not installed" "$PROCEEDS"
scenario gitops-copied-csv 0 'settled | residual("openshift-gitops-operator") | .api.clusterserviceversions.items[-1].metadata.labels["olm.copiedFrom"] = "elsewhere"' "EXPECTED  OpenShift GitOps is not installed" "$PROCEEDS"
scenario gitops-unreadable-csvs 2 'settled | .api.clusterserviceversions = "forbidden"' "PENDING   Installed Operators could not be read, permission denied" "$REVIEW" "!EXPECTED  OpenShift GitOps" "!EXPECTED  Lightspeed"
scenario gitops-unreadable-apis 2 'settled | .api.customresourcedefinitions = "timeout"' "PENDING   Existing Argo CD APIs could not be checked" "$REVIEW" "!EXPECTED  OpenShift GitOps" "!EXPECTED  Lightspeed"
scenario gitops-second-namespace 2 'settled | ours | .api.clusterserviceversions.items += [csv("openshift-gitops-operator"; "elsewhere")]' \
    "WARN      openshift-gitops-operator is also installed outside its subscription’s namespace" "$REVIEW" "!installed on the approved channel"
scenario gpu-residual-csv 2 'settled | unsubscribe("gpu-operator-certified")' "WARN      gpu-operator-certified is installed (Succeeded) without a subscription" "PASS      1 GPU(s) allocatable" "$PROCEEDS"
scenario gpu-residual-csv-no-workers 2 'residual("gpu-operator-certified")' "WARN      gpu-operator-certified is installed (Succeeded) without a subscription" "$PROCEEDS" "!platform-nvidia-gpu-operator, platform-observability"
scenario gpu-residual-csv-awaiting 2 'gpuworker(tracking; "0") | residual("gpu-operator-certified")' "WARN      gpu-operator-certified is installed (Succeeded) without a subscription" "$PROCEEDS" "!EXPECTED  GPU workers await"
scenario gpu-residual-api 2 'crd("clusterpolicies.nvidia.com") | .api.clusterpolicies = {items: []}' "WARN      APIs of gpu-operator-certified remain without an installed version" "$PROCEEDS" "!platform-nvidia-gpu-operator, platform-observability"
scenario gpu-unreadable-apis 2 'gpuworker(tracking; "0") | .api.customresourcedefinitions = "timeout"' "PENDING   The absence of gpu-operator-certified could not be confirmed" "!EXPECTED  GPU workers await" "!platform-nvidia-gpu-operator, platform-observability"
scenario lightspeed-residual-csv 2 'settled | residual("lightspeed-operator")' "WARN      lightspeed-operator is installed (Succeeded) without a subscription" "Affects: AI Ops only" "$PROCEEDS" "!EXPECTED  Lightspeed"
scenario lightspeed-residual-csv-and-api 2 'aiops | unsubscribe("lightspeed-operator")' "WARN      lightspeed-operator is installed (Succeeded) without a subscription" "PASS      OLSConfig is Ready" "$PROCEEDS" "!PASS      Lightspeed Operator"

scenario cert-manager-residual-down 1 'settled | unsubscribe("openshift-cert-manager-operator") | .api.deployments.items |= .[:1]' "WARN      openshift-cert-manager-operator is installed (Succeeded) without a subscription" \
    "FAIL      Only 1 of 3 cert-manager workloads are available" "$PROCEEDS"

# GPU capacity is judged from the nodes, even when MachineSets or Operator evidence cannot be read.
scenario gpu-machinesets-forbidden 2 'settled | .api.machinesets = "forbidden"' "PENDING   GPU MachineSets could not be read, permission denied" "PASS      1 GPU(s) allocatable" "$PROCEEDS"
scenario gpu-machinesets-timeout-no-capacity 1 'settled | nogpus | .api.machinesets = "timeout"' "PENDING   GPU MachineSets could not be read, the API did not respond in time" "FAIL      Only 0 of 1 Ready GPU worker(s)" "$PROCEEDS"
scenario gpu-machinesets-unreadable-partial 1 'settled | gpuworker(tracking; "0") | .api.machinesets = "forbidden"' "PENDING   GPU MachineSets could not be read" "FAIL      Only 1 of 2 Ready GPU worker(s)" "$PROCEEDS"
scenario gpu-machinesets-unreadable-no-workers 2 '.api.machinesets = "forbidden"' "PENDING   GPU MachineSets could not be read" "$PROCEEDS" "!EXPECTED  No GPU workers"
scenario gpu-nodes-unreadable 2 'settled | .api.nodes = "forbidden"' "PENDING   GPU nodes and their capacity could not be read, permission denied" "!GPU(s) allocatable" "!EXPECTED  No GPU"
scenario gpu-nodes-unreadable-unowned 2 'gpu({}) | .api.nodes = "timeout"' "GPU nodes and their capacity could not be read" "WARN      1 GPU MachineSet(s) have no Argo CD owner"
scenario gpu-no-capacity-unreadable-operator 1 'settled | nogpus | .api.clusterserviceversions = "forbidden"' "FAIL      Only 0 of 1 Ready GPU worker(s)" "PENDING   Installed Operators could not be read"
scenario gpu-no-capacity-residual 1 'settled | nogpus | unsubscribe("gpu-operator-certified")' "FAIL      Only 0 of 1 Ready GPU worker(s)" "without a subscription" "$PROCEEDS"
scenario gpu-policy-unreadable 2 'settled | .api.clusterpolicies = "timeout"' "PENDING   The NVIDIA ClusterPolicy could not be read" "$PROCEEDS" "!GPU(s) allocatable" "!incomplete"

# Conflicting subscriptions give the same report in either order.
for order in "" " | reversed"; do
    pair=${order:+-reversed}
    scenario "gpu-conflict$pair" 2 "settled | duplicate(\"gpu-operator-certified\"; \"beta\")$order" "WARN      2 subscriptions request gpu-operator-certified, on: beta, stable" \
        "Affects: platform-nvidia-gpu-operator" "PASS      1 GPU(s) allocatable" "$PROCEEDS" "!gpu-operator-certified runs on"
    scenario "gpu-conflict-incomplete$pair" 2 "settled | halfinstalled(\"gpu-operator-certified\")$order" "WARN      2 subscriptions request gpu-operator-certified" "PASS      1 GPU(s) allocatable" "$PROCEEDS" "!gpu-operator-certified runs on"
    scenario "gpu-conflict-no-capacity$pair" 1 "settled | nogpus | halfinstalled(\"gpu-operator-certified\")$order" "2 subscriptions request gpu-operator-certified" "FAIL      Only 0 of 1 Ready GPU worker(s)" "$PROCEEDS"
    scenario "gpu-conflict-rolling-out$pair" 2 "settled | nogpus | .api.clusterpolicies.items[0].status.state = \"notReady\" | halfinstalled(\"gpu-operator-certified\")$order" \
        "WARN      GPU installation is incomplete: Operator unresolved, ClusterPolicy notReady" "$PROCEEDS"
done

# Tracking alone never proves ownership of Lightspeed.
scenario lightspeed-other-application 2 'lightspeedby("else"; "else") | foreign("else"; [operator, config])' "WARN      Lightspeed Operator is managed by Application else from another repository" \
    "WARN      OLSConfig is managed by Application else from another repository" "Affects: AI Ops only" "PASS      OLSConfig is Ready" "!belongs to AI Ops"
scenario lightspeed-other-operator-application 2 'lightspeedby("else"; "synthetic") | foreign("else"; [operator]) | project("synthetic"; "gitops/solutions/ai-ops/synthetic/manifests"; [config])' \
    "WARN      Lightspeed Operator is managed by Application else from another repository" "PASS      OLSConfig belongs to AI Ops"
scenario lightspeed-other-config-application 2 'lightspeedby("synthetic"; "else") | foreign("else"; [config]) | project("synthetic"; "gitops/solutions/ai-ops/synthetic/manifests"; [operator])' \
    "PASS      Lightspeed Operator belongs to AI Ops" "WARN      OLSConfig is managed by Application else from another repository"
scenario lightspeed-conflicting-applications 2 'lightspeedby("platform"; "else") | project("platform"; "gitops/platform/example/manifests"; [operator]) | foreign("else"; [config])' \
    "WARN      Lightspeed Operator is managed by Application platform outside gitops/solutions/ai-ops/" "WARN      OLSConfig is managed by Application else from another repository" "!belongs to AI Ops"
scenario lightspeed-other-module 2 'lightspeedby("platform"; "platform") | project("platform"; "gitops/platform/example/manifests"; [operator, config])' \
    "WARN      Lightspeed Operator is managed by Application platform outside gitops/solutions/ai-ops/" "WARN      OLSConfig is managed by Application platform outside" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-two-components 0 'lightspeedby("one"; "two") | project("one"; "gitops/solutions/ai-ops/one/manifests"; [operator]) | project("two"; "gitops/solutions/ai-ops/two/manifests"; [config])' \
    "Lightspeed Operator belongs to AI Ops through Application one" "OLSConfig belongs to AI Ops through Application two" "$PROCEEDS"
scenario lightspeed-missing-application 2 'lightspeedby("gone"; "gone")' "PENDING   Lightspeed Operator names an Application that was not found" "PENDING   OLSConfig names an Application that was not found" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-without-argocd 2 'settled | lightspeed(operatorby("gone"); configby("gone"))' "PENDING   Lightspeed Operator names an Application that was not found" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-unreadable-applications 2 'aiops | .api.applications = "forbidden"' "PENDING   Lightspeed Operator ownership evidence could not be read, permission denied" \
    "PENDING   OLSConfig ownership evidence could not be read, permission denied" "PASS      Lightspeed Operator runs on stable" "!belongs to AI Ops"
scenario lightspeed-ambiguous-controller 2 'aiops | .api.argocds.items += [{metadata: {namespace: "team-gitops"}, status: {phase: "Available"}}]' \
    "PENDING   Lightspeed Operator is tracked by Application synthetic, but its responsible Argo CD instance is not identified" "!belongs to AI Ops"
scenario lightspeed-other-installation 2 'aiops | .api.olsconfigs.items[0].metadata.annotations["argocd.argoproj.io/installation-id"] = "elsewhere"' \
    "PASS      Lightspeed Operator belongs to AI Ops" "PENDING   OLSConfig is tracked by Application synthetic, but its responsible Argo CD instance is not identified" "$PROCEEDS"
scenario lightspeed-copied-tracking 2 'aiops | .api.olsconfigs.items[0].metadata.annotations = operatorby("synthetic")' "PENDING   OLSConfig carries tracking that does not identify it" "$PROCEEDS" "!OLSConfig belongs"
scenario lightspeed-unconfirmed 2 'aiops | .api.applications.items[-1].status = {}' "PENDING   Application synthetic does not list Lightspeed Operator among its resources" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-unknown-source 2 'aiops | del(.api.applications.items[-1].spec.source.path)' "PENDING   The source of Application synthetic, which tracks OLSConfig, could not be compared" "!belongs to AI Ops"
scenario lightspeed-not-ready 2 'aiops | .api.olsconfigs.items[0].status.overallStatus = "NotReady"' "WARN      OLSConfig status is NotReady" "PASS      OLSConfig belongs to AI Ops" "$PROCEEDS"
scenario lightspeed-two-configs 2 'aiops | .api.olsconfigs.items += [.api.olsconfigs.items[0] | .metadata.name = "other"]' "WARN      2 OLSConfig resources exist" "$PROCEEDS" "!OLSConfig is Ready"

# The Application must list the exact resource, on this cluster.
NOT_OWNER="!Lightspeed Operator belongs to AI Ops"
scenario lightspeed-namespace-mismatch 2 'aiops | .api.applications.items[-1].status.resources[0].namespace = "elsewhere"' "PENDING   Application synthetic does not list Lightspeed Operator among its resources" \
    "PASS      OLSConfig belongs to AI Ops" "$PROCEEDS" "$NOT_OWNER"
scenario lightspeed-group-mismatch 2 'aiops | .api.applications.items[-1].status.resources[0].group = "apps.other.invalid"' "PENDING   Application synthetic does not list Lightspeed Operator" "$PROCEEDS" "$NOT_OWNER"
scenario lightspeed-cluster-scoped-config 0 'aiops | .api.olsconfigs.items[0].metadata.annotations = tracks("synthetic"; "ols.openshift.io/OLSConfig:/cluster")' "PASS      OLSConfig belongs to AI Ops" "$PROCEEDS"
scenario lightspeed-remote-cluster 2 'aiops | destination({server: "https://api.other.invalid:6443"})' "WARN      Lightspeed Operator is tracked by Application synthetic, which targets another cluster" \
    "WARN      OLSConfig is tracked by Application synthetic, which targets another cluster" "Affects: AI Ops only" "$PROCEEDS" "!belongs to AI Ops" "!other.invalid"
scenario lightspeed-named-cluster 2 'aiops | destination({name: "production"})' "PENDING   The destination cluster of Application synthetic, which tracks Lightspeed Operator, is not established" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-no-destination 2 'aiops | destination({})' "PENDING   The destination cluster of Application synthetic" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-two-destinations 2 'aiops | destination({name: "in-cluster", server: "https://api.other.invalid:6443"})' "PENDING   The destination cluster of Application synthetic" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-unknown-api-url 2 'aiops | destination({server: "https://api.demo.invalid:6443"}) | del(.api.infrastructures.status.apiServerURL, .api.infrastructures.status.apiServerInternalURI)' \
    "PENDING   The destination cluster of Application synthetic" "$PROCEEDS" "!belongs to AI Ops" "!targets another cluster"
scenario lightspeed-in-cluster-name 0 'aiops | destination({name: "in-cluster", namespace: "example"})' "Lightspeed Operator belongs to AI Ops" "OLSConfig belongs to AI Ops" "$PROCEEDS"
scenario lightspeed-own-api-url 0 'aiops | destination({server: "https://API.demo.invalid:6443/"})' "Lightspeed Operator belongs to AI Ops" "$PROCEEDS"
scenario lightspeed-own-internal-url 0 'aiops | destination({server: "https://api-int.demo.invalid:6443"})' "Lightspeed Operator belongs to AI Ops" "$PROCEEDS"

# ADR 0012 allows one Application per resource, even within one module.
CLAIMED="WARN      Lightspeed Operator is claimed by several Applications: openshift-gitops/second, openshift-gitops/synthetic"
scenario lightspeed-overlap-same-module 2 'aiops | project("second"; "gitops/solutions/ai-ops/second/manifests"; [operator, config])' "$CLAIMED" \
    "WARN      OLSConfig is claimed by several Applications" "Affects: AI Ops only" "$PROCEEDS" "!belongs to AI Ops"
scenario lightspeed-overlap-other-module 2 'aiops | project("second"; "gitops/platform/second/manifests"; [operator])' "$CLAIMED" "PASS      OLSConfig belongs to AI Ops" "$PROCEEDS" "$NOT_OWNER"
scenario lightspeed-overlap-foreign 2 'aiops | foreign("second"; [operator])' "$CLAIMED" "PASS      OLSConfig belongs to AI Ops" "$NOT_OWNER"
scenario lightspeed-overlap-same-name 2 'aiops | project("synthetic"; "gitops/solutions/ai-ops/synthetic/manifests"; [operator]) | .api.applications.items[-1].metadata.namespace = "team-apps"' \
    "WARN      Lightspeed Operator is claimed by several Applications: openshift-gitops/synthetic, team-apps/synthetic" "$NOT_OWNER"
scenario lightspeed-overlap-tracker-unlisted 2 'aiops | .api.applications.items[-1].status = {} | project("second"; "gitops/solutions/ai-ops/second/manifests"; [operator])' "$CLAIMED" "$PROCEEDS" "$NOT_OWNER"
scenario lightspeed-overlap-tracker-gone 2 'lightspeedby("gone"; "gone") | project("second"; "gitops/solutions/ai-ops/second/manifests"; [operator])' \
    "WARN      Lightspeed Operator is claimed by several Applications: gone, openshift-gitops/second" "$PROCEEDS" "$NOT_OWNER"
scenario lightspeed-overlap-copied-tracking 2 'aiops | .api.olsconfigs.items[0].metadata.annotations = operatorby("synthetic") | project("second"; "gitops/solutions/ai-ops/second/manifests"; [config])' \
    "WARN      OLSConfig is claimed by several Applications: openshift-gitops/second, openshift-gitops/synthetic" "$PROCEEDS" "!OLSConfig belongs"
scenario lightspeed-overlap-remote 0 'aiops | project("second"; "gitops/solutions/ai-ops/second/manifests"; [operator, config]) | destination({server: "https://api.other.invalid:6443"})' \
    "Lightspeed Operator belongs to AI Ops through Application synthetic" "OLSConfig belongs to AI Ops" "$PROCEEDS"
scenario lightspeed-overlap-unresolved 2 'aiops | project("second"; "gitops/solutions/ai-ops/second/manifests"; [operator]) | destination({name: "production"})' \
    "PENDING   Another Application also lists Lightspeed Operator, but its destination cluster is not established" "PASS      OLSConfig belongs to AI Ops" "$PROCEEDS" "$NOT_OWNER"

# The CSV that a subscription references must be an original, in place and from the same package.
GITOPS_PASS="!installed on the approved channel"
scenario csv-copied-label 1 'settled | ours | editcsv("openshift-gitops-operator"; .metadata.labels["olm.copiedFrom"] = "elsewhere")' "FAIL      OpenShift GitOps on gitops-7.7 is NotInstalled" "$BLOCKED" "$GITOPS_PASS"
scenario csv-copied-reason 1 'settled | ours | editcsv("openshift-gitops-operator"; .status.reason = "Copied")' "FAIL      OpenShift GitOps on gitops-7.7 is NotInstalled" "$BLOCKED" "$GITOPS_PASS"
scenario csv-missing 1 'settled | ours | .api.clusterserviceversions.items |= map(select(.metadata.name != "openshift-gitops-operator"))' "FAIL      OpenShift GitOps on gitops-7.7 is NotInstalled" "$BLOCKED" "$GITOPS_PASS"
scenario csv-elsewhere 2 'settled | ours | editcsv("openshift-gitops-operator"; csv("openshift-gitops-operator"; "elsewhere"))' "WARN      openshift-gitops-operator is also installed outside its subscription’s namespace" "$REVIEW" "$GITOPS_PASS"
scenario csv-other-package 2 'settled | ours | othercsv("openshift-gitops-operator")' "WARN      The openshift-gitops-operator subscription references a CSV that identifies another package" "$REVIEW" "$GITOPS_PASS"
scenario csv-other-package-property 2 'settled | ours | editcsv("openshift-gitops-operator"; .metadata |= (.labels = {} | .annotations = {"operatorframework.io/properties": ({properties: [{type: "olm.package", value: {packageName: "unrelated"}}]} | tojson)}))' \
    "references a CSV that identifies another package" "$REVIEW" "$GITOPS_PASS"
scenario csv-mixed-packages 2 'settled | ours | editcsv("openshift-gitops-operator"; .metadata.annotations = {"operatorframework.io/properties": ({properties: [{type: "olm.package", value: {packageName: "unrelated"}}]} | tojson)})' \
    "references a CSV that identifies another package" "$REVIEW" "$GITOPS_PASS"
scenario csv-unidentified 2 'settled | ours | renamecsv("openshift-gitops-operator"; "renamed.v1") | editcsv("renamed.v1"; .metadata.labels = {})' \
    "PENDING   The package of the CSV that the openshift-gitops-operator subscription references is not established" "$REVIEW" "$GITOPS_PASS"
scenario csv-nonstandard-name 0 'settled | ours | renamecsv("openshift-gitops-operator"; "renamed.v1")' "PASS      The OpenShift GitOps Operator is installed on the approved channel" "$PROCEEDS"
scenario csv-name-fallback 0 'settled | ours | renamecsv("openshift-gitops-operator"; "openshift-gitops-operator.v7.7.1") | editcsv("openshift-gitops-operator.v7.7.1"; .metadata.labels = {})' \
    "PASS      The OpenShift GitOps Operator is installed on the approved channel" "$PROCEEDS"
scenario csv-failed 1 'settled | ours | editcsv("openshift-gitops-operator"; .status.phase = "Failed")' "FAIL      OpenShift GitOps on gitops-7.7 is Failed" "$BLOCKED"
# OLM cuts the label of a long package and namespace to 63 characters.
long='settled | install("cluster-observability-operator"; "stable")
    | (.api.subscriptions.items[-1], .api.clusterserviceversions.items[-1]).metadata.namespace = "openshift-cluster-observability-operator"'
scenario csv-long-label 2 "$long"' | editcsv("cluster-observability-operator"; .metadata.labels = {"operators.coreos.com/cluster-observability-operator.openshift-cluster-observability": ""})' \
    "PASS      cluster-observability-operator runs on stable" "!identifies another package"
scenario csv-long-label-other 2 "$long"' | editcsv("cluster-observability-operator"; .metadata.labels = {"operators.coreos.com/cluster-observability-other.openshift-cluster-observability-o": ""})' \
    "WARN      The cluster-observability-operator subscription references a CSV that identifies another package"
scenario csv-other-package-gpu 2 'settled | othercsv("gpu-operator-certified")' "WARN      The gpu-operator-certified subscription references a CSV that identifies another package" \
    "PASS      1 GPU(s) allocatable" "$PROCEEDS" "!gpu-operator-certified runs on"
scenario csv-other-package-lightspeed 2 'aiops | othercsv("lightspeed-operator")' "WARN      The lightspeed-operator subscription references a CSV" "Affects: AI Ops only" "$PROCEEDS" "!PASS      Lightspeed Operator runs"
scenario csv-other-package-cert-manager 2 'settled | editcsv("cert-manager.v1"; .metadata.labels = {"operators.coreos.com/unrelated.cert-manager-operator": ""})' \
    "WARN      The openshift-cert-manager-operator subscription references a CSV" "$PROCEEDS" "!PASS      cert-manager Operator"
scenario csv-other-package-component 2 'settled | install("nfd"; "stable") | othercsv("nfd")' "WARN      The nfd subscription references a CSV" "Affects: platform-node-feature-discovery" "$PROCEEDS" "!nfd runs on"

# Our storage Operator brings the bucket APIs. Without it, another provider owns them.
scenario storage-ours 0 'settled | install("odf-operator"; "stable-5.0") | crd("objectbucketclaims.objectbucket.io")' "PASS      odf-operator runs on stable-5.0, tracked by Argo CD" "!object storage" "!Object storage" "$PROCEEDS"
scenario storage-other 2 'settled | crd("objectbucketclaims.objectbucket.io")' "WARN      Object storage APIs already exist" "Affects: platform-object-storage" "$PROCEEDS"
# One component with three Operators.
OBS=platform-observability-operators
scenario observability-complete 0 observability "PASS      cluster-observability-operator runs on stable" "PASS      opentelemetry-product runs on stable" "PASS      tempo-product runs on stable" "!$OBS" "$PROCEEDS"
scenario observability-none 0 settled "platform-node-feature-discovery, $OBS." "!is partly installed" "!$OBS, $OBS"
for package in cluster-observability-operator opentelemetry-product tempo-product; do
    scenario "observability-without-$package" 2 "observability | remove(\"$package\")" "WARN      $OBS is partly installed. Missing: $package" "Affects: $OBS" "1 warnings" "$PROCEEDS" "!$package runs on"
    scenario "observability-only-$package" 2 "settled | observe(\"$package\")" "WARN      $OBS is partly installed. Missing: " "PASS      $package runs on stable" "$PROCEEDS" "!Missing: $package" "!, $package"
    scenario "observability-orphaned-$package" 2 "observability | unsubscribe(\"$package\") | editcsv(named(\"$package\"); .metadata.labels = {})" \
        "WARN      $package is installed (Succeeded) without a subscription" "Affects: $OBS" "$PROCEEDS" "!is partly installed" "!not installed yet: platform-kueue, platform-object-storage, platform-node-feature-discovery, $OBS"
    scenario "observability-leftover-$package" 2 "settled | leftbehind(named(\"$package\"))" "WARN      $package is installed (Succeeded) without a subscription" "WARN      $OBS is partly installed. Missing: " "!Missing: $package" "$PROCEEDS"
    scenario "observability-failed-$package" 1 "observability | editcsv(named(\"$package\"); .status.phase = \"Failed\")" "FAIL      $package on stable is Failed" "Affects: $OBS" "$PROCEEDS" "!is partly installed"
    scenario "observability-copied-$package" 0 "settled | leftbehind(named(\"$package\")) | editcsv(named(\"$package\"); .metadata.labels = {\"olm.copiedFrom\": \"other\"})" "$OBS." "!without a subscription" "!partly"
    scenario "observability-unlabelled-$package" 0 "observability | editcsv(named(\"$package\"); .metadata.labels = {})" "PASS      $package runs on stable" "$PROCEEDS"
    scenario "observability-elsewhere-$package" 2 "observability | leftbehind(named(\"$package\"))" "WARN      $package is also installed outside its subscription’s namespace" "$PROCEEDS"
done
scenario observability-pending 1 'observability | remove("tempo-product") | halfinstalled("tempo-product")' "FAIL      tempo-product on beta is NotInstalled" "Affects: $OBS" "$PROCEEDS" "!is partly installed"
# The community Operators name their builds alike and define the same APIs.
scenario observability-community 2 'settled | leftbehind(named("tempo-product")) | editcsv(named("tempo-product"); .metadata.annotations = property("tempo-operator"))' \
    "WARN      A CSV named like a build of tempo-product identifies another package" "Affects: $OBS" "$PROCEEDS" "!tempo-product is installed" "!not installed yet: platform-kueue, platform-object-storage, platform-node-feature-discovery, $OBS"
scenario observability-mismatched 2 'observability | editcsv(named("opentelemetry-product"); .metadata.annotations = property("opentelemetry-operator"))' \
    "WARN      The opentelemetry-product subscription references a CSV that identifies another package" "$PROCEEDS" "!opentelemetry-product runs on"
scenario observability-similar-name 0 'settled | leftbehind("tempo-operator-extras.v1.0.0") | leftbehind("tempo-operator.version")' "$OBS." "!tempo-product"
scenario leftover-without-v 2 'settled | leftbehind("rhods-operator.3.6.0") | leftbehind("nfd.5.0.0-1")' "WARN      rhods-operator is installed (Succeeded) without a subscription" "WARN      nfd is installed (Succeeded) without a subscription" "$PROCEEDS"
scenario leftover-cert-manager 2 'settled | unsubscribe("openshift-cert-manager-operator") | .api.clusterserviceversions.items |= map(select(.metadata.name != "cert-manager.v1")) | leftbehind("cert-manager-operator.v1.21.1")' \
    "WARN      openshift-cert-manager-operator is installed (Succeeded) without a subscription" "$PROCEEDS" "!runs without the Red Hat Operator"

# Missing evidence is never a success.
for client in unknown 9 v9.x 9.beta; do
    scenario "client-$client" 2 "settled | .client = \"$client\"" "PENDING   The oc client and cluster releases cannot be compared" "$PROCEEDS" "!is not older"
done
scenario client-build-only 0 'settled | .client = null | .clientBuild = "9.1.0-202601010000.p0.gabc1234"' "PASS      The oc client 9.1.0 is not older than the cluster" "$PROCEEDS"
scenario client-build-older 2 'settled | .client = null | .clientBuild = "8.20.0-202601010000.p0.gabc1234"' "WARN      The oc client 8.20.0 is older than the cluster" "$PROCEEDS"
scenario client-no-version 2 'settled | .client = null' "PENDING   The oc client and cluster releases cannot be compared" "$PROCEEDS" "!is not older"
scenario region-missing 2 'settled | del(.api.infrastructures.status.platformStatus.aws)' "PENDING   The cluster does not report its AWS region" "Affects: platform-gpu-workers" "$PROCEEDS" "!unknown region"
scenario provider-missing 2 'settled | .api.infrastructures.status = {}' "PENDING   The cluster does not report its infrastructure provider" "$REVIEW" "!Runs on"
scenario groups-without-users 2 'settled | .api.groups = records(["ai-admin", "ai-developer"])' "PASS      Groups recorded: ai-admin, ai-developer. Membership and permissions were not tested" \
    "PENDING   Demo groups exist without the ai-admin and ai-developer users" "$PROCEEDS" "!Users recorded"
scenario one-demo-user 2 'settled | .api.users = records(["demo-operator", "ai-admin"])' "WARN      Only one demo user is recorded: ai-admin" "$PROCEEDS"
scenario demo-identities 0 'settled | .api.users = records(["demo-operator", "ai-admin", "ai-developer"]) | .api.groups = records(["ai-admin", "ai-developer"])' \
    "PASS      Users recorded: ai-admin, ai-developer. Sign-in and permissions were not tested" "PASS      Groups recorded" "$PROCEEDS"
scenario admin-unknown 2 'settled | .admin = ""' "PENDING   Administrator access could not be checked" "$REVIEW" "!lacks cluster-admin"
scenario operator-status-missing 2 'settled | del(.api.clusteroperators.items[0].status.conditions[1])' "PENDING   Cluster Operators with incomplete status: dns" "$REVIEW" "!cluster Operators are available"
scenario no-issuer 2 'settled | .api.clusterissuers.items = []' "PENDING   No cluster issuer exists" "$PROCEEDS" "!0 cluster issuer(s) ready"
scenario registry-unavailable 2 'settled | .api.configs.status.conditions[0].status = "False"' "WARN      The internal image registry is unavailable" "$PROCEEDS"
scenario registry-unknown 2 'settled | del(.api.configs.status)' "PENDING   The internal image registry does not report its availability" "$PROCEEDS"
wait

# Explicit RHDP selection with both guards intact.
scenario_env=rhdp-aws
scenario demo-login 0 'aiops | .insecure = true' \
    "INFO      RHDP demo login skips API certificate verification" "0 warnings, 0 pending, 0 blocking" "$PROCEEDS" "!verification enabled"
scenario demo-tls-changed 1 '.insecure = true | .laterTLS = false' "verification changed" "$BLOCKED"
scenario demo-wrong-server 1 '.insecure = true | .server = "https://api.other.invalid:6443"' "does not match" "$BLOCKED" "!other.invalid"
scenario demo-wrong-user 1 '.insecure = true | .user = "other"' "does not match" "$BLOCKED"
scenario demo-ingress 2 '.insecure = true | .curl = "000 60"' "certificate verification failed" "!(cluster ingress CA)"
wait
scenario_env=test-env

# Cases that change the invocation or the checkout.
# flow <name>: run the function of this name.
flow() {
    selected "$1" || return 0
    names="$names $1"
    "$1" &
}
gate-proceeds() { setup gate-proceeds 'settled | nogpus'; run gate-proceeds --environment test-env --for-bootstrap; verify gate-proceeds 0 "1 blocking" "$PROCEEDS"; }
gate-blocked() { setup gate-blocked 'settled | .api.clusteroperators.items[0].status.conditions[0].status = "False"'; run gate-blocked --for-bootstrap --environment test-env; verify gate-blocked 1 "$BLOCKED"; }
gate-review() { setup gate-review 'settled | bootstrapped | foreign("else"; [])'; run gate-review --environment test-env --for-bootstrap; verify gate-review 2 "$REVIEW"; }
rerun() { setup rerun .; run rerun --environment test-env; mv "$tmp/rerun/out" "$tmp/rerun/first"; : >"$tmp/rerun/calls"; run rerun --environment test-env
  verify rerun 2 "$PROCEEDS"; cmp -s "$tmp/rerun/first" "$tmp/rerun/out" || echo "FAIL rerun output differs" >"$tmp/rerun/result"; }
no-env() { setup no-env .; rm "$tmp/no-env/repo/.env"; run no-env --environment test-env; verify no-env 1 "no usable .env" "Stopped"; }
no-tool() { setup no-tool .; mkdir "$tmp/partial"; cp -R "$tmp/bin/." "$tmp/partial/"; rm "$tmp/partial/jq"
  TEST_PATH="$tmp/partial" run no-tool --environment test-env; verify no-tool 1 "Missing local tools: jq" "Stopped"; }
unknown-environment() { setup unknown-environment .; run unknown-environment --environment ../test-env; verify unknown-environment 1 "Unknown environment" "Usage:"; }
bad-catalog() { setup bad-catalog .; echo 'products: [' >"$tmp/bad-catalog/repo/versions.yaml"; run bad-catalog --environment test-env; verify bad-catalog 1 "invalid YAML"; }
bad-subscription() { setup bad-subscription .; echo 'kind: [' >"$tmp/bad-subscription/repo/$observability/extra.yaml"; run bad-subscription --environment test-env; verify bad-subscription 1 "An Operator Subscription in Git is invalid" "Stopped"; }
for name in rerun no-env no-tool unknown-environment bad-catalog bad-subscription gate-proceeds gate-blocked gate-review; do flow "$name"; done
wait

# A rejected login must never reach the API.
for name in insecure-login bad-tls no-env; do
    [[ -d $tmp/$name ]] || continue
    if grep -qE '^(whoami|get|auth)' "$tmp/$name/calls"; then echo "FAIL $name contacted the cluster" >"$tmp/$name/result"; fi
done

for name in demo-wrong-server demo-wrong-user; do
    [[ -d $tmp/$name ]] || continue
    if grep -qE '^(get|auth) ' "$tmp/$name/calls"; then echo "FAIL $name queried resources" >"$tmp/$name/result"; fi
done

# Compare whole reports, so that no finding depends on the order in which the API lists subscriptions.
for name in gpu-conflict gpu-conflict-incomplete gpu-conflict-no-capacity gpu-conflict-rolling-out; do
    [[ ! -d $tmp/$name ]] || cmp -s "$tmp/$name/out" "$tmp/$name-reversed/out" || echo "FAIL $name-reversed differs from $name" >"$tmp/$name-reversed/result"
done

status=0 count=0
for name in $names; do
    count=$((count + 1))
    cat "$tmp/$name/result" || status=1
    grep -q '^ok ' "$tmp/$name/result" || status=1
done
for prefix in $only; do [[ $matched == *" $prefix "* ]] || { echo "No scenario name starts with: $prefix"; status=1; }; done
echo "$count scenarios"
exit "$status"
