#!/usr/bin/env bash
# Offline tests for deploy.sh, validate.sh, validate-components.sh and the component checks. A fake oc imitates OLM and Argo CD.
# Usage: bash deployment/scripts/test-components.sh [<scenario>...]
# Side effects: temporary files only, removed on exit. Never contacts a cluster or GitHub. Exit codes: 0 passed, 1 failed.
# The simulation encodes our reading of the products. Only a live run can confirm their real behavior.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." >/dev/null && pwd -P)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/rhai-components-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# ---- Clients. These come first on PATH, so the real oc and git are never used. ----

mkdir -p "$tmp/bin"
for tool in bash cat cut dirname grep jq mktemp rm sleep tr; do ln -s "$(type -P "$tool")" "$tmp/bin/$tool"; done
printf '#!/bin/bash\nexec %q --disable-gems "$@"\n' "$(type -P ruby)" >"$tmp/bin/ruby"
# The published commit is 7, repeated. Files named in "unpublished" differ from it.
cat >"$tmp/bin/git" <<'GIT'
#!/bin/bash
[[ $1 != -C ]] || shift 2
case "$1" in
    ls-remote) [[ ! -e $FIXTURE/no-github ]] || exit 128; printf '%040d\trefs/heads/main\n' 7 ;;
    cat-file) if [[ $3 == *:* ]]; then [[ ! -e $FIXTURE/new-component ]]; else [[ ! -e $FIXTURE/not-fetched ]]; fi ;;
    diff) [[ ! -e $FIXTURE/unpublished ]] ;;
    *) echo "git $*" >>"$FIXTURE/violations"; exit 99 ;;
esac
GIT
cat >"$tmp/oc.rb" <<'RUBY'
require "json"
require "yaml"
FIX = ENV.fetch("FIXTURE")
REPO = "#{FIX}/repo"
args = ARGV.reject { |a| a.start_with?("--request-timeout") }
File.open("#{FIX}/calls", "a") { |f| f.puts args.join(" ") }
S = JSON.parse(File.read("#{FIX}/state.json"))
R = S["resources"]
APIS = { "kueue-operator" => %w[kueues.kueue.openshift.io],
         "rhcl-operator" => %w[kuadrants kuadrantcontrolplanes authpolicies ratelimitpolicies tokenratelimitpolicies].map { |n| "#{n}.kuadrant.io" },
         "cluster-observability-operator" => %w[monitoringstacks.monitoring.rhobs thanosqueriers.monitoring.rhobs perses.perses.dev persesdashboards.perses.dev],
         "opentelemetry-product" => %w[opentelemetrycollectors.opentelemetry.io instrumentations.opentelemetry.io],
         "tempo-product" => %w[tempomonolithics.tempo.grafana.com],
         "rhods-operator" => %w[datascienceclusters.datasciencecluster.opendatahub.io dscinitializations.dscinitialization.opendatahub.io] }
def fault?(name) S["faults"].include?(name) end
def save() File.write("#{FIX}/state.json", JSON.generate(S)) end
def die(text) warn text; exit 1 end
def key(kind, ns, name) "#{kind}/#{ns}/#{name}" end
def merge(a, b) a.merge(b) { |_, x, y| x.is_a?(Hash) && y.is_a?(Hash) ? merge(x, y) : y } end
def flag(args, name) (i = args.index(name)) && args[i + 1] end
def put(kind, ns, name, body = {})
  R[key(kind, ns, name)] = merge({ "kind" => kind, "metadata" => { "namespace" => ns, "name" => name } }, body)
end
def rendered(dir)
  k = YAML.safe_load(File.read("#{dir}/kustomization.yaml"))
  labels = (k["labels"] || []).map { |l| l["pairs"] }.reduce({}, :merge)
  k["resources"].map do |file|
    r = YAML.safe_load(File.read("#{dir}/#{file}"))
    (r["metadata"]["labels"] ||= {}).merge!(labels) unless labels.empty?
    r
  end
end

