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
for tool in bash cat cut date dirname grep head jq mktemp openssl paste rm sed sleep tail tr; do ln -s "$(type -P "$tool")" "$tmp/bin/$tool"; done
printf '#!/bin/bash\nexec %q --disable-gems "$@"\n' "$(type -P ruby)" >"$tmp/bin/ruby"
# The published commit is 7, repeated. Files named in "unpublished" differ from it.
cat >"$tmp/bin/git" <<'GIT'
#!/bin/bash
[[ $1 != -C ]] || shift 2
case "$1" in
    ls-remote) [[ ! -e $FIXTURE/no-github ]] || exit 128; printf '%040d\trefs/heads/main\n' 7 ;;
    cat-file) if [[ $3 == *:*/application.yaml ]]; then [[ ! -e $FIXTURE/moved-application ]]; elif [[ $3 == *:* ]]; then [[ ! -e $FIXTURE/new-component ]]; else [[ ! -e $FIXTURE/not-fetched ]]; fi ;;
    diff) [[ ! -e $FIXTURE/unpublished ]] ;;
    merge-base) [[ $2 == --is-ancestor && $4 =~ ^0+7$ && ($3 == "$4" || $3 =~ ^a+$) && ! -e $FIXTURE/local-commit ]] ;;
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
# The Deployments of the real builds. Others get one with a made-up name.
WORKLOADS = { "cluster-observability-operator" => %w[obo-prometheus-operator obo-prometheus-operator-admission-webhook observability-operator perses-operator],
              "opentelemetry-product" => %w[opentelemetry-operator-controller-manager opentelemetry-operator-webhook], "tempo-product" => %w[tempo-operator-controller] }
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
  resources = k["resources"].flat_map do |file|
    next rendered("#{dir}/#{file}") if File.directory?("#{dir}/#{file}")
    r = YAML.safe_load(File.read("#{dir}/#{file}"))
    (r["metadata"]["labels"] ||= {}).merge!(labels) unless labels.empty?
    [r]
  end
  # Features change the resources of the base through partial resources.
  (k["components"] || []).each do |feature|
    YAML.safe_load(File.read("#{dir}/#{feature}/kustomization.yaml"))["patches"].each do |p|
      patch = YAML.safe_load(File.read("#{dir}/#{feature}/#{p["path"]}"))
      at = resources.index { |r| r["kind"] == patch["kind"] && r["metadata"]["name"] == patch["metadata"]["name"] } or abort "no target for #{feature}"
      resources[at] = merge(resources[at], patch)
    end
  end
  resources
end

# What Argo CD and OLM would do after each write.
def reconcile
  R.values.select { |r| r["kind"] == "Application" && r.dig("spec", "project") == "rhai-demo" }.each do |app|
    id = app["metadata"]["name"]
    if fault?("sync-error")
      app["status"] = { "sync" => { "status" => "OutOfSync" }, "conditions" => [{ "type" => "SyncError", "message" => "https://api.demo.invalid:6443" }] }
      next
    end
    revision = app["spec"]["source"]["targetRevision"]
    revision = format("%040d", fault?("old-revision") ? 6 : 7) if revision == "refs/heads/main"
    pending = -> { R.values.any? { |r| r["kind"] == "Subscription" && r.dig("metadata", "annotations", "argocd.argoproj.io/tracking-id").to_s.start_with?("#{id}:") && !r.dig("status", "installedCSV") } }
    wave = ->(r) { r.dig("metadata", "annotations", "argocd.argoproj.io/sync-wave").to_i }
    resources = rendered("#{REPO}/#{app["spec"]["source"]["path"]}").sort_by.with_index { |r, i| [wave.call(r), i] }
    # Argo CD starts a later wave only when the Operators of the first one are installed.
    waits = resources.any? do |want|
      break true if wave.call(want) > 0 && pending.call
      meta = want["metadata"]
      group = want["apiVersion"].include?("/") ? want["apiVersion"].split("/")[0] : ""
      id_key = key(want["kind"], meta["namespace"], meta["name"])
      R[id_key] = merge(R[id_key] || {}, want)
      R[id_key]["metadata"]["annotations"] = { "argocd.argoproj.io/installation-id" => "rhai-demo",
        "argocd.argoproj.io/tracking-id" => "#{fault?("copied-tracking") ? "other" : id}:#{group}/#{want["kind"]}:#{meta["namespace"]}/#{meta["name"]}" }
      olm(R[id_key]) if want["kind"] == "Subscription"
      if want["kind"] == "GatewayClass" && !fault?("no-istio")
        R[id_key]["status"] = { "conditions" => %w[Accepted ControllerInstalled CRDsReady].map { |t| { "type" => t, "status" => "True" } } }
      end
      ready = ->(type) { { "status" => { "conditions" => [{ "type" => type, "status" => "True" }] } } }
      if want["kind"] == "Kuadrant" # Its Operator creates Authorino, without TLS.
        R[id_key] = merge(R[id_key], ready.call("Ready"))
        put("Service", "kuadrant-system", "authorino-authorino-authorization") unless fault?("no-authorino")
        put("Authorino", "kuadrant-system", "authorino", ready.call("Ready")) unless R[key("Authorino", "kuadrant-system", "authorino")]
      elsif want["kind"] == "Gateway"
        R[id_key] = merge(R[id_key], ready.call("Programmed"))
        put("Service", meta["namespace"], "#{meta["name"]}-#{want["spec"]["gatewayClassName"]}", "spec" => { "type" => fault?("exposed") ? "LoadBalancer" : "ClusterIP" })
      end
      false
    end
    app["status"] = { "sync" => { "status" => waits ? "OutOfSync" : "Synced", "revision" => revision }, "health" => { "status" => pending.call ? "Progressing" : "Healthy" },
                      "operationState" => { "phase" => waits ? "Running" : "Succeeded", "operation" => { "sync" => { "revision" => revision } } } }
    app["status"]["conditions"] = [{ "type" => "InvalidSpecError", "message" => "https://api.demo.invalid:6443" }] if fault?("synced-error")
  end
end
def olm(sub)
  name, ns = sub["metadata"].values_at("name", "namespace")
  pin = sub["spec"]["startingCSV"]
  plan = "install-#{pin.tr(".", "-")}"
  return if sub.dig("status", "installedCSV") == pin
  sub["metadata"]["uid"] ||= "uid-#{name}"
  if !R[key("InstallPlan", ns, plan)] && !fault?("no-plan")
    put("InstallPlan", ns, plan, "metadata" => { "uid" => "uid-#{plan}", "resourceVersion" => "1", "ownerReferences" => [{ "kind" => "Subscription", "name" => name, "uid" => "uid-#{name}" }] },
        "spec" => { "approval" => "Manual", "approved" => false, "clusterServiceVersionNames" => [pin] + (fault?("mixed-plan") ? ["other-operator.v1"] : []) },
        "status" => { "phase" => "RequiresApproval" })
    sub["status"] = (sub["status"] || {}).merge("installPlanRef" => { "name" => plan, "namespace" => ns, "uid" => "uid-#{plan}" })
  end
  return unless R.dig(key("InstallPlan", ns, plan), "spec", "approved")
  R[key("InstallPlan", ns, plan)]["status"] = { "phase" => "Complete" }
  workloads = WORKLOADS.fetch(name, ["#{name}-controller"])
  put("ClusterServiceVersion", ns, pin, "spec" => { "install" => { "spec" => { "deployments" => workloads.map { |w| { "name" => w } } } } },
      "status" => { "phase" => fault?("csv-failed") ? "Failed" : "Succeeded" })
  sub["status"]["installedCSV"] = pin
  workloads.each { |w| put("Deployment", ns, w, "metadata" => { "labels" => { "olm.owner" => pin } }, "spec" => { "replicas" => 1 }, "status" => { "availableReplicas" => 1, "updatedReplicas" => 1 }) }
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
    # These appear after the first checks, when deploy.sh reads the InstallPlan to approve it.
    if kinds[0] == "InstallPlan" && (late = S["faults"].find { |f| f.start_with?("late-") })
      if late == "late-owner"
        R["OperatorGroup/openshift-kueue-operator/openshift-kueue-operator"]["metadata"]["annotations"]["argocd.argoproj.io/tracking-id"] = "other:operators.coreos.com/OperatorGroup:x/x"
      else
        R["Application/openshift-gitops/platform-kueue"]["status"]["conditions"] = [{ "type" => late.delete_prefix("late-"), "message" => "https://api.demo.invalid:6443" }]
      end
      save
    end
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
    File.write("#{FIX}/violations", "applied a #{want["kind"]}\n", mode: "a") unless want["kind"] == "Application" || (want["kind"] == "MachineSet" && want["spec"]["replicas"] == 0)
    id = key(want["kind"], want["metadata"]["namespace"], want["metadata"]["name"])
    R[id] = merge(R[id] || {}, want)
  end
  reconcile
  save
when "scale" # Machines and their nodes follow at once. A pod that holds a GPU goes with its model.
  want = args.find { |a| a.start_with?("--replicas=") }.split("=")[1].to_i
  set = R.fetch(key("MachineSet", flag(args, "-n"), args[2]))
  set["spec"]["replicas"] = want
  set["status"] = { "replicas" => want, "readyReplicas" => want }
  R.delete("Node//gpu")
  put("Node", nil, "gpu", "metadata" => { "labels" => { "cluster-api/accelerator" => "x" } }, "status" => { "allocatable" => { "nvidia.com/gpu" => "1" }, "conditions" => [{ "type" => "Ready", "status" => "True" }] }) if want > 0
  save
