#!/usr/bin/env bash
# Is this environment suitable? Run it before GitOps bootstrap and after every restart or rebuild. deploy.sh and bootstrap.sh call it.
# Each Operator’s own prerequisites are checked with the stage that installs it.
# Side effects: none on the cluster. Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../lib/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=../lib/platform/gpu.sh
source "$root/deployment/lib/platform/gpu.sh"
begin
if (($#)); then bad_usage; fi

environment=deployment/environments/rhdp-aws/environment.yaml
RERUN="Resolve access, then rerun."
WAIT="After a restart, allow a few minutes and rerun."
from() { ruby -ryaml -rjson -e 'puts JSON.generate(YAML.safe_load(File.read(ARGV[0])))' "$root/$1" | jq -er "$2"; }

echo "Environment preflight · RHDP on AWS"
# ---- Access ----
for tool in oc jq ruby curl git openssl; do
    command -v "$tool" >/dev/null 2>&1 || stop FAIL "$tool is not installed" "Install it, then rerun."
done
guard
report PASS "The login matches the server and user of this checkout"
[[ $(oc config view --minify -o json 2>/dev/null | jq -r '.clusters[0].cluster["insecure-skip-tls-verify"] // false') != true ]] ||
    report INFO "This login skips certificate verification of the API. ADR 0019 accepts that for the demo."
if [[ $(oc --request-timeout=15s auth can-i '*' '*' --all-namespaces 2>/dev/null) == yes ]]; then report PASS "The user is a cluster administrator"; else
    report FAIL "The user is no cluster administrator" "Log in as the administrator that RHDP supplied."; fi

# ---- Release, health and capacity ----
target=$(from "$environment" .cluster.openshiftVersion)
version=$(read_resource ClusterVersion.v1.config.openshift.io version | jq -r '.status.desired.version // "unknown"') || version=unreadable
if [[ $version == "$target".* ]]; then report PASS "OpenShift $version matches the expected release $target"; else
    report FAIL "OpenShift is $version, and environment.yaml expects $target" "Order the expected release, or ask the project owner to approve another one."; fi
check_ready "The cluster version" ClusterVersion.v1.config.openshift.io version "" Available
# These include the network, the ingress, storage and the API servers.
if bad=$(read_list ClusterOperator.v1.config.openshift.io | jq -r '[.items[] | select(any(.status.conditions[]?; (.type == "Available" and .status != "True")
    or ((.type == "Degraded" or .type == "Progressing") and .status == "True"))) | .metadata.name] | join(", ")'); then
    if [[ -z $bad ]]; then report PASS "All cluster Operators are available"; else report PENDING "Cluster Operators have not settled: $bad" "$WAIT Otherwise inspect: oc get clusteroperators"; fi