# What Argo CD and OLM would do after each write.
def reconcile
  R.values.select { |r| r["kind"] == "Application" && r.dig("spec", "project") == "rhai-demo" }.each do |app|
    id = app["metadata"]["name"]
    if fault?("sync-error")
      app["status"] = { "sync" => { "status" => "OutOfSync" }, "conditions" => [{ "type" => "SyncError", "message" => "https://api.demo.invalid:6443" }] }
      next
    end
    rendered("#{REPO}/#{app["spec"]["source"]["path"]}").each do |want|
      meta = want["metadata"]
      group = want["apiVersion"].include?("/") ? want["apiVersion"].split("/")[0] : ""
      id_key = key(want["kind"], meta["namespace"], meta["name"])
      R[id_key] = merge(R[id_key] || {}, want)
      R[id_key]["metadata"]["annotations"] = { "argocd.argoproj.io/installation-id" => "rhai-demo",
        "argocd.argoproj.io/tracking-id" => "#{id}:#{group}/#{want["kind"]}:#{meta["namespace"]}/#{meta["name"]}" }
      olm(R[id_key]) if want["kind"] == "Subscription"
      if want["kind"] == "GatewayClass" && !fault?("no-istio")
        R[id_key]["status"] = { "conditions" => %w[Accepted ControllerInstalled CRDsReady].map { |t| { "type" => t, "status" => "True" } } }
      end
    end
    revision = app["spec"]["source"]["targetRevision"]
    revision = format("%040d", fault?("old-revision") ? 6 : 7) if revision == "refs/heads/main"
    pending = R.values.any? { |r| r["kind"] == "Subscription" && r.dig("metadata", "annotations", "argocd.argoproj.io/tracking-id").to_s.start_with?("#{id}:") && !r.dig("status", "installedCSV") }
    app["status"] = { "sync" => { "status" => "Synced", "revision" => revision }, "health" => { "status" => pending ? "Progressing" : "Healthy" } }
  end
end
def olm(sub)
  name, ns = sub["metadata"].values_at("name", "namespace")
  pin = sub["spec"]["startingCSV"]
  plan = "install-#{pin.tr(".", "-")}"
  return if sub.dig("status", "installedCSV") == pin
  if !R[key("InstallPlan", ns, plan)] && !fault?("no-plan")
    put("InstallPlan", ns, plan, "spec" => { "approved" => false, "clusterServiceVersionNames" => [pin] + (fault?("mixed-plan") ? ["other-operator.v1"] : []) })
  end
  return unless R.dig(key("InstallPlan", ns, plan), "spec", "approved")
  put("ClusterServiceVersion", ns, pin, "status" => { "phase" => fault?("csv-failed") ? "Failed" : "Succeeded" })
  sub["status"] = { "installedCSV" => pin }
  put("Deployment", ns, "#{name}-controller", "metadata" => { "labels" => { "olm.owner" => pin } }, "spec" => { "replicas" => 1 }, "status" => { "availableReplicas" => 1 })
  put("ConsolePlugin", nil, "kuadrant-console-plugin") if name == "rhcl-operator" && !fault?("no-plugin")
  APIS.fetch(name).each { |api| put("CustomResourceDefinition", nil, api, "status" => { "conditions" => [{ "type" => "Established", "status" => "True" }] }) } unless fault?("no-api")
end

case args.first
when "whoami"
  puts(args[1] == "--show-server" ? S["server"] : "demo-operator")
when "kustomize"
  rendered(args[1]).each { |r| puts YAML.dump(r) }
when "get"
  die "Error from server (Forbidden): denied at https://api.demo.invalid:6443" if fault?("forbidden")
  kinds = args[1].split(",").map { |k| k.split(".").first }
  ns = flag(args, "-n")
  if args[2] && !args[2].start_with?("-")
    found = R[key(kinds[0], ns, args[2])]
    puts JSON.generate(found) if found
  else
    puts JSON.generate("items" => R.values.select { |r| kinds.include?(r["kind"]) && (ns.nil? || r["metadata"]["namespace"] == ns) })
  end
when "apply"
  File.write("#{FIX}/violations", "apply #{args}\n", mode: "a") unless args.include?("--server-side") && args.include?("--field-manager=rhai-demo") && !args.join.include?("force")
  die "Apply failed with 1 conflict: at https://api.demo.invalid:6443" if fault?("conflict")
  STDIN.read.each_line do |line|
    want = JSON.parse(line)
    File.write("#{FIX}/violations", "applied a #{want["kind"]}\n", mode: "a") unless want["kind"] == "Application"
    id = key(want["kind"], want["metadata"]["namespace"], want["metadata"]["name"])
    R[id] = merge(R[id] || {}, want)
  end
  reconcile
  save