when "create" # The credentials of a database, once.
  want = JSON.parse(STDIN.read)
  File.write("#{FIX}/violations", "created a #{want["kind"]}\n", mode: "a") unless want["kind"] == "Secret"
  id = key(want["kind"], want["metadata"]["namespace"], want["metadata"]["name"])
  die "AlreadyExists" if R[id]
  R[id] = want
  save
when "label"
  File.write("#{FIX}/violations", "label #{args}\n", mode: "a") unless args[1] == "llminferenceservices.serving.kserve.io"
  model = R.fetch(key("LLMInferenceService", flag(args, "-n"), args[2]))
  (model["metadata"]["labels"] ||= {}).merge!(args.select { |a| a.start_with?("modelregistry.") }.map { |a| a.split("=") }.to_h)
  save
when "annotate"
  if args[1] == "service"
    put("Secret", flag(args, "-n"), args.find { |a| a.include?("serving-cert-secret-name=") }.split("=")[1])
    save
    exit
  elsif args[1] == "llminferenceservices.serving.kserve.io"
    model = R.fetch(key("LLMInferenceService", flag(args, "-n"), args[2]))
    stopped = args.include?("serving.kserve.io/stop=true")
    File.write("#{FIX}/violations", "annotate #{args}\n", mode: "a") unless stopped || args.include?("serving.kserve.io/stop-")
    if stopped then model["metadata"]["annotations"]["serving.kserve.io/stop"] = "true"; R.delete("Pod/private-models/model")
    else model["metadata"]["annotations"].delete("serving.kserve.io/stop") end
    save
    exit
  end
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
  if args[1] == "authorinos.operator.authorino.kuadrant.io"
    id = key("Authorino", flag(args, "-n"), args[2])
    R[id] = merge(R.fetch(id), JSON.parse(flag(args, "-p")))
    save
    exit
  end
  File.write("#{FIX}/violations", "patch #{args}\n", mode: "a") unless args[1] == "installplan"
  id = key("InstallPlan", flag(args, "-n"), args[2])
  change = JSON.parse(flag(args, "-p"))
  if fault?("plan-changed") # OLM updates the plan between our read and our write, once.
    S["faults"].delete("plan-changed")
    R[id]["metadata"]["resourceVersion"] = "2"
    save
  end
  sent = change.dig("metadata", "resourceVersion")
  die "Operation cannot be fulfilled: the object has been modified" if sent && sent != R[id]["metadata"]["resourceVersion"]
  R[id] = merge(R.fetch(id), change)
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
cp -R "$root/gitops/bootstrap" "$root/gitops/01-enterprise-ai-platform" "$base/repo/gitops/"
# The scenarios need these components only. The quick check covers all of them, and fewer renders keep each simulated run short.
while IFS= read -r file; do
    id=$(sed -n 's/^name: //p' "$file")
    [[ " platform-kueue platform-maas-operators platform-rhoai-operator platform-observability-operators platform-gpu-workers " != *" $id "* ]] || continue
    rm -rf "$file" "${file%/*}/application.yaml" "${file%/*}/manifests"