else report PENDING "The cluster Operators could not be read" "$RERUN"; fi
if found=$(read_list Node | jq -r '[.items[] | select(any(.status.conditions[]; .type == "Ready" and .status == "True") and (.spec.unschedulable | not))
        | .metadata.labels | {control: has("node-role.kubernetes.io/control-plane"), gpu: has("cluster-api/accelerator")}]
        | "\(map(select(.control)) | length) \(map(select((.control or .gpu) | not)) | length)"'); then
    wanted=$(from "$environment" '.cluster | "\(.controlPlaneNodes) \(.baseWorkers.count)"')
    if ((${found% *} >= ${wanted% *} && ${found#* } >= ${wanted#* })); then report PASS "${found% *} control-plane nodes and ${found#* } base workers are Ready"; else
        report PENDING "Ready are ${found% *} control-plane nodes and ${found#* } base workers, expected ${wanted% *} and ${wanted#* }" "$WAIT Otherwise raise it with RHDP."; fi
else report PENDING "The nodes could not be read" "$RERUN"; fi
zones=$(gpu_zones | paste -sd ' ' -) || zones=""
report INFO "Zones for a GPU worker: ${zones:-unknown}. Whether AWS has one there shows only when it starts"

# ---- Storage and catalogs ----
classes=$(read_list StorageClass.v1.storage.k8s.io | jq '[.items[] | select(.metadata.annotations["storageclass.kubernetes.io/is-default-class"] == "true")
    | select(.provisioner != "kubernetes.io/no-provisioner")] | length') || classes=unreadable
if [[ $classes == 1 ]]; then report PASS "One default storage class provisions volumes dynamically"; else
    report FAIL "Expected one default storage class with dynamic provisioning, found $classes" "Set one default first."; fi
for catalog in redhat-operators certified-operators; do
    state=$(read_resource CatalogSource.v1alpha1.operators.coreos.com "$catalog" openshift-marketplace | jq -r '.status.connectionState.lastObservedState // "missing"') || state=unreadable
    if [[ $state == READY ]]; then report PASS "The catalog $catalog is ready"; else report PENDING "The catalog $catalog is $state" "$WAIT Otherwise inspect: oc get pods -n openshift-marketplace"; fi
done

# A catalog can drop an old build. OLM then never offers it, and a deployment would wait in vain. The list is large, so this takes a few seconds.
# pinned_builds <pathspec>...: the builds that the Subscriptions in these files name.
pinned_builds() {
    git -C "$root" ls-files -z "$@" | (cd "$root" && xargs -0 ruby -ryaml -e 'ARGV.each { |f| YAML.load_stream(File.read(f)) { |r|
        puts r["spec"]["startingCSV"] if r.is_a?(Hash) && r["kind"] == "Subscription" && r["spec"]["startingCSV"] } }') | sort -u
}
pinned_builds 'deployment/bootstrap/*.yaml' 'gitops/platform/*.yaml' >"$work/pinned"
pinned_builds 'gitops/solutions/*.yaml' >"$work/pinned-solutions"
if { oc --request-timeout=60s get packagemanifests -n openshift-marketplace -o json 2>"$work/error" | jq -r '.items[].status.channels[].entries[]?.name' &&
    read_list ClusterServiceVersion.v1alpha1.operators.coreos.com | jq -r '.items[].metadata.name'; } | sort -u >"$work/offered" && [[ -s $work/pinned && -s $work/offered ]]; then
    gone=$(comm -23 "$work/pinned" "$work/offered" | paste -sd ' ' -)
    if [[ -z $gone ]]; then report PASS "The catalogs offer every Operator build that Git pins for the Platform, or it is installed"; else
        report FAIL "No catalog offers these builds: $gone" "The owner decides about another build (ADR 0015)."; fi
    # The Platform does not need them, so they never stop it. Without this line, the deployment of that solution would wait half an hour first.
    gone=$(comm -23 "$work/pinned-solutions" "$work/offered" | paste -sd ' ' -)
    [[ -z $gone ]] || report INFO "No catalog offers these builds of a solution: $gone. The owner decides about others before its deployment (ADR 0015)"
else report PENDING "The builds of the catalogs could not be read" "$RERUN"; fi

# ---- Existing installations that conflict. This project adopts nothing. ----
if conflicts=$(read_list Subscription.v1alpha1.operators.coreos.com | jq -r '[.items[] | select((.spec.name | IN("openshift-gitops-operator", "argocd-operator", "rhods-operator", "opendatahub-operator"))
        and (.metadata.labels["app.kubernetes.io/managed-by"] != "rhai-demo-bootstrap") and ((.metadata.annotations["argocd.argoproj.io/tracking-id"] // "") | startswith("platform-") | not))
        | "\(.spec.name) in \(.metadata.namespace)"] | join(", ")'); then
    if [[ -z $conflicts ]]; then report PASS "No other installation of Argo CD or OpenShift AI exists"; else
        report FAIL "This project did not install: $conflicts" "Identify its owner and agree a handoff first."; fi
else report PENDING "Existing Operators could not be read" "$RERUN"; fi
finish