when "annotate"
  File.write("#{FIX}/violations", "annotate #{args}\n", mode: "a") unless args[1] == "application.argoproj.io" && args.include?("argocd.argoproj.io/refresh=normal")
when "patch"
  if args[1] == "consoles.operator.openshift.io"
    die "Forbidden: https://api.demo.invalid:6443" if fault?("console-forbidden")
    op = JSON.parse(flag(args, "-p"))
    File.write("#{FIX}/violations", "console patch #{op}\n", mode: "a") unless op.map { |o| o.values_at("op", "path", "value") } == [["add", "/spec/plugins/-", "kuadrant-console-plugin"]]
    R["Console//cluster"]["spec"]["plugins"] << op[0]["value"]
    save
    exit
  end
  File.write("#{FIX}/violations", "patch #{args}\n", mode: "a") unless args[1] == "installplan"
  id = key("InstallPlan", flag(args, "-n"), args[2])
  R[id] = merge(R.fetch(id), JSON.parse(flag(args, "-p")))
  reconcile
  save
else
  File.write("#{FIX}/violations", "unexpected: #{args}\n", mode: "a")
  exit 99
end
RUBY
printf '#!/bin/bash\nexec %q --disable-gems %q "$@"\n' "$(type -P ruby)" "$tmp/oc.rb" >"$tmp/bin/oc"
chmod +x "$tmp"/bin/{ruby,git,oc}

# One prepared checkout and cluster, copied for each scenario.
base="$tmp/base"
mkdir -p "$base/repo/deployment/scripts" "$base/repo/gitops" "$base/private"
cp -R "$root/gitops/bootstrap" "$root/gitops/applications" "$root/gitops/01-enterprise-ai-platform" "$base/repo/gitops/"
cp "$root/versions.yaml" "$root/deploy.sh" "$root/validate.sh" "$base/repo/"
cp "$root"/deployment/scripts/{lib,components,validate-components}.sh "$base/repo/deployment/scripts/"
printf 'RHOAI_EXPECTED_API_SERVER=https://api.demo.invalid:6443\nRHOAI_EXPECTED_USER=demo-operator\n' >"$base/repo/.env"
printf '#!/bin/bash\nexit "$(cat "$FIXTURE/bootstrap")"\n' >"$base/repo/gitops/bootstrap/validate.sh"
echo 0 >"$base/bootstrap"
: >"$base/calls"
jq -n '{server: "https://api.demo.invalid:6443", faults: [], resources: ([
    ("cert-manager", "cert-manager-webhook", "cert-manager-cainjector" | {kind: "Deployment", metadata: {namespace: "cert-manager", name: .}, status: {availableReplicas: 1}}),
    {kind: "Console", metadata: {name: "cluster"}, spec: {plugins: ["monitoring-plugin", "gitops-plugin"]}},
    {kind: "StorageClass", provisioner: "ebs.csi.aws.com", metadata: {name: "gp3-csi", annotations: {"storageclass.kubernetes.io/is-default-class": "true"}}}
    ] | map({key: "\(.kind)/\(.metadata.namespace // "")/\(.metadata.name)", value: .}) | from_entries)}' >"$base/state.json"

# ---- Runner ----

KUEUE=kueue-operator.v1.5.1 RHCL=rhcl-operator.v1.5.3 RHOAI=rhods-operator.3.6.0
COO=cluster-observability-operator.v1.5.8 OTEL=opentelemetry-operator.v0.158.0-202612181007 TEMPO=tempo-operator.v0.22.0-7
DEPLOY="deploy.sh --component platform-kueue"
APPROVE="$DEPLOY --approve-install-plan $KUEUE"
CHECK=deployment/scripts/validate-components.sh