done < <(find "$base/repo/gitops" -name component.yaml)
cp "$root/versions.yaml" "$base/repo/"
cp "$root"/deployment/scripts/{lib,operations,components,deploy,validate,validate-components,gpu,gpu-workers,registry}.sh "$base/repo/deployment/scripts/"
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
DEPLOY="deployment/scripts/deploy.sh --component platform-kueue"
VALIDATE="deployment/scripts/validate.sh --component platform-kueue"
APPROVE="$DEPLOY --approve-install-plan $KUEUE"
CHECK=deployment/scripts/validate-components.sh
COMPONENTS=$(find "$base/repo/gitops" -name component.yaml | grep -c .)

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
unchanged() { if grep -qE '^(apply|patch|annotate|label|delete)' "$dir/calls"; then errors="$errors
    wrote to the cluster: $(grep -E '^(apply|patch|annotate|label|delete)' "$dir/calls" | head -1)"; fi; }
# edit <file> <text> <replacement>: change the first match in this checkout.
edit() { ruby -E UTF-8 -e 's = File.read(ARGV[0]); s.sub!(ARGV[1]) { ARGV[2] } or abort "no match"; File.write(ARGV[0], s)' "$dir/repo/$1" "$2" "$3" || errors="$errors
    could not edit $1"; }
P=gitops/01-enterprise-ai-platform
K=$P/infrastructure/compute/kueue
APP='.resources["Application/openshift-gitops/platform-kueue"]'
SUB='.resources["Subscription/openshift-kueue-operator/kueue-operator"]'
PLAN='.resources["InstallPlan/openshift-kueue-operator/install-kueue-operator-v1-5-1"]'
CONTROLLER='.resources["Deployment/openshift-kueue-operator/kueue-operator-controller"]'
save() { cp "$dir/state.json" "$dir/saved"; }
restore() { cp "$dir/saved" "$dir/state.json"; }
is() { jq -e "$1" "$dir/state.json" >/dev/null || errors="$errors
    expected $1"; }

# needs <component directory> <its key> <required ID> <its key>: add a dependency to the component and to the protected graph.
needs() { edit "$1/component.yaml" "requires: []" "requires: [$3]"; edit "$P/ARCHITECTURE.md" "    RHOAI --> CORE" "    RHOAI --> CORE
    $4 --> $2"; }
# borrow <component directory> <file>...: add parts of a component that the fixture leaves out.
borrow() { local at=$1 file; shift; for file; do mkdir -p "$dir/repo/$at/$(dirname "$file")"; cp "$root/$at/$file" "$dir/repo/$at/$file"; done; }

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
    expect 0 "deployment/scripts/deploy.sh --component platform-rhoai-operator --component platform-maas-operators --component platform-kueue --approve-install-plan $KUEUE --approve-install-plan $RHCL --approve-install-plan $RHOAI" \
        "$KUEUE is installed" "$RHCL is installed" "$RHOAI is installed" "One default storage class" "OpenShift has installed Istio" "The API kuadrants.kuadrant.io is served"
    expect 0 "deployment/scripts/validate.sh --component platform-kueue --component platform-maas-operators --component platform-rhoai-operator" "$RHCL is installed" "$RHOAI is installed"
}
no_istio() {
    fault no-istio
    limit=25 expect 2 "deployment/scripts/deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "openshift-default is not ready (Accepted, ControllerInstalled, CRDsReady)" "Stopped at platform-maas-operators"
}
foreign_class() {
    state '.resources["GatewayClass//openshift-default"] = {kind: "GatewayClass", metadata: {name: "openshift-default"}}'
    expect 1 "deployment/scripts/deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "GatewayClass openshift-default exists, but platform-maas-operators did not create it"; unchanged
}
plugins() { jq -e --argjson want "$1" '.resources["Console//cluster"].spec.plugins == $want' "$dir/state.json" >/dev/null || errors="$errors
    wrong console plugins"; }
console_plugin() { # Appended once, after the entries of other Operators.
    local maas="deployment/scripts/deploy.sh --component platform-maas-operators" all='["monitoring-plugin", "gitops-plugin", "kuadrant-console-plugin"]'
    expect 0 "$maas --plan" "Would enable the console plugin kuadrant-console-plugin"; unchanged
    expect 0 "$maas --approve-install-plan $RHCL" "The console plugin kuadrant-console-plugin is enabled"; plugins "$all"
    expect 0 "$maas"; plugins "$all"; expect 0 "$maas --plan" "!Would"
    state '.resources["Console//cluster"].spec.plugins = ["monitoring-plugin", "gitops-plugin"]'; mark
    expect 1 "deployment/scripts/validate.sh --component platform-maas-operators" "kuadrant-console-plugin is disabled"; unchanged
    expect 0 "$maas"; plugins "$all"
}
console_forbidden() { fault console-forbidden; expect 1 "deployment/scripts/deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "could not be enabled" "platform-maas-operators could not be configured"; }
console_missing() { fault no-plugin; limit=25 expect 1 "deployment/scripts/deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "did not provide the console plugin"; }
observability() { # Three Operators in one component. Two of them name their builds differently from their package.
    local obs="deployment/scripts/deploy.sh --component platform-observability-operators"
    expect 0 "$obs --plan" "installs $COO" "installs $OTEL" "installs $TEMPO"; unchanged
    expect 2 "$obs --approve-install-plan $COO --approve-install-plan $TEMPO" "$COO" "waits for approval to install $OTEL"
    expect 0 "$obs --approve-install-plan $OTEL --approve-install-plan $TEMPO" "$COO is installed and available" "$OTEL is installed and available" "$TEMPO is installed and available" \
        "The API perses.perses.dev is served" "The API tempomonolithics.tempo.grafana.com is served"
    state '.resources["InstallPlan/openshift-opentelemetry-operator/later"] = {kind: "InstallPlan", metadata: {namespace: "openshift-opentelemetry-operator", name: "later"}, spec: {approved: false, clusterServiceVersionNames: ["opentelemetry-operator.v0.159.0-1"]}}'
    expect 0 "deployment/scripts/validate.sh --component platform-observability-operators" "Update available and not approved: opentelemetry-operator.v0.159.0-1"
}
one_approval() { # Approving one build must not approve another.
    expect 2 "deployment/scripts/deploy.sh --component platform-kueue --component platform-maas-operators --approve-install-plan $KUEUE" "$KUEUE is installed" "waits for approval to install $RHCL"
}
dependency() { # Kueue stands in for a component that requires the OpenShift AI Operator.
    needs "$K" KUEUE platform-rhoai-operator RHOAI
    expect 2 "$DEPLOY --approve-install-plan $KUEUE" "waits for approval to install $RHOAI" "!Approved"
    jq -e "$APP == null" "$dir/state.json" >/dev/null || errors="$errors
    started a component before its dependency"
    expect 0 "$DEPLOY --approve-install-plan $KUEUE --approve-install-plan $RHOAI" "$RHOAI is installed" "$KUEUE is installed"
}
dependency_fails() {
    needs "$K" KUEUE platform-rhoai-operator RHOAI; fault csv-failed
    expect 1 "$DEPLOY --approve-install-plan $KUEUE --approve-install-plan $RHOAI" "$RHOAI failed to install"
    jq -e "$APP == null" "$dir/state.json" >/dev/null || errors="$errors
    started a component after its dependency failed"
}
interrupted() { # The Application was registered, and the run stopped before approval.
    expect 2 "$DEPLOY"; expect 0 "$APPROVE" "$KUEUE is installed"
}
pinned() { # A commit that cannot be verified against the published main is refused, also by a plan.
    local sha at; sha=$(printf 'a%.0s' {1..40})
    for at in "$APPROVE" "$DEPLOY --plan"; do
        touch "$dir/local-commit"; expect 1 "$at --revision $sha" "Commit aaaaaaaaaaaa is not on the published main"; unchanged; rm "$dir/local-commit"
        touch "$dir/not-fetched"; expect 2 "$at --revision $sha" "This checkout does not have commit aaaaaaaaaaaa"; unchanged; rm "$dir/not-fetched"
        touch "$dir/no-github"; expect 2 "$at --revision $sha" "published revision of main could not be read"; unchanged; rm "$dir/no-github"
    done
    expect 0 "$APPROVE --revision $sha" "Synced and Healthy at aaaaaaaaaaaa"
    expect 0 "deployment/scripts/validate.sh --component platform-kueue" "Healthy at aaaaaaaaaaaa"
    expect 0 "$DEPLOY --plan" "Would update Application platform-kueue"
}
upgrade() {
    expect 0 "$APPROVE"; edit "$K/manifests/subscription.yaml" "$KUEUE" kueue-operator.v1.5.9
    expect 1 "$APPROVE" "No selected component pins $KUEUE"
    expect 1 "deployment/scripts/validate.sh --component platform-kueue" "OLM reports $KUEUE"
    expect 0 "$DEPLOY --approve-install-plan kueue-operator.v1.5.9" "kueue-operator.v1.5.9 is installed"
}
update_available() {
    expect 0 "$APPROVE"
    state '.resources["InstallPlan/openshift-kueue-operator/later"] = {kind: "InstallPlan", metadata: {namespace: "openshift-kueue-operator", name: "later", uid: "uid-later"}, spec: {approved: false, clusterServiceVersionNames: ["kueue-operator.v1.5.2"]}}
        | '"$SUB"'.status.installPlanRef = {name: "later", namespace: "openshift-kueue-operator", uid: "uid-later"}'
    expect 0 "$DEPLOY" "Update available and not approved: kueue-operator.v1.5.2" "!Approved"
    expect 0 "$VALIDATE" "Update available and not approved: kueue-operator.v1.5.2"
}
# ---- Approval: only the InstallPlan that our own Subscription names. ----

plan_unrelated() { # Another Subscription in the namespace waits for the same build, and its plan comes first in the list.
    expect 2 "$DEPLOY"
    state '.resources = {"InstallPlan/openshift-kueue-operator/a-other": {kind: "InstallPlan", metadata: {namespace: "openshift-kueue-operator", name: "a-other", uid: "uid-a-other", ownerReferences: [{kind: "Subscription", name: "other", uid: "uid-other"}]},
        spec: {approval: "Manual", approved: false, clusterServiceVersionNames: ["'$KUEUE'"]}, status: {phase: "RequiresApproval"}}} + .resources'
    expect 0 "$APPROVE" "Approved InstallPlan install-kueue-operator-v1-5-1" "!InstallPlan a-other"
    is '.resources["InstallPlan/openshift-kueue-operator/a-other"].spec.approved == false'
}
plan_evidence() { # Missing or stale evidence waits. Conflicting evidence fails at once.
    local change text
    expect 2 "$DEPLOY"; save
    while IFS='|' read -r change text; do
        restore; state "$change"; mark
        limit=1 expect 1 "$APPROVE" "$text" "!Approved"
        if grep -q '^patch' "$dir/calls"; then errors="$errors
    approved despite: $change"; fi
    done <<EOF
del($SUB.status.installPlanRef)|has not named an InstallPlan
$SUB.status.installPlanRef.uid = "uid-old"|is not the one that the Subscription names
$SUB.status.installPlanRef.name = "install-gone"|is not the one that the Subscription names
$PLAN.status.phase = "Failed"|is Failed
del($PLAN.metadata.ownerReferences)|belongs to another Subscription
$PLAN.metadata.ownerReferences[0].uid = "uid-other"|belongs to another Subscription
$PLAN.spec.approval = "Automatic"|does not use Manual approval
EOF
}
plan_shared() { # OLM lists every Subscription in the namespace as an owner.
    expect 2 "$DEPLOY"; state "$PLAN.metadata.ownerReferences += [{kind: \"Subscription\", name: \"other\", uid: \"uid-other\"}]"
    expect 0 "$APPROVE" "Approved InstallPlan" "$KUEUE is installed and available"
}
plan_changed() { fault plan-changed; expect 0 "$APPROVE" "Approved InstallPlan" "$KUEUE is installed and available"; }
plan_tracking() { fault copied-tracking; limit=1 expect 1 "$APPROVE" "Argo CD does not track Subscription kueue-operator for platform-kueue" "!Approved"; }
plan_synced_error() { fault synced-error; limit=1 expect 1 "$APPROVE" "did not sync commit 000000000000: Synced Progressing" "InvalidSpecError" "!Approved"; }

bootstrap_failed() { echo 1 >"$dir/bootstrap"; expect 1 "$APPROVE" "OpenShift GitOps does not pass validation"; unchanged; }
bootstrap_pending() { echo 2 >"$dir/bootstrap"; expect 2 "$APPROVE" "OpenShift GitOps is not ready"; unchanged; }
no_cert_manager() { state 'del(.resources["Deployment/cert-manager/cert-manager-webhook"])'; expect 1 "$APPROVE" "Only 2 of 3 cert-manager workloads"; unchanged; }
no_storage() { state 'del(.resources["StorageClass//gp3-csi"])'; expect 1 "deployment/scripts/deploy.sh --component platform-rhoai-operator" "found 0"; unchanged; }
open_data_hub() {
    state '.resources["Subscription/odh/odh"] = {kind: "Subscription", metadata: {namespace: "odh", name: "odh"}, spec: {name: "opendatahub-operator"}}'
    expect 1 "deployment/scripts/deploy.sh --component platform-rhoai-operator" "Open Data Hub is installed"; unchanged
}
unpublished() {
    touch "$dir/unpublished"; expect 0 "$DEPLOY --plan" "is not published as shown here"
    expect 1 "$APPROVE" "differs from commit 000000000000"; unchanged
}
never_committed() { touch "$dir/new-component"; expect 0 "$DEPLOY --plan" "is not published as shown here"; expect 1 "$APPROVE" "differs from commit"; unchanged; }
moved_application() { touch "$dir/moved-application"; expect 1 "$APPROVE" "platform-kueue in this checkout differs from commit"; unchanged; } # Argo CD reads commits, so the registration must be published too.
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
take_over() { # Only the two approved resources of Core, only when someone names them and only while nothing else owns them.
    local core=$P/infrastructure/openshift-ai/core DSCI='.resources["DSCInitialization//default-dsci"]' BOARD='.resources["OdhDashboardConfig/redhat-ods-applications/odh-dashboard-config"]'
    local deploy="deployment/scripts/deploy.sh --component platform-rhoai-core" both="--take-over default-dsci --take-over odh-dashboard-config" change
    local approve="$deploy --approve-install-plan $RHOAI" field=spec.dashboardConfig
    # The real configuration of Core, with one dependency and without the checks of a running OpenShift AI.
    borrow "$core" component.yaml application.yaml README.md; cp -R "$root/$core/manifests" "$dir/repo/$core/"
    printf '#!/bin/bash\nexit 0\n' >"$dir/repo/$core/validate.sh"
    printf 'name: platform-rhoai-core\nrequires: [platform-rhoai-operator]\n' >"$dir/repo/$core/component.yaml"
    for change in OBSOP MAASOPS KUEUE; do edit "$P/ARCHITECTURE.md" "    $change --> CORE
" ""; done
    state "$DSCI = {kind: \"DSCInitialization\", metadata: {name: \"default-dsci\"}, spec: {monitoring: {managementState: \"Removed\"}}}
        | $BOARD = {kind: \"OdhDashboardConfig\", metadata: {namespace: \"redhat-ods-applications\", name: \"odh-dashboard-config\"}, spec: {}}"
    expect 0 "$deploy --plan" "DSCInitialization default-dsci exists and was created by OpenShift AI. Argo CD would set" "spec.monitoring.managementState" "OdhDashboardConfig odh-dashboard-config exists"; unchanged
    # The plan names all eight dashboard settings in Git, also those that are false, and nothing that only the product has.
    state "$BOARD.spec = {dashboardConfig: {disableModelCatalog: false}}"
    expect 0 "$deploy --plan" "!disableModelCatalog" "$field.automl" "$field.autorag" "$field.disableFeatureStore" "$field.disableLMEval" "$field.disablePipelines" "$field.genAiStudio" "$field.modelAsService" "$field.trainingJobs"
    # It leaves out what already matches. An opposite value, null and text instead of a boolean do not match.
    state "$BOARD.spec.dashboardConfig = {automl: false, autorag: true, disableFeatureStore: true, disableLMEval: null, disablePipelines: \"false\", genAiStudio: false, modelAsService: false, trainingJobs: false}"
    expect 0 "$deploy --plan" "would set $field.autorag, $field.disablePipelines, $field.disableLMEval" "!automl" "!disableFeatureStore" "!genAiStudio" "!modelAsService" "!trainingJobs"
    state "$BOARD.spec.dashboardConfig |= (.autorag = false | .disableLMEval = false | .disablePipelines = false)"
    expect 0 "$deploy --plan" "Argo CD would set nothing new"; state "$BOARD.spec = {}"; mark
    expect 2 "$approve --take-over default-dsci" "takes over DSCInitialization default-dsci" "deploy with: --take-over odh-dashboard-config"; unchanged
    expect 1 "$deploy --plan --take-over default-dsci" "Usage:"
    expect 1 "$approve --take-over openshift-operators" "No selected component may take over openshift-operators"; unchanged
    save
    for change in '.annotations["argocd.argoproj.io/tracking-id"] = "other:/x:/x"' '.ownerReferences = [{kind: "Other", name: "x", uid: "x"}]' '.labels["app.kubernetes.io/managed-by"] = "other"'; do
        restore; state "$DSCI.metadata$change"; mark; expect 1 "$approve $both" "DSCInitialization default-dsci exists, but platform-rhoai-core did not create it"; unchanged
    done
    # The same name in another namespace is another resource.
    restore; state "$BOARD.metadata.namespace = \"demo-sandbox\" | .resources[\"OdhDashboardConfig/demo-sandbox/odh-dashboard-config\"] = $BOARD"; mark
    for change in "" features/evaluation/; do edit "$core/manifests/${change}dashboard-config.yaml" "namespace: redhat-ods-applications" "namespace: demo-sandbox"; done
    expect 1 "$approve $both" "OdhDashboardConfig odh-dashboard-config exists, but platform-rhoai-core did not create it"; unchanged
    for change in "" features/evaluation/; do edit "$core/manifests/${change}dashboard-config.yaml" "namespace: demo-sandbox" "namespace: redhat-ods-applications"; done
    restore; expect 0 "$approve $both" "takes over DSCInitialization default-dsci" "takes over OdhDashboardConfig" "Argo CD tracks all 6 resources of platform-rhoai-core"
    expect 0 "$deploy" "!take over" "!takes over"
}
take_over_refused() { # Nothing in Git can extend the approval to another component or resource.
    state '.resources["Namespace//openshift-kueue-operator"] = {kind: "Namespace", metadata: {name: "openshift-kueue-operator"}}'
    edit "$K/manifests/namespace.yaml" "  labels:" "  annotations:
    rhai-demo/takes-over: the Operator
  labels:"
    expect 1 "$APPROVE --take-over openshift-kueue-operator" "No selected component may take over openshift-kueue-operator"; unchanged
    expect 1 "$APPROVE --take-over default-dsci" "No selected component may take over default-dsci"; unchanged
    expect 1 "$APPROVE" "Namespace openshift-kueue-operator exists, but platform-kueue did not create it"; unchanged
}
registry_link() { # The labels of the model must name the entry that holds its artifact.
    local qwen=$P/models/qwen3-8-27b
    local MODEL='.resources["LLMInferenceService/private-models/qwen3-8-27b"]' link="modelregistry.opendatahub.io"
    borrow "$P/model-services/model-registry" application.yaml manifests/registered-models.yaml
    printf 'resources:\n  - registered-models.yaml\n' >"$dir/repo/$P/model-services/model-registry/manifests/kustomization.yaml"
    borrow "$qwen" application.yaml manifests/model.yaml; printf 'resources:\n  - model.yaml\n' >"$dir/repo/$qwen/manifests/kustomization.yaml"
    ruby -ryaml -rjson -e 'puts JSON.generate(YAML.load_file(ARGV[0]))' "$root/$qwen/manifests/model.yaml" >"$dir/model.json"
    jq -r .spec.model.uri "$dir/model.json" >"$dir/uri"
    state "$MODEL = $(<"$dir/model.json")"
    cat >>"$dir/repo/deployment/scripts/registry.sh" <<'EOF'
forward() { [[ ! -e $FIXTURE/no-registry ]]; }
rest() {
    case "$1 $2" in
        "GET "*/registered_models\?*) echo '{"items": [{"id": "3", "name": "other"}, {"id": "4", "name": "qwen3-8-27b"}]}' ;;
        "GET "*/registered_models/4/versions\?*) echo '{"items": [{"id": "9", "name": "2026-12-08"}]}' ;;
        "GET "*/model_versions/9/artifacts\?*) jq -n --arg uri "$(<"$FIXTURE/uri")" '{items: [{artifactType: "model-artifact", uri: $uri}]}' ;;
        *) return 1 ;;
    esac
}
EOF
    expect 2 "$qwen/validate.sh --readiness" "is not linked to demo-registry"
    expect 0 "$qwen/configure.sh" "is linked to its version"; is "$MODEL.metadata.labels | .[\"$link/registered-model-id\"] == \"4\" and .[\"$link/model-version-id\"] == \"9\" and .[\"$link/name\"] == \"demo-registry\""
    mark; expect 0 "$qwen/configure.sh" "is linked to its version"; unchanged
    expect 0 "$qwen/validate.sh --readiness" "is linked to its version in demo-registry"; save
    state "$MODEL.metadata.labels[\"$link/registered-model-id\"] = \"3\""; expect 1 "$qwen/validate.sh --readiness" "linked to another entry"
    restore; touch "$dir/no-registry"; expect 2 "$qwen/validate.sh --readiness" "could not be compared"; rm "$dir/no-registry"
    echo oci://other >"$dir/uri"; expect 1 "$qwen/validate.sh --readiness" "linked to another entry"; expect 1 "$qwen/configure.sh" "is not registered in demo-registry"
}
gateway() { # The inference gateway stays inside the cluster, and Authorino gets TLS once.
    local maas="deployment/scripts/deploy.sh --component platform-maas-operators" check="deployment/scripts/validate.sh --component platform-maas-operators"
    expect 0 "$maas --approve-install-plan $RHCL" "Authorino uses TLS" "Kuadrant is Ready" "reachable only inside the cluster"
    is '.resources["Authorino/kuadrant-system/authorino"].spec.listener.tls.enabled'
    mark; expect 0 "$maas" "Authorino uses TLS"
    if grep -qE '^(annotate service|patch authorino)' "$dir/calls"; then errors="$errors
    a rerun configured Authorino again"; fi
    save; state '.resources["Service/openshift-ingress/openshift-ai-inference-openshift-ai-inference"].spec.type = "LoadBalancer"'; expect 1 "$check" "exposed through a LoadBalancer service"
    restore; state '.resources["Kuadrant/kuadrant-system/kuadrant"].status.conditions = [{type: "Ready", status: "False", reason: "MissingDependency"}]'; expect 2 "$check" "Kuadrant is not Ready (MissingDependency)"
    restore; state 'del(.resources["Authorino/kuadrant-system/authorino"].spec)'; expect 2 "$check" "Authorino does not use TLS"
}
no_authorino() { fault no-authorino; limit=25 expect 1 "deployment/scripts/deploy.sh --component platform-maas-operators --approve-install-plan $RHCL" "did not create Authorino"; }
database() { # Credentials are created once and never printed.
    local make="$P/model-services/mlflow/configure.sh"
    expect 0 "$make --plan" "Would create"; unchanged
    expect 0 "$make" "Created the credentials of mlflow-database"
    is '.resources["Secret/redhat-ods-applications/mlflow-database"].stringData | (.password | length) == 48 and (.uri | endswith("/mlflow?sslmode=disable"))'
    if grep -qF "$(jq -r '.resources["Secret/redhat-ods-applications/mlflow-database"].stringData.password' "$dir/state.json")" "$dir/out-all" "$dir/calls"; then errors="$errors
    a password was printed or passed as an argument"; fi
    cp "$dir/state.json" "$dir/first"; expect 0 "$make" "exist and stay unchanged"
    cmp -s "$dir/first" "$dir/state.json" || errors="$errors
    a rerun changed the credentials"
}
with_machines() { # One base MachineSet in each of two zones, one of our models and a pod that holds a GPU.
    state '.resources += ([("a", "b") | {kind: "MachineSet", metadata: {namespace: "openshift-machine-api", name: "base-\(.)", labels: {"machine.openshift.io/cluster-api-cluster": "demo"}},
        spec: {replicas: 1, template: {metadata: {labels: {"machine.openshift.io/cluster-api-machine-role": "worker"}},
            spec: {providerSpec: {value: {kind: "AWSMachineProviderConfig", instanceType: "m5a.4xlarge", placement: {availabilityZone: "zone-\(.)"}}}}}}}]
        + [{kind: "CustomResourceDefinition", metadata: {name: "llminferenceservices.serving.kserve.io"}},
           {kind: "LLMInferenceService", metadata: {namespace: "private-models", name: "ours", annotations: {"argocd.argoproj.io/tracking-id": "platform-model-ours:x"}}},
           {kind: "LLMInferenceService", metadata: {namespace: "team", name: "theirs", annotations: {}}}]
        | map({key: "\(.kind)/\(.metadata.namespace // "")/\(.metadata.name)", value: .}) | from_entries)'
}
GPU=deployment/scripts/gpu.sh WORKERS=$P/infrastructure/compute/gpu-workers
pod() { state '.resources["Pod/'"$1"'"] = {kind: "Pod", metadata: {namespace: "'"${1%/*}"'", name: "'"${1#*/}"'"}, spec: {nodeName: "gpu", containers: [{resources: {limits: {"nvidia.com/gpu": "1"}}}]}, status: {phase: "Running"}}'; }
gpu_capacity() { # Machines exist without cost until someone accepts it. A pause never ends the work of others.
    with_machines
    expect 2 "$GPU status" "has no GPU MachineSets yet"
    expect 0 "$WORKERS/configure.sh --plan" "Would write the GPU MachineSet for zone-a" "zone-b"; unchanged
    expect 0 "$WORKERS/configure.sh" "Wrote the GPU MachineSet for zone-a with zero replicas"
    is '[.resources[] | select(.kind == "MachineSet" and .spec.template.spec.providerSpec.value.instanceType == "g7e.2xlarge") | .spec.replicas] == [0, 0]'
    mark; expect 0 "$WORKERS/configure.sh" "matches Git"; unchanged
    for want in resume "resume --zone zone-a" "resume --accept-cost" "pause --zone zone-a" ""; do expect 1 "$GPU $want" "Usage:"; done; unchanged
    expect 1 "$GPU resume --zone zone-c --accept-cost" "No GPU MachineSet for zone-c"; unchanged
    expect 0 "$GPU resume --zone zone-a --accept-cost" "One GPU is available in zone-a and billed"
    is '.resources["MachineSet/openshift-machine-api/demo-gpu-zone-a"].spec.replicas == 1'
    mark; expect 1 "$GPU resume --zone zone-b --accept-cost" "Another zone already has a GPU worker"
    if grep -q '^scale' "$dir/calls"; then errors="$errors
    started a second GPU"; fi
    expect 0 "$WORKERS/validate.sh" "1 GPU worker(s) Ready"
    pod private-models/model; pod team/work; mark
    limit=1 expect 2 "$GPU pause" "still hold a GPU: team/work" "!no GPU machine is left"
    if grep -q '^scale' "$dir/calls"; then errors="$errors
    removed the machine under the work of others"; fi
    state 'del(.resources["Pod/team/work"])'
    expect 0 "$GPU pause" "no GPU machine is left"
    is '.resources["LLMInferenceService/private-models/ours"].metadata.annotations["serving.kserve.io/stop"] == "true" and .resources["LLMInferenceService/team/theirs"].metadata.annotations == {}'
    is 'all(.resources[] | select(.kind == "MachineSet" and (.metadata.name | startswith("demo-gpu"))); .spec.replicas == 0)'
    expect 0 "$GPU pause"; expect 0 "$GPU resume --zone zone-b --accept-cost" "Models are starting"
    is '.resources["LLMInferenceService/private-models/ours"].metadata.annotations["serving.kserve.io/stop"] == null'
}
gpu_changed() { # A MachineSet with machines is never rewritten. One with a foreign owner is never adopted.
    with_machines; expect 0 "$WORKERS/configure.sh"; save
    state '.resources["MachineSet/openshift-machine-api/demo-gpu-zone-a"].spec |= (.replicas = 1 | .template.spec.providerSpec.value.instanceType = "other")'; mark
    expect 1 "$WORKERS/configure.sh" "differs from Git and has 1 machine(s)"; unchanged
    restore; state 'del(.resources["MachineSet/openshift-machine-api/demo-gpu-zone-a"].metadata.labels["app.kubernetes.io/component"])'
    expect 1 "$WORKERS/configure.sh" "Another MachineSet uses the name"; unchanged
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
# with_operand: add a resource of the Operator’s own API, which needs the Operator first. Argo CD then stays in its first sync wave until the approval.
with_operand() {
    printf 'apiVersion: kueue.openshift.io/v1\nkind: Operand\nmetadata:\n  name: cluster\n  namespace: openshift-kueue-operator\n  annotations:\n    argocd.argoproj.io/sync-wave: "1"\n    argocd.argoproj.io/sync-options: SkipDryRunOnMissingResource=true\n' >"$dir/repo/$K/manifests/operand.yaml"
    edit "$K/manifests/kustomization.yaml" "  - subscription.yaml" "  - subscription.yaml
  - operand.yaml"
    edit "gitops/bootstrap/manifests/instance/controller-role.yaml" "rules:" "rules:
  - apiGroups: [kueue.openshift.io]
    resources: [operands]
    verbs: [create, update, patch]"
}
# rejects <fault> <text>...: an approval that was given is not used, and the InstallPlan stays as it was.
rejects() {
    restore; fault "$1"; limit=2 expect 1 "$APPROVE" "${@:2}" "!Approved"
    if grep -q '^patch' "$dir/calls"; then errors="$errors
    approved in spite of $1"; fi
}
approval_errors() { # Argo CD can report an error while the synchronization that created the Subscription is still running.
    with_operand; save
    rejects synced-error "did not sync commit 000000000000: OutOfSync Progressing" "InvalidSpecError"
    rejects late-InvalidSpecError "is not ready for an approval: OutOfSync Progressing" "InvalidSpecError"
    rejects late-SharedResourceWarning "is not ready for an approval" "SharedResourceWarning"
    rejects late-owner "Argo CD does not track OperatorGroup openshift-kueue-operator"
}
approval_errors_synced() { # The same, for a component without later waves.
    save
    rejects late-InvalidSpecError "is not ready for an approval: Synced Progressing" "InvalidSpecError"
    rejects late-owner "Argo CD does not track OperatorGroup openshift-kueue-operator"
}
operand() {
    with_operand; save
    expect 2 "$DEPLOY" "waits for approval to install $KUEUE"; expect 2 "$VALIDATE" "Operand cluster does not exist"
    expect 0 "$APPROVE" "Approved InstallPlan" "Argo CD tracks all 4 resources" "Synced and Healthy"
    restore; fault old-revision; limit=1 expect 1 "$APPROVE" "did not sync commit" "!Approved"
    restore; fault copied-tracking; limit=1 expect 1 "$APPROVE" "Argo CD does not track Subscription kueue-operator" "!Approved" "!does not exist"
}
mixed_plan() { fault mixed-plan; expect 1 "$APPROVE" "also changes other Operators: other-operator.v1" "!Approved"; }
listed_plan() { # Some Operators bring others. Git lists them, and one approval covers exactly that set.
    fault mixed-plan; edit "$K/manifests/subscription.yaml" "  namespace: openshift-kueue-operator" "  namespace: openshift-kueue-operator
  annotations:
    rhai-demo/installs-with: other-operator.v1"
    expect 0 "$DEPLOY --plan" "installs $KUEUE together with other-operator.v1"
    expect 2 "$DEPLOY" "waits for approval to install $KUEUE together with other-operator.v1" "!Approved"
    expect 0 "$APPROVE" "for $KUEUE together with other-operator.v1" "$KUEUE is installed and available"
}
csv_failed() { fault csv-failed; expect 1 "$APPROVE" "$KUEUE failed to install"; }
no_plan() { fault no-plan; limit=1 expect 1 "$APPROVE" "kueue-operator was not ready in time (installed build: none"; }
no_api() { fault no-api; limit=25 expect 2 "$APPROVE" "The API kueues.kueue.openshift.io is not served (absent)" "Stopped at platform-kueue"; }
arguments() {
    expect 1 deployment/scripts/deploy.sh "Usage:"; expect 1 "deployment/scripts/deploy.sh --component" "Usage:"; expect 1 "$APPROVE --plan" "Usage:"; expect 1 "$DEPLOY --force yes" "Usage:"
    expect 1 "$DEPLOY --revision main" "Usage:"; expect 1 "$DEPLOY --approve-install-plan $RHCL" "No selected component pins $RHCL"
    expect 1 "deployment/scripts/deploy.sh --component platform-none" "platform-none does not exist"
    expect 1 deployment/scripts/validate.sh "Usage:"; expect 1 "deployment/scripts/validate.sh --component platform-kueue --fix" "Usage:"; unchanged
}

# ---- Validate ----

validate_absent() { expect 1 "deployment/scripts/validate.sh --component platform-kueue" "Application platform-kueue is not registered"; unchanged; }
validate_waiting() { expect 2 "$DEPLOY"; mark; expect 2 "deployment/scripts/validate.sh --component platform-kueue --readiness" "is Synced and Progressing" "is not installed yet"; unchanged; }
validate_restarting() {
    expect 0 "$APPROVE"; state '.resources["Deployment/openshift-kueue-operator/kueue-operator-controller"].status = {}'
    expect 2 "deployment/scripts/validate.sh --component platform-kueue" "not available: kueue-operator-controller" "!FAIL"
}
validate_drift() { expect 0 "$APPROVE"; state "$APP.spec.syncPolicy.automated.prune = true"; expect 1 "deployment/scripts/validate.sh --component platform-kueue" "is not the one in Git"; expect 0 "$DEPLOY"; }
validate_branch() { expect 0 "$APPROVE"; state "$APP.spec.source.targetRevision = \"HEAD\""; expect 1 "deployment/scripts/validate.sh --component platform-kueue" "unapproved revision"; }
validate_degraded() { expect 0 "$APPROVE"; state "$APP.status.health.status = \"Degraded\""; expect 1 "deployment/scripts/validate.sh --component platform-kueue" "is Degraded"; }
validate_behind() { expect 0 "$APPROVE"; state "$APP.status.sync.revision = \"$(printf '%040d' 6)\""; expect 2 "deployment/scripts/validate.sh --component platform-kueue" "not yet at"; }

# ---- Readiness: every Deployment that the build defines. ----

controller_missing() {
    expect 0 "$APPROVE"; save; state "del($CONTROLLER)"; mark
    expect 1 "$VALIDATE" "$KUEUE has no kueue-operator-controller" "!is installed and available"; unchanged
    restore; expect 0 "$VALIDATE" "$KUEUE is installed and available"
    state "$CONTROLLER.metadata.labels[\"olm.owner\"] = \"kueue-operator.v1.5.0\""; expect 1 "$VALIDATE" "has no kueue-operator-controller" # Left over from another build.
    restore; state 'del(.resources["ClusterServiceVersion/openshift-kueue-operator/'$KUEUE'"].spec)'; expect 1 "$VALIDATE" "does not define a Deployment"
}
controller_stopped() {
    expect 0 "$APPROVE"; save; state "$CONTROLLER.spec.replicas = 0 | $CONTROLLER.status = {}"
    expect 1 "$VALIDATE" "is scaled to zero: kueue-operator-controller"
    restore; expect 0 "$VALIDATE"
}
controller_updating() { # Old pods still serve, or the status is older than the last change.
    expect 0 "$APPROVE"; save; state "$CONTROLLER.status.updatedReplicas = 0"; expect 2 "$VALIDATE" "not available: kueue-operator-controller" "!FAIL"
    restore; state "$CONTROLLER.metadata.generation = 2 | $CONTROLLER.status.observedGeneration = 1"; expect 2 "$VALIDATE" "not available: kueue-operator-controller" "!FAIL"
}
OBSERVE="deployment/scripts/deploy.sh --component platform-observability-operators" WATCH="deployment/scripts/validate.sh --component platform-observability-operators"
OBS_APPROVE="$OBSERVE --approve-install-plan $COO --approve-install-plan $OTEL --approve-install-plan $TEMPO"
one_controller_missing() { # Three Operators with seven Deployments. Each one counts on its own.
    local namespace workload build other
    expect 0 "$OBS_APPROVE"; save
    while read -r namespace workload build other; do
        restore; state "del(.resources[\"Deployment/$namespace/$workload\"])"
        expect 1 "$WATCH" "$build has no $workload" "$other is installed and available" "!$build is installed and available"
        restore; state ".resources[\"Deployment/$namespace/$workload\"].spec.replicas = 0"; expect 1 "$WATCH" "$build is scaled to zero: $workload" "$other is installed and available"
        restore; state ".resources[\"Deployment/$namespace/$workload\"].status = {}"; expect 2 "$WATCH" "$build is installed, but not available: $workload" "$other is installed and available" "!FAIL"
    done <<EOF
openshift-cluster-observability-operator perses-operator $COO $OTEL
openshift-opentelemetry-operator opentelemetry-operator-webhook $OTEL $TEMPO
openshift-tempo-operator tempo-operator-controller $TEMPO $COO
EOF
    restore; expect 0 "$WATCH"
}
observability_updates() { # Two packages name their builds differently. Another Operator’s plan is not an update of ours.
    local later
    expect 0 "$OBS_APPROVE"
    later() { state ".resources[\"InstallPlan/$1/$2\"] = {kind: \"InstallPlan\", metadata: {namespace: \"$1\", name: \"$2\"}, spec: {approved: false, clusterServiceVersionNames: [\"$2\"]}}"; }
    later openshift-cluster-observability-operator cluster-observability-operator.v1.5.9; later openshift-opentelemetry-operator opentelemetry-operator.v0.159.0-1
    later openshift-tempo-operator tempo-operator.v0.23.0-1; later openshift-tempo-operator tempo-operator-extras.v1.0.0
    expect 0 "$WATCH" "not approved: cluster-observability-operator.v1.5.9" "not approved: opentelemetry-operator.v0.159.0-1" "not approved: tempo-operator.v0.23.0-1. Plan" "!extras"
}
partly_installed() { # One Operator lost its Subscription and its build. Argo CD recreates the Subscription and only that build needs approval.
    expect 0 "$OBS_APPROVE"
    state 'del(.resources["Subscription/openshift-tempo-operator/tempo-product"], .resources["ClusterServiceVersion/openshift-tempo-operator/'$TEMPO'"], .resources["InstallPlan/openshift-tempo-operator/install-tempo-operator-v0-22-0-7"])'
    expect 2 "$WATCH" "Subscription tempo-product does not exist" "$TEMPO is not installed yet" "$OTEL is installed and available"
    expect 2 "$OBSERVE" "waits for approval to install $TEMPO"
    expect 0 "$OBSERVE --approve-install-plan $TEMPO" "$TEMPO is installed and available"
}
leftover_build() { # Never take over an installation that this project did not create.
    local csv='{kind: "ClusterServiceVersion", metadata: {namespace: "NS", name: "'$TEMPO'"}, status: {phase: "Succeeded"}}' namespace
    for namespace in openshift-tempo-operator elsewhere; do
        state ".resources = {\"ClusterServiceVersion/$namespace/$TEMPO\": ${csv/NS/$namespace}}  + (.resources | with_entries(select(.value.kind != \"ClusterServiceVersion\")))"; mark
        expect 1 "$OBS_APPROVE" "$TEMPO is already installed in $namespace without a Subscription that Git defines"; unchanged
    done
    state ".resources[\"ClusterServiceVersion/elsewhere/$TEMPO\"].metadata.labels = {\"olm.copiedFrom\": \"openshift-tempo-operator\"}"
    expect 0 "$OBS_APPROVE" "$TEMPO is installed and available"; expect 0 "$OBSERVE"
}
dependency_stopped() { # A dependency without its controller must stop the next component.
    needs "$K" KUEUE platform-rhoai-operator RHOAI
    expect 0 "deployment/scripts/deploy.sh --component platform-rhoai-operator --approve-install-plan $RHOAI"
    state '.resources["Deployment/redhat-ods-operator/rhods-operator-controller"].spec.replicas = 0'
    expect 1 "$APPROVE" "is scaled to zero" "Stopped at platform-rhoai-operator"; is "$APP == null"
}

# ---- Lifecycle settings ----

refused() { # What deploy.sh cannot undo stops it before the first write. Reads "<change>|<finding>".
    local change text
    expect 0 "$APPROVE"; save
    while IFS='|' read -r change text; do
        restore; state "$change"; mark
        expect 1 "$VALIDATE" "$text"; expect 1 "$DEPLOY" "$text"; unchanged
    done
}
settings_sync() {
    refused <<EOF
$APP.spec.syncPolicy.automated.enabled = false|spec.syncPolicy.automated.enabled
$APP.spec.syncPolicy.automated.allowEmpty = true|spec.syncPolicy.automated.allowEmpty
$APP.spec.syncPolicy.syncOptions = ["Replace=true"]|spec.syncPolicy.syncOptions
EOF
    expect 1 "$DEPLOY --plan" "spec.syncPolicy.syncOptions"
}
settings_source() {
    refused <<EOF
$APP.spec.ignoreDifferences = [{group: "operators.coreos.com", kind: "Subscription", jsonPointers: ["/spec"]}]|spec.ignoreDifferences
$APP.spec.sources = [{repoURL: "https://example.com/x.git"}]|spec.sources
EOF
}
settings_metadata() {
    refused <<EOF
$APP.metadata.finalizers = ["resources-finalizer.argocd.argoproj.io"]|metadata.finalizers
$APP.metadata.finalizers = ["resources-finalizer.argocd.argoproj.io/background"]|metadata.finalizers
$APP.metadata.annotations["argocd.argoproj.io/skip-reconcile"] = "true"|metadata.annotations.argocd.argoproj.io/skip-reconcile
EOF
}
settings_allowed() {
    expect 0 "$APPROVE"; save; state "$APP.spec.syncPolicy.automated.enabled = true | $APP.spec.syncPolicy.syncOptions = [] | $APP.metadata.annotations[\"argocd.argoproj.io/refresh\"] = \"normal\""
    expect 0 "$VALIDATE"; expect 0 "$DEPLOY" # The same meaning as Git.
    restore; state "del($APP.spec.syncPolicy.automated)"; expect 1 "$VALIDATE" "spec.syncPolicy.automated.selfHeal"; expect 0 "$DEPLOY"; expect 0 "$VALIDATE"
}
conditions() { # Argo CD can still report the last good state next to an error.
    expect 0 "$APPROVE"; save
    state "$APP.status.conditions = [{type: \"SyncError\", message: \"https://api.demo.invalid:6443\"}]"; expect 1 "$VALIDATE" "Application platform-kueue reports SyncError"
    state "$APP.status.conditions = [{type: \"InvalidSpecError\"}, {type: \"ComparisonError\"}]"; expect 1 "$VALIDATE" "reports ComparisonError InvalidSpecError"
    state "$APP.status.conditions = [{type: \"SharedResourceWarning\"}]"; expect 1 "$VALIDATE" "reports SharedResourceWarning"
    state "$APP.status.conditions = [{type: \"ComparisonError\"}]"; expect 2 "$VALIDATE" "reports ComparisonError" "!FAIL" # For example GitHub is unavailable.
    state "$APP.status.conditions = [{type: \"OrphanedResourceWarning\"}]"; expect 0 "$VALIDATE"
    restore; expect 0 "$VALIDATE"
}
subscription_drift() {
    expect 0 "$APPROVE"; save
    state "$SUB.spec.installPlanApproval = \"Automatic\""; expect 1 "$VALIDATE" "The Subscription kueue-operator differs from Git: installPlanApproval"
    expect 0 "$DEPLOY"; expect 0 "$VALIDATE" # Self-healing restores it.
    restore; state "$SUB.spec.channel = \"other\""; expect 1 "$VALIDATE" "differs from Git: channel"
    restore; state "$SUB.spec.config = {resources: {}}"; expect 0 "$VALIDATE" # Git does not set this field.
}

# ---- Ownership: the complete tracking identity and the installation ID. ----

ID="$SUB.metadata.annotations[\"argocd.argoproj.io/tracking-id\"]"
not_ours() { # Reads one change per line.
    local change
    expect 0 "$APPROVE"; save
    while read -r change; do
        restore; state "$change"; mark
        expect 1 "$VALIDATE" "Argo CD does not track Subscription kueue-operator for platform-kueue"
        expect 1 "$DEPLOY" "Subscription kueue-operator exists, but platform-kueue did not create it"; unchanged
    done
}
tracking_identity() {
    not_ours <<EOF
$ID = "platform-kueue:operators.coreos.com/Subscription:openshift-kueue-operator/other"
$ID = "platform-kueue:operators.coreos.com/Subscription:other/kueue-operator"
$ID = "platform-kueue:/ConfigMap:openshift-kueue-operator/kueue-operator"
$ID = "platform-other:operators.coreos.com/Subscription:openshift-kueue-operator/kueue-operator"
EOF
}
tracking_missing() {
    not_ours <<EOF
$SUB.metadata.annotations["argocd.argoproj.io/installation-id"] = "other"
del($ID)
del($SUB.metadata.annotations)
EOF
    restore; state 'del(.resources["Namespace//openshift-kueue-operator"].metadata.annotations)'; expect 1 "$VALIDATE" "does not track Namespace openshift-kueue-operator"
    restore; expect 0 "$VALIDATE" "Argo CD tracks all 3 resources of platform-kueue"
}
missing_resource() { expect 0 "$APPROVE"; state 'del(.resources["OperatorGroup/openshift-kueue-operator/openshift-kueue-operator"])'; expect 2 "$VALIDATE" "OperatorGroup openshift-kueue-operator does not exist"; }
registered_again() { # Without the finalizer, resources outlive their Application and keep their identity.
    expect 0 "$APPROVE"; state "del($APP)"; expect 1 "$VALIDATE" "is not registered"
    expect 0 "$DEPLOY" "Argo CD tracks all 3 resources" "!Approved"
}
managed_application() { # An app of apps would overrule deploy.sh.
    expect 0 "$APPROVE"; state "$APP.metadata.annotations[\"argocd.argoproj.io/tracking-id\"] = \"root:argoproj.io/Application:openshift-gitops/platform-kueue\""; mark
    expect 1 "$VALIDATE" "is not the one in Git"; expect 1 "$DEPLOY" "Another Application named platform-kueue exists"; unchanged
}
validate_unreadable() { expect 0 "$APPROVE"; fault forbidden; expect 2 "deployment/scripts/validate.sh --component platform-kueue" "could not be read"; }

# ---- Offline check ----

contract() { expect 0 "$CHECK" "Checked $COMPONENTS components"; expect 0 "$CHECK platform-kueue" "platform-kueue	$K"; unchanged; }
contract_descriptor() { edit "$K/component.yaml" "requires" "needs"; expect 1 "$CHECK" "needs exactly a name and a list"; }
contract_missing() { edit "$K/component.yaml" "[]" "[platform-none]"; expect 1 "$CHECK" "requires platform-none, which does not exist"; }
contract_cycle() {
    needs "$K" KUEUE platform-rhoai-operator RHOAI; needs "$P/infrastructure/openshift-ai/operator" RHOAI platform-kueue KUEUE
    expect 1 "$CHECK" "Dependency cycle"
}
contract_duplicate() { edit "$P/governance/maas-operators/component.yaml" "platform-maas-operators" "platform-kueue"; expect 1 "$CHECK" "platform-kueue is defined twice"; }
contract_demo() { # A demo follows the same contract and may use a module, never the other way round.
    local demo=demos/rag/gitops/app
    mkdir -p "$dir/repo/$demo"; cp -R "$dir/repo/$K"/{README.md,validate.sh,application.yaml,manifests} "$dir/repo/$demo/"
    printf 'name: demo-app\nrequires: [platform-kueue]\n' >"$dir/repo/$demo/component.yaml"
    rm "$dir/repo/$demo/manifests"/{namespace,operator-group,subscription}.yaml
    printf 'apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: demo-app\n  namespace: demo-sandbox\n' >"$dir/repo/$demo/manifests/config.yaml"
    printf 'apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources:\n  - config.yaml\n' >"$dir/repo/$demo/manifests/kustomization.yaml"
    edit "$demo/application.yaml" "name: platform-kueue" "name: demo-app"; edit "$demo/application.yaml" "$K/manifests" "$demo/manifests"
    expect 0 "$CHECK" "Checked $((COMPONENTS + 1)) components"; expect 0 "$CHECK demo-app" "demo-app	$demo" "platform-kueue	$K"
    mkdir -p "$dir/repo/demos/rag/fixtures"; cp "$dir/repo/$demo/application.yaml" "$dir/repo/demos/rag/fixtures/"; expect 0 "$CHECK"
    edit "$K/component.yaml" "[]" "[demo-app]"; expect 1 "$CHECK" "must not require the demo component demo-app"
    mv "$dir/repo/$demo" "$dir/repo/demos/rag/app"; expect 1 "$CHECK" "demos/rag/app/component.yaml belongs in a numbered module or in demos/<scenario>/gitops/"
}
contract_inventory() { edit "$P/ARCHITECTURE.md" '| `platform-kueue` |' '| `platform-queue` |'; expect 1 "$CHECK" "does not match the inventory"; }
contract_application() {
    edit "$K/application.yaml" "prune: false" "prune: true"; expect 1 "$CHECK" "$K/application.yaml differs from the rules"
    edit "$K/application.yaml" "name: platform-kueue" "name: platform-other"; expect 1 "$CHECK" "registers platform-other, but the component is platform-kueue"
    rm "$dir/repo/$K/application.yaml"; expect 1 "$CHECK" "$K/application.yaml is missing"; expect 1 "$DEPLOY" "not valid"; unchanged
}
contract_path() {
    edit "$K/application.yaml" "compute/kueue/manifests" "compute/kueue/manifests/../../../../governance/maas-operators/manifests"; expect 1 "$CHECK" "must point to $K/manifests"; expect 1 "$DEPLOY" "not valid"; unchanged
    edit "$K/application.yaml" "manifests/../../../../governance/maas-operators/manifests" "manifests"; expect 0 "$CHECK"
    edit "$K/application.yaml" "compute/kueue/manifests" "compute/kueue"; expect 1 "$CHECK" "must point to"
    edit "$K/application.yaml" "path: $K" "path: $P/governance/maas-operators/manifests"; expect 1 "$CHECK" "must point to"
}
contract_misplaced() { # Applications outside their component, a second one beside it and a component without its descriptor.
    local at
    for at in gitops/{applications,demos}/platform-kueue.yaml gitops/05-ai-ops/application.yaml deployment/profiles/set.yaml "$K/second.yaml" "$K/tests/application.yaml"; do
        mkdir -p "$dir/repo/${at%/*}"; cp "$dir/repo/$K/application.yaml" "$dir/repo/$at"
        if [[ $at == */tests/* ]]; then expect 0 "$CHECK"; else expect 1 "$CHECK" "$at registers an Application outside its component"; fi
        rm "$dir/repo/$at"
    done
    # Every notation counts, and one file registers one Application.
    sed 's/^kind: .*/"kind": "Application"/' "$dir/repo/$K/application.yaml" >"$dir/repo/gitops/05-ai-ops/quoted.yaml"; cp "$dir/repo/$K/application.yaml" "$dir/repo/gitops/05-ai-ops/short.yml"
    echo '{"kind": "List", "items": [{"apiVersion": "argoproj.io/v1alpha1", "kind": "ApplicationSet"}]}' >"$dir/repo/gitops/05-ai-ops/nested.json"
    expect 1 "$CHECK" "05-ai-ops/quoted.yaml registers" "05-ai-ops/short.yml registers" "05-ai-ops/nested.json registers"; rm -r "$dir/repo/gitops/05-ai-ops"
    cp "$dir/repo/$K/application.yaml" "$dir/one"; { echo ---; sed 's/platform-kueue/platform-second/' "$dir/one"; } >>"$dir/repo/$K/application.yaml"
    expect 1 "$CHECK" "$K/application.yaml must hold exactly one YAML document"; mv "$dir/one" "$dir/repo/$K/application.yaml"; expect 0 "$CHECK"
    rm "$dir/repo/$K/component.yaml"; expect 1 "$CHECK" "$K/manifests has no component.yaml beside it" "$K/application.yaml registers an Application outside its component"
}
contract_graph() { # The protected graph and the descriptors must agree in both directions.
    needs "$K" KUEUE platform-rhoai-operator RHOAI; expect 0 "$CHECK platform-kueue" "platform-rhoai-operator	$P"
    edit "$K/component.yaml" "[platform-rhoai-operator]" "[]"; expect 1 "$CHECK" "platform-kueue does not require platform-rhoai-operator, but the graph"; expect 1 "$DEPLOY --plan" "not valid"
    edit "$K/component.yaml" "[]" "[platform-maas-operators]"; expect 1 "$CHECK" "platform-kueue requires platform-maas-operators, but the graph in ARCHITECTURE.md does not show it"
    edit "$P/ARCHITECTURE.md" "RHOAI --> KUEUE" "RHOAI ==> KUEUE"; expect 1 "$CHECK" "a line that this check cannot read: RHOAI ==> KUEUE"
}
contract_scripts() { # Shared functions live in deployment/scripts/, and scripts follow the Application.
    printf 'source "$here/../../../governance/maas-operators/library.sh"\n' >>"$dir/repo/$K/preflight.sh"; expect 1 "$CHECK" "preflight.sh uses a script of another component"
    printf 'render "$root/%s/manifests"\n' "$K" >>"$dir/repo/$K/validate.sh"; expect 1 "$CHECK" "validate.sh renders a fixed directory"
    mv "$dir/repo/$K/application.yaml" "$dir/repo/$K/other.txt"; ln -s other.txt "$dir/repo/$K/application.yaml"; expect 1 "$CHECK" "$K/application.yaml is a symbolic link"
}
contract_rendered() {
    cp "$dir/repo/$K/application.yaml" "$dir/repo/$K/manifests/application.yaml"
    edit "$K/manifests/kustomization.yaml" "  - namespace.yaml" "  - namespace.yaml
  - application.yaml"
    expect 1 "$CHECK" "$K/manifests renders Application openshift-gitops/platform-kueue" "$K/manifests/application.yaml registers an Application outside its component"
    rm "$dir/repo/$K/manifests/application.yaml"; edit "$K/manifests/kustomization.yaml" "  - application.yaml" "  - ../application.yaml"; expect 1 "$CHECK" "is outside $K/manifests"
}
contract_overlay() { # Deployment, ownership and validation follow the overlay that the Application selects.
    local overlay=$K/manifests/overlays/small
    mkdir -p "$dir/repo/$overlay" "$dir/repo/$K/manifests/base"
    mv "$dir/repo/$K/manifests"/*.yaml "$dir/repo/$K/manifests/base/"
    printf 'apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources:\n  - ../../base\n  - extra.yaml\n' >"$dir/repo/$overlay/kustomization.yaml"
    printf 'apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: extra\n  namespace: openshift-kueue-operator\n' >"$dir/repo/$overlay/extra.yaml"
    edit "$K/application.yaml" "compute/kueue/manifests" "compute/kueue/manifests/overlays/small"
    expect 0 "$CHECK" "Checked $COMPONENTS components"; expect 0 "$APPROVE" "Argo CD tracks all 4 resources of platform-kueue"
}
contract_unused() { cp "$dir/repo/$K/manifests/namespace.yaml" "$dir/repo/$K/manifests/extra.yaml"; expect 1 "$CHECK" "does not use extra.yaml"; }
# feature <name> <limit>: add a Kustomize feature that sets one resource limit of the Kueue Subscription.
feature() {
    local at="$dir/repo/$K/manifests/features/$1"
    mkdir -p "$at"
    printf 'apiVersion: kustomize.config.k8s.io/v1alpha1\nkind: Component\npatches:\n  - path: limits.yaml\n' >"$at/kustomization.yaml"
    printf 'apiVersion: operators.coreos.com/v1alpha1\nkind: Subscription\nmetadata:\n  name: kueue-operator\n  namespace: openshift-kueue-operator\nspec:\n  config:\n    resources:\n      limits:\n        %s\n' "$2" >"$at/limits.yaml"
}
contract_features() {
    feature one "cpu: 1"; feature two "memory: 1Gi"
    expect 1 "$CHECK" "does not use the feature one" "does not use the feature two"
    printf 'components:\n  - features/one\n  - features/two\n' >>"$dir/repo/$K/manifests/kustomization.yaml"; expect 0 "$CHECK" "Checked $COMPONENTS components"
    cp "$dir/repo/$K/manifests/namespace.yaml" "$dir/repo/$K/manifests/features/two/extra.yaml"; expect 1 "$CHECK" "features/two does not use extra.yaml"
    rm "$dir/repo/$K/manifests/features/two/extra.yaml"
    feature two "cpu: 2"; expect 1 "$CHECK" "spec.config.resources.limits.cpu of Subscription is set by both"
    printf 'patches:\n  - patch: "{}"\n' | cat <(sed '/^patches/,$d' "$dir/repo/$K/manifests/features/one/kustomization.yaml") - >"$dir/one"
    mv "$dir/one" "$dir/repo/$K/manifests/features/two/kustomization.yaml"; expect 1 "$CHECK" "features/two needs its patches in files"
}
contract_outside() { edit "$K/manifests/kustomization.yaml" "  - namespace.yaml" "  - ../../../../governance/maas-operators/manifests"; expect 1 "$CHECK" "is outside $K/manifests"; }
contract_owner() {
    cp "$dir/repo/$K/manifests/namespace.yaml" "$dir/repo/$P/governance/maas-operators/manifests/"
    edit "$P/governance/maas-operators/manifests/kustomization.yaml" "  - subscription.yaml" "  - subscription.yaml
  - namespace.yaml"
    expect 1 "$CHECK" "Namespace openshift-kueue-operator belongs to both"
}
contract_cluster_kind() { edit "$K/manifests/namespace.yaml" "kind: Namespace" "kind: ClusterThing"; expect 1 "$CHECK" "ClusterThing openshift-kueue-operator in platform-kueue needs a namespace"; }
contract_permission() { edit "gitops/bootstrap/manifests/instance/controller-role.yaml" "    resources: [kuadrants]" "    resources: [others]"; expect 1 "$CHECK" "Argo CD may not write Kuadrant kuadrant-system/kuadrant for platform-maas-operators"; }
contract_version() { edit "$K/manifests/subscription.yaml" "$KUEUE" kueue-operator.v1.6.0; expect 1 "$CHECK" "must use the target in versions.yaml"; expect 1 "$APPROVE" "not valid"; unchanged; }
contract_build_name() { # The build must belong to the package, even where the names differ.
    edit "$P/observability/operators/manifests/tempo-subscription.yaml" "$TEMPO" tempo-product.v0.22.0-7; expect 1 "$CHECK" "The Subscription for tempo-product must use"
}
contract_automatic() { edit "$K/manifests/subscription.yaml" "Manual" "Automatic"; expect 1 "$CHECK" "Manual approval"; }
contract_untargeted() { edit "$K/manifests/subscription.yaml" "  name: kueue-operator
  source" "  name: web-terminal
  source"; expect 1 "$CHECK" "web-terminal in platform-kueue has no approved target"; }
contract_readme() { edit "$K/README.md" "## Limitations" "## Notes"; expect 1 "$CHECK" "has no section Limitations"; }
contract_executable() { chmod -x "$dir/repo/$P/governance/maas-operators/configure.sh"; expect 1 "$CHECK" "configure.sh is not executable"; }
contract_script() { echo 'if' >>"$dir/repo/$K/preflight.sh"; expect 1 "$CHECK" "preflight.sh has a syntax error"; }

all="take_over take_over_refused registry_link contract_graph contract_scripts gateway no_authorino database gpu_capacity gpu_changed contract_permission fresh rerun all_three no_istio foreign_class console_plugin console_forbidden console_missing contract_executable contract_build_name observability one_approval dependency dependency_fails interrupted pinned upgrade update_available bootstrap_failed bootstrap_pending
    no_cert_manager no_storage open_data_hub unpublished never_committed moved_application not_fetched no_github foreign_application foreign_namespace foreign_tracking installed_elsewhere
    wrong_server unreadable conflict sync_error old_revision operand approval_errors approval_errors_synced mixed_plan listed_plan csv_failed no_plan no_api arguments validate_absent validate_waiting
    plan_evidence settings_sync settings_source settings_metadata settings_allowed tracking_identity tracking_missing plan_unrelated plan_shared plan_changed plan_tracking plan_synced_error controller_missing controller_stopped controller_updating one_controller_missing observability_updates partly_installed leftover_build dependency_stopped
    conditions subscription_drift missing_resource registered_again managed_application validate_restarting validate_drift validate_branch validate_degraded validate_behind validate_unreadable contract contract_descriptor contract_missing
    contract_cycle contract_duplicate contract_demo contract_inventory contract_application contract_path contract_misplaced contract_rendered contract_overlay contract_unused contract_features contract_outside contract_owner
    contract_cluster_kind contract_version contract_automatic contract_untargeted contract_readme contract_script"
# Helpers are functions too, so only the names above count as scenarios.
# shellcheck disable=SC2086
known=" $(echo $all) "
for flow; do [[ $known == *" $flow "* ]] || { echo "No scenario is named $flow"; exit 1; }; done
if (($#)); then all=$*; fi
for flow in $all; do declare -F "$flow" >/dev/null || { echo "Scenario $flow is not defined"; exit 1; }; done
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