names=""
# scenario <function>: run one flow in its own copy, ten at a time.
scenario() {
    names="$names $1"
    { ( dir="$tmp/$1" errors=""
        cp -R "$base" "$dir"
        "$1"
        if grep -q 'demo\.invalid' "$dir"/out*; then errors="$errors
    printed a private value"; fi
        if [[ -s $dir/violations ]]; then errors="$errors
    $(cat "$dir/violations")"; fi
        if [[ -n $(ls -A "$dir/private") ]]; then errors="$errors
    left temporary files"; fi
        if [[ -n $errors ]]; then { echo "FAIL $1$errors"; sed 's/^/    | /' "$dir/out"; } >"$dir/result"; else echo "ok   $1" >"$dir/result"; fi
    ) || echo "FAIL $1 stopped" >"$tmp/$1/result"; } &
    while (($(jobs -rp | grep -c .) >= 10)); do sleep 0.1; done
}

# expect <exit code> "<script> <arguments>" <text>... A leading ! means the text must be absent.
expect() {
    local want=$1 command=$2 code=0 text
    shift 2
    # shellcheck disable=SC2086
    env -i PATH="$tmp/bin:/bin" TMPDIR="$dir/private" FIXTURE="$dir" BOOTSTRAP_POLL_SECONDS=0.1 BOOTSTRAP_WAIT_SECONDS="${limit:-60}" \
        bash "$dir/repo/"$command >"$dir/out" 2>&1 || code=$?
    cat "$dir/out" >>"$dir/out-all"
    [[ $code == "$want" ]] || errors="$errors
    $command: exit $code, expected $want"
    for text; do
        case "$text" in
            !*) if grep -qF -- "${text#!}" "$dir/out"; then errors="$errors
    $command: unexpected: ${text#!}"; fi ;;
            *) grep -qF -- "$text" "$dir/out" || errors="$errors
    $command: missing: $text" ;;
        esac
    done
}
state() { jq "$1" "$dir/state.json" >"$dir/state.new" && mv "$dir/state.new" "$dir/state.json"; }
fault() { state ".faults = [\"$1\"]"; }
mark() { : >"$dir/calls"; }
unchanged() { if grep -qE '^(apply|patch|annotate|delete)' "$dir/calls"; then errors="$errors
    wrote to the cluster: $(grep -E '^(apply|patch|annotate|delete)' "$dir/calls" | head -1)"; fi; }
# edit <file> <text> <replacement>: change the first match in this checkout.
edit() { ruby -E UTF-8 -e 's = File.read(ARGV[0]); s.sub!(ARGV[1]) { ARGV[2] } or abort "no match"; File.write(ARGV[0], s)' "$dir/repo/$1" "$2" "$3" || errors="$errors
    could not edit $1"; }
P=gitops/01-enterprise-ai-platform
K=$P/infrastructure/compute/kueue
APP='.resources["Application/openshift-gitops/platform-kueue"]'
SUB='.resources["Subscription/openshift-kueue-operator/kueue-operator"]'

# ---- Deploy ----

fresh() {
    expect 0 "$DEPLOY --plan" "Would register Application platform-kueue" "platform-kueue installs $KUEUE" "cert-manager, its webhook"; unchanged
    expect 2 "$DEPLOY" "waits for approval to install $KUEUE" "--approve-install-plan $KUEUE" "!Approved"
    if grep -q '^patch' "$dir/calls"; then errors="$errors
    approved without permission"; fi
    expect 0 "$APPROVE" "Approved InstallPlan" "Synced and Healthy at 000000000000" "$KUEUE is installed and available" "The API kueues.kueue.openshift.io is served"
}
rerun() {
    expect 0 "$APPROVE"; cp "$dir/state.json" "$dir/first"
    expect 0 "$DEPLOY" "!Approved" "!PENDING"
    cmp -s "$dir/first" "$dir/state.json" || errors="$errors
    a rerun changed the cluster"
    mark; expect 0 "$DEPLOY --plan" "Unchanged: Application platform-kueue" "!Would"; unchanged
}
all_three() {
    expect 0 "deploy.sh --component platform-rhoai-operator --component platform-maas-operators --component platform-kueue --approve-install-plan $KUEUE --approve-install-plan $RHCL --approve-install-plan $RHOAI" \
        "$KUEUE is installed" "$RHCL is installed" "$RHOAI is installed" "One default storage class" "OpenShift has installed Istio" "The API kuadrants.kuadrant.io is served"
    expect 0 "validate.sh --component platform-kueue --component platform-maas-operators --component platform-rhoai-operator" "$RHCL is installed" "$RHOAI is installed"
}
no_istio() {
    fault no-istio
    limit=8 expect 2 "deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "openshift-default is not ready (Accepted, ControllerInstalled, CRDsReady)" "Stopped at platform-maas-operators"
}
foreign_class() {
    state '.resources["GatewayClass//openshift-default"] = {kind: "GatewayClass", metadata: {name: "openshift-default"}}'
    expect 1 "deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "GatewayClass openshift-default exists, but platform-maas-operators did not create it"; unchanged
}
plugins() { jq -e --argjson want "$1" '.resources["Console//cluster"].spec.plugins == $want' "$dir/state.json" >/dev/null || errors="$errors
    wrong console plugins"; }
console_plugin() { # Appended once, after the entries of other Operators.
    local maas="deploy.sh --component platform-maas-operators" all='["monitoring-plugin", "gitops-plugin", "kuadrant-console-plugin"]'
    expect 0 "$maas --plan" "Would enable the console plugin kuadrant-console-plugin"; unchanged
    expect 0 "$maas --approve-install-plan $RHCL" "The console plugin kuadrant-console-plugin is enabled"; plugins "$all"
    expect 0 "$maas"; plugins "$all"; expect 0 "$maas --plan" "!Would"
    state '.resources["Console//cluster"].spec.plugins = ["monitoring-plugin", "gitops-plugin"]'; mark
    expect 1 "validate.sh --component platform-maas-operators" "kuadrant-console-plugin is disabled"; unchanged
    expect 0 "$maas"; plugins "$all"
}
console_forbidden() { fault console-forbidden; expect 1 "deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "could not be enabled" "platform-maas-operators could not be configured"; }
console_missing() { fault no-plugin; limit=8 expect 1 "deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "did not provide the console plugin"; }
observability() { # Three Operators in one component. Two of them name their builds differently from their package.
    local obs="deploy.sh --component platform-observability-operators"
    expect 0 "$obs --plan" "installs $COO" "installs $OTEL" "installs $TEMPO"; unchanged
    expect 2 "$obs --approve-install-plan $COO --approve-install-plan $TEMPO" "$COO" "waits for approval to install $OTEL"
    expect 0 "$obs --approve-install-plan $OTEL --approve-install-plan $TEMPO" "$COO is installed and available" "$OTEL is installed and available" "$TEMPO is installed and available" \
        "The API perses.perses.dev is served" "The API tempomonolithics.tempo.grafana.com is served"
    state '.resources["InstallPlan/openshift-opentelemetry-operator/later"] = {kind: "InstallPlan", metadata: {namespace: "openshift-opentelemetry-operator", name: "later"}, spec: {approved: false, clusterServiceVersionNames: ["opentelemetry-operator.v0.159.0-1"]}}'
    expect 0 "validate.sh --component platform-observability-operators" "Update available and not approved: opentelemetry-operator.v0.159.0-1"
}
one_approval() { # Approving one build must not approve another.
    expect 2 "deploy.sh --component platform-kueue --component platform-maas-operators --approve-install-plan $KUEUE" "$KUEUE is installed" "waits for approval to install $RHCL"
}
dependency() { # Kueue stands in for a component that requires the OpenShift AI Operator.
    edit "$K/component.yaml" "requires: []" "requires: [platform-rhoai-operator]"
    expect 2 "$DEPLOY --approve-install-plan $KUEUE" "waits for approval to install $RHOAI" "!Approved"
    jq -e "$APP == null" "$dir/state.json" >/dev/null || errors="$errors
    started a component before its dependency"
    expect 0 "$DEPLOY --approve-install-plan $KUEUE --approve-install-plan $RHOAI" "$RHOAI is installed" "$KUEUE is installed"
}
dependency_fails() {
    edit "$K/component.yaml" "requires: []" "requires: [platform-rhoai-operator]"; fault csv-failed
    expect 1 "$DEPLOY --approve-install-plan $KUEUE --approve-install-plan $RHOAI" "$RHOAI failed to install"
    jq -e "$APP == null" "$dir/state.json" >/dev/null || errors="$errors
    started a component after its dependency failed"
}
interrupted() { # The Application was registered, and the run stopped before approval.
    expect 2 "$DEPLOY"; expect 0 "$APPROVE" "$KUEUE is installed"
}
pinned() {
    local sha; sha=$(printf 'a%.0s' {1..40})
    expect 0 "$APPROVE --revision $sha" "Synced and Healthy at aaaaaaaaaaaa"
    expect 0 "validate.sh --component platform-kueue" "Healthy at aaaaaaaaaaaa"
    expect 0 "$DEPLOY --plan" "Would update Application platform-kueue"
}
upgrade() {
    expect 0 "$APPROVE"; edit "$K/manifests/subscription.yaml" "$KUEUE" kueue-operator.v1.5.9
    expect 1 "$APPROVE" "No selected component pins $KUEUE"
    expect 1 "validate.sh --component platform-kueue" "OLM reports $KUEUE"
    expect 0 "$DEPLOY --approve-install-plan kueue-operator.v1.5.9" "kueue-operator.v1.5.9 is installed"
}
update_available() {
    expect 0 "$APPROVE"
    state '.resources["InstallPlan/openshift-kueue-operator/later"] = {kind: "InstallPlan", metadata: {namespace: "openshift-kueue-operator", name: "later"}, spec: {approved: false, clusterServiceVersionNames: ["kueue-operator.v1.5.2"]}}'
    expect 0 "$DEPLOY" "Update available and not approved: kueue-operator.v1.5.2" "!Approved"
}
bootstrap_failed() { echo 1 >"$dir/bootstrap"; expect 1 "$APPROVE" "OpenShift GitOps does not pass validation"; unchanged; }
bootstrap_pending() { echo 2 >"$dir/bootstrap"; expect 2 "$APPROVE" "OpenShift GitOps is not ready"; unchanged; }
no_cert_manager() { state 'del(.resources["Deployment/cert-manager/cert-manager-webhook"])'; expect 1 "$APPROVE" "Only 2 of 3 cert-manager workloads"; unchanged; }
no_storage() { state 'del(.resources["StorageClass//gp3-csi"])'; expect 1 "deploy.sh --component platform-rhoai-operator" "found 0"; unchanged; }
open_data_hub() {
    state '.resources["Subscription/odh/odh"] = {kind: "Subscription", metadata: {namespace: "odh", name: "odh"}, spec: {name: "opendatahub-operator"}}'
    expect 1 "deploy.sh --component platform-rhoai-operator" "Open Data Hub is installed"; unchanged
}
unpublished() {
    touch "$dir/unpublished"; expect 0 "$DEPLOY --plan" "is not published as shown here"
    expect 1 "$APPROVE" "differs from commit 000000000000"; unchanged
}
never_committed() { touch "$dir/new-component"; expect 0 "$DEPLOY --plan" "is not published as shown here"; expect 1 "$APPROVE" "differs from commit"; unchanged; }
not_fetched() { touch "$dir/not-fetched"; expect 2 "$APPROVE" "does not have commit" "git fetch"; unchanged; }
no_github() { touch "$dir/no-github"; expect 2 "$APPROVE" "could not be read"; unchanged; }
foreign_application() {
    state "$APP = {kind: \"Application\", metadata: {namespace: \"openshift-gitops\", name: \"platform-kueue\"}, spec: {project: \"default\"}}"
    expect 1 "$APPROVE" "Another Application named platform-kueue exists"; unchanged
}
foreign_namespace() {
    state '.resources["Namespace//openshift-kueue-operator"] = {kind: "Namespace", metadata: {name: "openshift-kueue-operator"}}'
    expect 1 "$APPROVE" "Namespace openshift-kueue-operator exists, but platform-kueue did not create it"; unchanged
}
foreign_tracking() { # Another Argo CD can use the same Application name.
    expect 0 "$APPROVE"; state "$SUB.metadata.annotations[\"argocd.argoproj.io/installation-id\"] = \"other\""; mark
    expect 1 "$DEPLOY" "Subscription kueue-operator exists, but platform-kueue did not create it"; unchanged
}
installed_elsewhere() {
    state '.resources["Subscription/team/kueue"] = {kind: "Subscription", metadata: {namespace: "team", name: "kueue"}, spec: {name: "kueue-operator"}}'
    expect 1 "$APPROVE" "already installed through a Subscription in team"; unchanged
}
wrong_server() { state '.server = "https://other.invalid:6443"'; expect 1 "$APPROVE" "guard did not pass" "!other.invalid"; unchanged; }
unreadable() { fault forbidden; expect 1 "$APPROVE" "could not be read"; unchanged; }
conflict() { fault conflict; expect 1 "$APPROVE" "Another manager owns a field"; }
sync_error() { fault sync-error; limit=1 expect 1 "$APPROVE" "did not sync commit 000000000000: OutOfSync Unknown none SyncError"; }
old_revision() { fault old-revision; limit=1 expect 1 "$APPROVE" "did not sync commit"; }
mixed_plan() { fault mixed-plan; expect 1 "$APPROVE" "also changes other Operators" "!Approved"; }
csv_failed() { fault csv-failed; expect 1 "$APPROVE" "$KUEUE failed to install"; }
no_plan() { fault no-plan; limit=1 expect 1 "$APPROVE" "kueue-operator was not ready in time (installed build: none"; }
no_api() { fault no-api; limit=8 expect 2 "$APPROVE" "The API kueues.kueue.openshift.io is not served (absent)" "Stopped at platform-kueue"; }
arguments() {
    expect 1 deploy.sh "Usage:"; expect 1 "deploy.sh --component" "Usage:"; expect 1 "$APPROVE --plan" "Usage:"; expect 1 "$DEPLOY --force yes" "Usage:"
    expect 1 "$DEPLOY --revision main" "Usage:"; expect 1 "$DEPLOY --approve-install-plan $RHCL" "No selected component pins $RHCL"
    expect 1 "deploy.sh --component platform-none" "platform-none does not exist"
    expect 1 validate.sh "Usage:"; expect 1 "validate.sh --component platform-kueue --fix" "Usage:"; unchanged
}

# ---- Validate ----

validate_absent() { expect 1 "validate.sh --component platform-kueue" "Application platform-kueue is not registered"; unchanged; }
validate_waiting() { expect 2 "$DEPLOY"; mark; expect 2 "validate.sh --component platform-kueue --readiness" "is Synced and Progressing" "is not installed yet"; unchanged; }
validate_restarting() {
    expect 0 "$APPROVE"; state '.resources["Deployment/openshift-kueue-operator/kueue-operator-controller"].status = {}'
    expect 2 "validate.sh --component platform-kueue" "not available: kueue-operator-controller" "!FAIL"
}
validate_drift() { expect 0 "$APPROVE"; state "$APP.spec.syncPolicy.automated.prune = true"; expect 1 "validate.sh --component platform-kueue" "is not the one in Git"; expect 0 "$DEPLOY"; }
validate_branch() { expect 0 "$APPROVE"; state "$APP.spec.source.targetRevision = \"HEAD\""; expect 1 "validate.sh --component platform-kueue" "unapproved revision"; }
validate_degraded() { expect 0 "$APPROVE"; state "$APP.status.health.status = \"Degraded\""; expect 1 "validate.sh --component platform-kueue" "is Degraded"; }
validate_behind() { expect 0 "$APPROVE"; state "$APP.status.sync.revision = \"$(printf '%040d' 6)\""; expect 2 "validate.sh --component platform-kueue" "not yet at"; }
validate_unreadable() { expect 0 "$APPROVE"; fault forbidden; expect 2 "validate.sh --component platform-kueue" "could not be read"; }

# ---- Offline check ----

contract() { expect 0 "$CHECK" "Checked 4 components"; expect 0 "$CHECK platform-kueue" "platform-kueue	$K"; unchanged; }
contract_descriptor() { edit "$K/component.yaml" "requires" "needs"; expect 1 "$CHECK" "needs exactly a name and a list"; }
contract_missing() { edit "$K/component.yaml" "[]" "[platform-none]"; expect 1 "$CHECK" "requires platform-none, which does not exist"; }
contract_cycle() {
    edit "$K/component.yaml" "[]" "[platform-rhoai-operator]"; edit "$P/infrastructure/openshift-ai/operator/component.yaml" "[]" "[platform-kueue]"
    expect 1 "$CHECK" "Dependency cycle"
}
contract_duplicate() { edit "$P/governance/maas-operators/component.yaml" "platform-maas-operators" "platform-kueue"; expect 1 "$CHECK" "platform-kueue is defined twice"; }
contract_demo() {
    mkdir -p "$dir/repo/gitops/demos/x"; printf 'name: demo-x\nrequires: []\n' >"$dir/repo/gitops/demos/x/component.yaml"
    edit "$K/component.yaml" "[]" "[demo-x]"; expect 1 "$CHECK" "must not require the demo component demo-x"
}
contract_inventory() { edit "$P/ARCHITECTURE.md" '| `platform-kueue` |' '| `platform-queue` |'; expect 1 "$CHECK" "does not match the inventory"; }
contract_application() { edit gitops/applications/platform-kueue.yaml "prune: false" "prune: true"; expect 1 "$CHECK" "differs from the rules"; }
contract_path() { edit gitops/applications/platform-kueue.yaml "compute/kueue/manifests" "compute/kueue"; expect 1 "$CHECK" "must point to"; }
contract_orphan() { cp "$dir/repo/gitops/applications/platform-kueue.yaml" "$dir/repo/gitops/applications/old.yaml"; expect 1 "$CHECK" "old.yaml has no component"; }
contract_unused() { cp "$dir/repo/$K/manifests/namespace.yaml" "$dir/repo/$K/manifests/extra.yaml"; expect 1 "$CHECK" "does not use extra.yaml"; }
contract_owner() {
    cp "$dir/repo/$K/manifests/namespace.yaml" "$dir/repo/$P/governance/maas-operators/manifests/"
    edit "$P/governance/maas-operators/manifests/kustomization.yaml" "  - subscription.yaml" "  - subscription.yaml
  - namespace.yaml"
    expect 1 "$CHECK" "Namespace openshift-kueue-operator belongs to both"
}
contract_cluster_kind() { edit "$K/manifests/namespace.yaml" "kind: Namespace" "kind: ClusterThing"; expect 1 "$CHECK" "ClusterThing openshift-kueue-operator in platform-kueue needs a namespace"; }
contract_version() { edit "$K/manifests/subscription.yaml" "$KUEUE" kueue-operator.v1.6.0; expect 1 "$CHECK" "must use the target in versions.yaml"; expect 1 "$APPROVE" "not valid"; unchanged; }
contract_build_name() { # The build must belong to the package, even where the names differ.
    edit "$P/observability/operators/manifests/tempo-subscription.yaml" "$TEMPO" tempo-product.v0.22.0-7; expect 1 "$CHECK" "The Subscription for tempo-product must use"
}
contract_automatic() { edit "$K/manifests/subscription.yaml" "Manual" "Automatic"; expect 1 "$CHECK" "Manual approval"; }
contract_untargeted() { edit "$K/manifests/subscription.yaml" "  name: kueue-operator
  source" "  name: nfd
  source"; expect 1 "$CHECK" "nfd in platform-kueue has no approved target"; }
contract_readme() { edit "$K/README.md" "## Limitations" "## Notes"; expect 1 "$CHECK" "has no section Limitations"; }
contract_executable() { chmod -x "$dir/repo/$P/governance/maas-operators/configure.sh"; expect 1 "$CHECK" "configure.sh is not executable"; }
contract_script() { echo 'if' >>"$dir/repo/$K/preflight.sh"; expect 1 "$CHECK" "preflight.sh has a syntax error"; }

all="fresh rerun all_three no_istio foreign_class console_plugin console_forbidden console_missing contract_executable contract_build_name observability one_approval dependency dependency_fails interrupted pinned upgrade update_available bootstrap_failed bootstrap_pending
    no_cert_manager no_storage open_data_hub unpublished never_committed not_fetched no_github foreign_application foreign_namespace foreign_tracking installed_elsewhere
    wrong_server unreadable conflict sync_error old_revision mixed_plan csv_failed no_plan no_api arguments validate_absent validate_waiting
    validate_restarting validate_drift validate_branch validate_degraded validate_behind validate_unreadable contract contract_descriptor contract_missing
    contract_cycle contract_duplicate contract_demo contract_inventory contract_application contract_path contract_orphan contract_unused contract_owner
    contract_cluster_kind contract_version contract_automatic contract_untargeted contract_readme contract_script"
if (($#)); then all=$*; fi
for flow in $all; do scenario "$flow"; done
wait

status=0 count=0
for name in $names; do
    count=$((count + 1))
    cat "$tmp/$name/result" || status=1
    grep -q '^ok ' "$tmp/$name/result" || status=1
done
echo "$count scenarios"
exit "$status"
