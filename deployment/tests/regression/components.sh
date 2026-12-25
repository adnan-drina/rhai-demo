#!/usr/bin/env bash
# Offline tests of deployment/deploy.sh after the bootstrap, of the steps and of the component check. A fake oc imitates OLM, Argo CD and its ApplicationSet controller.
# Usage: bash .agents/tools/check-harness.sh --targeted components [<scenario>...]
# Side effects: temporary files only, removed on exit. Never contacts a cluster or GitHub. Exit codes: 0 passed, 1 failed.
# The simulation encodes our reading of the products. Only a live run can confirm their real behavior.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." >/dev/null && pwd -P)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/rhai-components-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# ---- Clients. These come first on PATH, so the real oc and git are never used. ----

mkdir -p "$tmp/bin"
for tool in bash cat cut date diff dirname grep head jq mktemp openssl paste rm sed sleep tail tee tr; do ln -s "$(type -P "$tool")" "$tmp/bin/$tool"; done
printf '#!/bin/bash\nexec %q --disable-gems "$@"\n' "$(type -P ruby)" >"$tmp/bin/ruby"
# The published commit is 7, repeated. Files named in "unpublished" differ from it. With a directory "revisions", each commit has its own files there,
# "log" lists them in order and "main" names the published one. With a file "real-git", which names the published commit, the checkout is a real repository.
cat >"$tmp/bin/git" <<'GIT'
#!/bin/bash
if [[ -e $FIXTURE/real-git ]]; then
    if [[ $1 == ls-remote ]]; then printf '%s\trefs/heads/main\n' "$(<"$FIXTURE/real-git")"; exit; fi
    # Any Git may cache here, as the one of Xcode does. That is its own directory, so the one of the deployment keeps only what the deployment leaves.
    mkdir -p "$FIXTURE/git-cache"; export TMPDIR="$FIXTURE/git-cache"; : >"$TMPDIR/cache"
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 exec REAL_GIT "$@"
fi
[[ $1 != -C ]] || { checkout=$2; shift 2; }
if [[ $1 == ls-remote && $3 == refs/tags/* ]]; then
    tag=${3#refs/tags/}; [[ ! -e $FIXTURE/tags ]] || sed -n "s|^${tag%^\{\}} \([0-9a-f]*\)\$|\1	$3|p" "$FIXTURE/tags"; exit
fi
if [[ -d $FIXTURE/revisions ]]; then
    cd "$FIXTURE/revisions"
    case "$1" in
        ls-remote) printf '%s\trefs/heads/main\n' "$(<main)"; exit ;;
        cat-file) at=${3%^\{commit\}}; [[ -e ${at/://} ]]; exit ;;
        merge-base) sed "/^$4$/q" log | grep -qx "$3"; exit ;;
        diff) commit=$4; shift 5; for part; do [[ $part == :* || ! -e $commit/$part && ! -e $checkout/$part ]] || diff -r "$commit/$part" "$checkout/$part" >/dev/null 2>&1 || echo "$part"; done; exit ;;
        ls-files) exit ;;
    esac
fi
case "$1" in
    ls-remote) [[ ! -e $FIXTURE/no-github ]] || exit 128; printf '%040d\trefs/heads/main\n' 7 ;;
    cat-file) [[ ! -e $FIXTURE/not-fetched ]] ;;
    diff) [[ ! -e $FIXTURE/unpublished ]] || cat "$FIXTURE/unpublished" ;;
    ls-files) ;;
    merge-base) [[ ! -e $FIXTURE/local-commit ]] ;;
    *) echo "git $*" >>"$FIXTURE/violations"; exit 99 ;;
esac
GIT
sed "s|REAL_GIT|$(type -P git)|" "$tmp/bin/git" >"$tmp/git" && mv "$tmp/git" "$tmp/bin/git"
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
         "cluster-observability-operator" => %w[monitoringstacks.monitoring.rhobs thanosqueriers.monitoring.rhobs servicemonitors.monitoring.rhobs perses.perses.dev persesdashboards.perses.dev persesdatasources.perses.dev uiplugins.observability.openshift.io],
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
  # Patches and transformers of a plain kustomization.
  (k["patches"] || []).reject { |p| p["target"] }.each do |p|
    want = YAML.safe_load(File.read("#{dir}/#{p["path"]}"))
    at = resources.index { |x| x["kind"] == want["kind"] && x["metadata"]["name"] == want["metadata"]["name"] }
    if want.delete("$patch") == "delete" then resources.delete_at(at) else resources[at] = merge(resources[at], want) end
  end
  k["commonAnnotations"].to_h.each { |name, value| resources.each { |x| (x["metadata"]["annotations"] ||= {})[name] = value } }
  # A stage appends to the list of its ApplicationSet, or gives an earlier component another directory.
  (k["patches"] || []).select { |p| p["target"] }.each do |p|
    list = resources.find { |r| r["kind"] == p["target"]["kind"] }["spec"]["generators"][0]["list"]["elements"]
    YAML.safe_load(File.read("#{dir}/#{p["path"]}")).each do |op|
      place = op["path"][%r{\A/spec/generators/0/list/elements/(-|\d+/(name|path))\z}, 1] or abort "unknown patch #{op}"
      index, field = place.split("/")
      case op["op"]
      when "add" then list << op["value"]
      when "test" then abort "testing value #{op["path"]} failed" unless list[index.to_i][field] == op["value"]
      when "replace" then list[index.to_i][field] = op["value"]
      else abort "unknown patch #{op}"
      end
    end
  end
  resources
end

# What the ApplicationSet controller of Argo CD 3.6 does: it adopts an Application without an owner in place, replaces its settings and restores them later.
def generate
  R.values.select { |r| r["kind"] == "ApplicationSet" }.each do |set|
    name, spec = set["metadata"]["name"], set["spec"]
    elements = spec["generators"][0]["list"]["elements"]
    stop = S["faults"].find { |f| f.start_with?("generated-") }
    refused = nil
    elements.first(stop ? stop.split("-")[1].to_i : elements.size).each do |element|
      id = key("Application", "openshift-gitops", element["name"])
      R[id] ||= { "kind" => "Application", "metadata" => { "namespace" => "openshift-gitops", "name" => element["name"] } }
      meta = R[id]["metadata"]
      next refused = element["name"] if meta["ownerReferences"].to_a.any? { |o| o["controller"] && o["name"] != name }
      meta["ownerReferences"] = [{ "kind" => "ApplicationSet", "name" => name, "controller" => true }]
      meta["labels"] = spec["template"]["metadata"]["labels"]
      meta["annotations"] = (meta["annotations"] || {}).slice("argocd.argoproj.io/refresh")
      meta["finalizers"] = spec.dig("syncPolicy", "preserveResourcesOnDeletion") ? [] : ["resources-finalizer.argocd.argoproj.io"]
      R[id]["spec"] = JSON.parse(JSON.generate(spec["template"]["spec"]).gsub("{{ .path }}", element["path"]))
    end
    gone = R.select { |_, r| r["kind"] == "Application" && r.dig("metadata", "ownerReferences").to_a.any? { |o| o["name"] == name } && elements.none? { |e| e["name"] == r["metadata"]["name"] } }.keys
    gone.each { |id| R.delete(id) } unless spec.dig("syncPolicy", "applicationsSync") == "create-update"
    done = !stop && !refused
    set["status"] = { "conditions" => [{ "type" => "ErrorOccurred", "status" => refused ? "True" : "False", "message" => "https://api.demo.invalid:6443" }, { "type" => "ResourcesUpToDate", "status" => done ? "True" : "False" }] }
  end
end
# What Argo CD and OLM would do after each write.
def reconcile
  generate
  R.values.select { |r| r["kind"] == "Application" && r.dig("spec", "project") == "rhai-demo" }.each do |app|
    id = app["metadata"]["name"]
    if fault?("sync-error")
      app["status"] = { "sync" => { "status" => "OutOfSync" }, "conditions" => [{ "type" => "SyncError", "message" => "https://api.demo.invalid:6443" }] }
      next
    end
    revision = app["spec"]["source"]["targetRevision"]
    revision = format("%040d", fault?("old-revision") ? 6 : 7) if revision == "refs/heads/main"
    revision = File.read("#{FIX}/real-git").strip if File.exist?("#{FIX}/real-git")
    source = REPO
    if File.directory?("#{FIX}/revisions")
      revision = File.read("#{FIX}/revisions/main").strip if app["spec"]["source"]["targetRevision"] == "refs/heads/main"
      source = "#{FIX}/revisions/#{revision}"
      # Argo CD keeps what it created when it cannot read the source, but it no longer restores changes.
      if !File.directory?("#{source}/#{app["spec"]["source"]["path"]}") || fault?("no-source-#{id}")
        app["status"] = (app["status"] || {}).merge("sync" => { "status" => "Unknown" }, "conditions" => [{ "type" => "ComparisonError", "message" => "app path does not exist at https://api.demo.invalid:6443" }])
        next
      end
    end
    pending = -> { R.values.any? { |r| r["kind"] == "Subscription" && r.dig("metadata", "annotations", "argocd.argoproj.io/tracking-id").to_s.start_with?("#{id}:") && !r.dig("status", "installedCSV") } }
    wave = ->(r) { r.dig("metadata", "annotations", "argocd.argoproj.io/sync-wave").to_i }
    resources = rendered("#{source}/#{app["spec"]["source"]["path"]}").sort_by.with_index { |r, i| [wave.call(r), i] }
    # Argo CD starts a later wave only when the Operators of the first one are installed.
    waits = resources.any? do |want|
      break true if wave.call(want) > 0 && pending.call
      meta = want["metadata"]
      group = want["apiVersion"].include?("/") ? want["apiVersion"].split("/")[0] : ""
      id_key = key(want["kind"], meta["namespace"], meta["name"])
      required = want.dig("metadata", "annotations", "rhai-demo/required-apis").to_s.split
      R[id_key] = merge(R[id_key] || {}, want)
      R[id_key]["metadata"]["annotations"] = { "argocd.argoproj.io/installation-id" => "rhai-demo",
        "argocd.argoproj.io/tracking-id" => "#{fault?("copied-tracking") ? "other" : id}:#{group}/#{want["kind"]}:#{meta["namespace"]}/#{meta["name"]}" }
      olm(R[id_key]) if want["kind"] == "Subscription"
      if want["kind"] == "GatewayClass" && !fault?("no-istio")
        R[id_key]["status"] = { "conditions" => %w[Accepted ControllerInstalled CRDsReady].map { |t| { "type" => t, "status" => "True" } } }
      end
      ready = ->(type) { { "status" => { "conditions" => [{ "type" => type, "status" => "True" }] } } }
      if %w[DSCInitialization DataScienceCluster].include?(want["kind"]) # OpenShift AI installs its components and their APIs.
        R[id_key]["status"] = { "phase" => "Ready", "conditions" => [{ "type" => "Ready", "status" => "True" }, { "type" => "TrainerReady", "status" => "False", "reason" => "Removed" }] }
        required.each { |api| put("CustomResourceDefinition", nil, api, "status" => { "conditions" => [{ "type" => "Established", "status" => "True" }] }) }
      elsif want["kind"] == "Operand"
        R[id_key] = merge(R[id_key], ready.call("Available"))
      elsif want["kind"] == "Kuadrant" # Its Operator creates Authorino, without TLS.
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
  put("ClusterServiceVersion", ns, pin, "spec" => { "customresourcedefinitions" => { "owned" => APIS.fetch(name).map { |api| { "name" => api } } }, "install" => { "spec" => { "deployments" => workloads.map { |w| { "name" => w } } } } },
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
  names = args.drop(2).take_while { |a| !a.start_with?("-") }
  if names.size > 1 || kinds == ["customresourcedefinitions"]
    puts JSON.generate("items" => names.map { |n| R[key("CustomResourceDefinition", nil, n)] }.compact)
  elsif names.any?
    # These appear after the first checks, when a deployment reads the InstallPlan to approve it.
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
    File.write("#{FIX}/violations", "applied a #{want["kind"]}\n", mode: "a") unless want["kind"] == "ApplicationSet" || (want["kind"] == "MachineSet" && want["spec"]["replicas"] == 0)
    id = key(want["kind"], want["metadata"]["namespace"], want["metadata"]["name"])
    R[id] = merge(R[id] || {}, want)
  end
  reconcile
  save
when "poll" # Not a command of oc: Argo CD looks at Git.
  reconcile
  save
when "release" # Not used by the scripts: someone deletes the ApplicationSet. Its finalizer and create-update make the controller let the Applications go.
  set = R.delete("ApplicationSet/openshift-gitops/enterprise-ai-platform")
  keeps = set["metadata"]["finalizers"].to_a.any? && set.dig("spec", "syncPolicy", "applicationsSync") == "create-update"
  R.select { |_, r| r["kind"] == "Application" }.each { |id, r| keeps ? r["metadata"].delete("ownerReferences") : R.delete(id) }
  save
when "exec" # Keycloak in its pod. It knows the users in the file "users" and notes for whom it got which password.
  call = args.drop(args.index("--") + 1)
  File.write("#{FIX}/violations", "a password in an argument\n", mode: "a") if args.join(" ").include?("synthetic")
  if call.join(" ").include?("get users") then puts JSON.generate(File.exist?("#{FIX}/users") && File.read("#{FIX}/users").include?(call.last) ? [{ "username" => call.last }] : [])
  else user = JSON.parse(STDIN.read); File.write("#{FIX}/users", "#{user["username"]} #{user["credentials"][0]["value"]}\n", mode: "a") end
when "adm"
  R[key("Group", nil, args[3])]["users"] = [args[4]]
  save
when "scale" # Machines and their nodes follow at once. A pod that holds a GPU goes with its model.
  want = args.find { |a| a.start_with?("--replicas=") }.split("=")[1].to_i
  set = R.fetch(key("MachineSet", flag(args, "-n"), args[2]))
  set["spec"]["replicas"] = want
  set["status"] = { "replicas" => want, "readyReplicas" => want }
  R.delete_if { |_, r| r["kind"] == "Machine" } unless fault?("stuck-machine")
  put("Machine", flag(args, "-n"), "#{args[2]}-x1", "metadata" => { "labels" => { "machine.openshift.io/cluster-api-machineset" => args[2] } },
      "status" => fault?("refused-machine") ? { "phase" => "Failed" } : { "phase" => "Running", "nodeRef" => { "name" => "gpu" } }) if want > 0
  R.delete("Node//gpu")
  put("Node", nil, "gpu", "metadata" => { "labels" => { "cluster-api/accelerator" => "x" } }, "status" => { "allocatable" => { "nvidia.com/gpu" => "1" }, "conditions" => [{ "type" => "Ready", "status" => "True" }] }) if want > 0
  save
when "create" # The credentials of a database, once.
  want = JSON.parse(STDIN.read)
  File.write("#{FIX}/violations", "created a #{want["kind"]}\n", mode: "a") unless want["kind"] == "Secret"
  id = key(want["kind"], want["metadata"]["namespace"], want["metadata"]["name"])
  die "AlreadyExists" if R[id]
  R[id] = want
  want["data"] = want["stringData"].transform_values { |v| [v].pack("m0") } if want["stringData"]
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
mkdir -p "$base/repo/deployment" "$base/repo/gitops" "$base/private"
cp -R "$root/deployment/bootstrap" "$base/repo/deployment/"; cp -R "$root/gitops/platform" "$base/repo/gitops/"
# select_stages <repo> "<stage> <ID>..."...: give a checkout these stages, and only the components that they select. Fewer renders keep each run short.
# Components come from this repository unless the checkout still has them.
SELECTED=$(cat "$root"/gitops/platform/argocd/overlays/*/applications.yaml | sed -nE 's/^    (name|path): //p' | paste -d ' ' - -)
P=gitops/platform
select_stages() {
    local repo=$1 line name id path previous=../../base keep=" "
    shift
    rm -rf "$repo/$P/argocd/overlays"
    for line; do
        name=${line%% *}; mkdir -p "$repo/$P/argocd/overlays/$name"
        printf 'resources:\n  - %s\npatches:\n  - path: applications.yaml\n    target:\n      kind: ApplicationSet\n' "$previous" >"$repo/$P/argocd/overlays/$name/kustomization.yaml"
        for id in ${line#* }; do
            path=$(sed -n "s/^$id //p" <<<"$SELECTED"); keep="$keep${path%/*} "
            printf -- '- op: add\n  path: /spec/generators/0/list/elements/-\n  value:\n    name: %s\n    path: %s\n' "$id" "$path" >>"$repo/$P/argocd/overlays/$name/applications.yaml"
            if [[ ! -d $repo/$path ]]; then
                mkdir -p "$repo/${path%/*}"
                cp -R "$root/${path%/*}/." "$repo/${path%/*}/"
                # Synthetic stages start from the original source and add their own overlays.
                rm -rf "$repo/${path%/*}/overlays"
            fi
        done
        previous=../$name
    done
    for path in "$repo/$P"/{components,cluster-configs,models}/*/; do path=${path%/}; [[ $keep == *" ${path#"$repo"/} "* ]] || rm -rf "$path"; done
    [[ "$*" == *platform-rhoai-core* ]] || rm -rf "$repo/$P/components/openshift-ai/instance"
    all_steps "$repo"
    # A step without its component is a finding, so only the selected components keep theirs.
    ruby -E UTF-8 -e 'keep = ARGV[1..-1].map { |id| id.tr("-", "_") }
        Dir["#{ARGV[0]}/deployment/{lib/*,tests/functional}/*.sh"].each do |f|
          text = File.read(f)
          kept = text.gsub(/^(?:#[^\n]*\n)*(?:preflight|configure|validate|test)_(\w+)\(\) \{\n.*?^\}\n/m) { |step| keep.include?($1) || $1 == "bootstrap" ? step : "" }
          if f.include?("/functional/") && !kept.include?("() {") then File.delete(f) elsif kept != text then File.write(f, kept) end
        end' "$repo" $(printf '%s ' "$@")
}
# all_steps <repo>: the steps of every component, also of those that the checkout leaves out.
all_steps() {
    rm -rf "$1/deployment/lib/platform" "$1/deployment/tests"; mkdir -p "$1/deployment/tests"
    cp -R "$root/deployment/lib/platform" "$1/deployment/lib/"; cp -R "$root/deployment/tests/functional" "$1/deployment/tests/"
}
cp -R "$root"/deployment/{deploy.sh,lib,commands,environments} "$base/repo/deployment/"
select_stages "$base/repo" "01-kueue platform-kueue"
cp "$root/versions.yaml" "$base/repo/"
printf 'OPENSHIFT_API_URL=https://api.demo.invalid:6443\nOPENSHIFT_ADMIN_USER=demo-operator\n' >"$base/repo/.env"
printf '#!/bin/bash\nexit "$(cat "$FIXTURE/bootstrap")"\n' >"$base/repo/deployment/commands/validate-bootstrap.sh"
echo 0 >"$base/bootstrap"
: >"$base/calls"
jq -n '{server: "https://api.demo.invalid:6443", faults: [], resources: ([
    {kind: "ArgoCD", metadata: {namespace: "openshift-gitops", name: "openshift-gitops"}, status: {phase: "Available"}},
    ("cert-manager", "cert-manager-webhook", "cert-manager-cainjector" | {kind: "Deployment", metadata: {namespace: "cert-manager", name: .}, status: {availableReplicas: 1}}),
    {kind: "Console", metadata: {name: "cluster"}, spec: {plugins: ["monitoring-plugin", "gitops-plugin"]}},
    {kind: "StorageClass", provisioner: "ebs.csi.aws.com", metadata: {name: "gp3-csi", annotations: {"storageclass.kubernetes.io/is-default-class": "true"}}}
    ] | map({key: "\(.kind)/\(.metadata.namespace // "")/\(.metadata.name)", value: .}) | from_entries)}' >"$base/state.json"

# ---- Runner ----

KUEUE=kueue-operator.v1.5.1 RHCL=rhcl-operator.v1.5.3 RHOAI=rhods-operator.3.6.0
COO=cluster-observability-operator.v1.5.8 OTEL=opentelemetry-operator.v0.158.0-202612181007 TEMPO=tempo-operator.v0.22.0-7
ST=$P/argocd/overlays RUN=deployment/deploy.sh
D="$RUN apply --stage" SHOW="$RUN plan"
DEPLOY="$D 01-kueue"
VALIDATE="$RUN validate --component platform-kueue"
STAGE="$RUN validate 01-kueue"
APPROVE="$DEPLOY --approve-install-plan $KUEUE"
CHECK=deployment/commands/check-components.sh STEP=deployment/commands/step.sh
FOUR="platform-kueue platform-maas-operators platform-rhoai-operator platform-observability-operators"
# stages "<stage> <ID>..."...: the same for this scenario.
stages() { select_stages "$dir/repo" "$@"; }

# left_files: whether the deployment left anything in its temporary directory. Nothing is excepted.
left_files() { [[ -n $(ls -A "$dir/private") ]]; }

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
        if left_files; then errors="$errors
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
    (cd "$dir/repo" && exec env -i PATH="$tmp/bin:/bin" TMPDIR="$dir/private" FIXTURE="$dir" BOOTSTRAP_POLL_SECONDS=0.1 BOOTSTRAP_WAIT_SECONDS="${limit:-60}" bash $command) >"$dir/out" 2>&1 || code=$?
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
K=$P/components/redhat-build-of-kueue
LINK=$P/components/redhat-connectivity-link
APP='.resources["Application/openshift-gitops/platform-kueue"]' SET='.resources["ApplicationSet/openshift-gitops/enterprise-ai-platform"]'
SUB='.resources["Subscription/openshift-kueue-operator/kueue-operator"]'
PLAN='.resources["InstallPlan/openshift-kueue-operator/install-kueue-operator-v1-5-1"]'
CONTROLLER='.resources["Deployment/openshift-kueue-operator/kueue-operator-controller"]'
save() { cp "$dir/state.json" "$dir/saved"; }
restore() { cp "$dir/saved" "$dir/state.json"; }
is() { jq -e "$1" "$dir/state.json" >/dev/null || errors="$errors
    expected $1"; }

# needs <key> <key>: the first needs the second in the protected graph.
needs() { edit "$P/ARCHITECTURE.md" "    RHOAI --> CORE" "    RHOAI --> CORE
    $2 --> $1"; }

# ---- Deploy ----

fresh() {
    expect 0 "$SHOW 01-kueue" "Would create Application platform-kueue" "platform-kueue installs $KUEUE" "cert-manager, its webhook"; unchanged
    expect 2 "$DEPLOY" "waits for approval to install $KUEUE" "--approve-install-plan $KUEUE" "!Approved"
    if grep -q '^patch' "$dir/calls"; then errors="$errors
    approved without permission"; fi
    expect 0 "$APPROVE" "Approved InstallPlan" "Synced and Healthy at 000000000000" "$KUEUE is installed and available" "The cluster serves the 1 API(s) of $KUEUE" "The cluster serves the 1 API(s) of kueue-operator that the platform requires"
}
rerun() {
    expect 0 "$APPROVE"; cp "$dir/state.json" "$dir/first"
    expect 0 "$DEPLOY" "!Approved" "!PENDING"
    cmp -s "$dir/first" "$dir/state.json" || errors="$errors
    a rerun changed the cluster"
    mark; expect 0 "$SHOW 01-kueue" "Unchanged: Application platform-kueue" "!Would"; unchanged
}
all_four() { # One stage starts its components together, and each Operator needs its own approval.
    stages "01-operators $FOUR"
    expect 0 "$D 01-operators --approve-install-plan $KUEUE --approve-install-plan $RHCL --approve-install-plan $RHOAI --approve-install-plan $COO --approve-install-plan $OTEL --approve-install-plan $TEMPO" \
        "$KUEUE is installed" "$RHCL is installed" "$RHOAI is installed" "One default storage class" "The cluster serves the 5 API(s) of rhcl-operator" "The ApplicationSet enterprise-ai-platform matches 01-operators"
    expect 0 "$RUN validate 01-operators" "The ApplicationSet enterprise-ai-platform matches 01-operators" "$RHCL is installed" "$RHOAI is installed" "$TEMPO is installed"
}
no_istio() {
    stages "01-link platform-maas-operators"; fault no-istio
    limit=25 expect 2 "$D 01-link --approve-install-plan $RHCL" "GatewayClass openshift-default is not ready (no status that this check knows)" "Stopped at platform-maas-operators"
}
foreign_class() {
    stages "01-link platform-maas-operators"
    state '.resources["GatewayClass//openshift-default"] = {kind: "GatewayClass", metadata: {name: "openshift-default"}}'
    expect 1 "$D 01-link --approve-install-plan $RHCL" "GatewayClass openshift-default exists, but platform-maas-operators did not create it"; unchanged
}
plugins() { jq -e --argjson want "$1" '.resources["Console//cluster"].spec.plugins == $want' "$dir/state.json" >/dev/null || errors="$errors
    wrong console plugins"; }
console_plugin() { # Appended once, after the entries of other Operators.
    local maas="$D 01-link" all='["monitoring-plugin", "gitops-plugin", "kuadrant-console-plugin"]'
    stages "01-link platform-maas-operators"
    expect 0 "${maas/apply --stage/plan}" "Would enable the console plugin kuadrant-console-plugin"; unchanged
    expect 0 "$maas --approve-install-plan $RHCL" "The console plugin kuadrant-console-plugin is enabled"; plugins "$all"
    expect 0 "$maas"; plugins "$all"; expect 0 "${maas/apply --stage/plan}" "!Would"
    state '.resources["Console//cluster"].spec.plugins = ["monitoring-plugin", "gitops-plugin"]'; mark
    expect 1 "$RUN validate --component platform-maas-operators" "kuadrant-console-plugin is disabled"; unchanged
    expect 0 "$maas"; plugins "$all"
}
console_forbidden() { stages "01-link platform-maas-operators"; fault console-forbidden; expect 1 "$D 01-link --approve-install-plan $RHCL" "could not be enabled" "platform-maas-operators could not be configured"; }
console_missing() { stages "01-link platform-maas-operators"; fault no-plugin; limit=25 expect 1 "$D 01-link --approve-install-plan $RHCL" "did not provide the console plugin"; }
observability() { # Three Operators in one component. Two of them name their builds differently from their package.
    local obs="$D 01-observability"
    stages "01-observability platform-observability-operators"
    expect 0 "${obs/apply --stage/plan}" "installs $COO" "installs $OTEL" "installs $TEMPO"; unchanged
    expect 2 "$obs --approve-install-plan $COO --approve-install-plan $TEMPO" "$COO" "waits for approval to install $OTEL"
    expect 0 "$obs --approve-install-plan $OTEL --approve-install-plan $TEMPO" "$COO is installed and available" "$OTEL is installed and available" "$TEMPO is installed and available" \
        "The cluster serves the 7 API(s) of cluster-observability-operator that the platform requires" "The cluster serves the 1 API(s) of tempo-product that the platform requires"
    state '.resources["InstallPlan/openshift-opentelemetry-operator/later"] = {kind: "InstallPlan", metadata: {namespace: "openshift-opentelemetry-operator", name: "later"}, spec: {approved: false, clusterServiceVersionNames: ["opentelemetry-operator.v0.159.0-1"]}}'
    expect 0 "$RUN validate --component platform-observability-operators" "Update available and not approved: opentelemetry-operator.v0.159.0-1"
}
one_approval() { # Approving one build must not approve another.
    stages "01-two platform-kueue platform-maas-operators"
    expect 2 "$D 01-two --approve-install-plan $KUEUE" "$KUEUE is installed" "waits for approval to install $RHCL"
}
dependency() { # Kueue stands in for a component that needs the OpenShift AI Operator. Nothing starts before the earlier stage is deployed and ready.
    stages "01-ai platform-rhoai-operator" "02-kueue platform-kueue"; needs KUEUE RHOAI
    local all="$D 02-kueue --approve-install-plan $KUEUE --approve-install-plan $RHOAI"
    expect 0 "$SHOW 02-kueue" "Stages in this order: 01-ai, 02-kueue"
    expect 2 "$all" "Earlier stages are not deployed: platform-rhoai-operator" "Deploy them first"; unchanged
    expect 2 "$D 01-ai" "waits for approval to install $RHOAI"; mark
    expect 2 "$all" "$RHOAI is not installed yet" "platform-rhoai-operator is not ready, so nothing new was started"; unchanged; is "$APP == null"
    expect 0 "$D 01-ai --approve-install-plan $RHOAI" "$RHOAI is installed"
    expect 0 "$SHOW 02-kueue" "Unchanged: Application platform-rhoai-operator" "Would create Application platform-kueue" "!Earlier stages"
    expect 0 "$D 02-kueue --approve-install-plan $KUEUE" "$KUEUE is installed" "Checked in this run, unchanged, Synced and Healthy"
    # The later stage keeps the earlier one. Going back to it would stop updates of what the later stage added.
    is "$SET.spec.generators[0].list.elements | map(.name) == [\"platform-rhoai-operator\", \"platform-kueue\"]"; mark
    expect 1 "$D 01-ai" "The cluster is at a later stage, which also deploys or changes platform-kueue"; expect 1 "$SHOW 01-ai" "at a later stage"; unchanged
    expect 1 "$RUN validate 01-ai" "The ApplicationSet enterprise-ai-platform differs from 01-ai"; expect 0 "$RUN validate 02-kueue"
}
dependency_fails() {
    stages "01-ai platform-rhoai-operator" "02-kueue platform-kueue"; needs KUEUE RHOAI; fault csv-failed
    expect 1 "$D 01-ai --approve-install-plan $RHOAI" "$RHOAI failed to install"; mark
    expect 1 "$D 02-kueue --approve-install-plan $KUEUE" "platform-rhoai-operator is not ready, so nothing new was started"; unchanged; is "$APP == null"
}
interrupted() { # The Application was registered, and the run stopped before approval.
    expect 2 "$DEPLOY"; expect 0 "$APPROVE" "$KUEUE is installed"
}
pinned() { # A temporary pin. It is never a release, and nobody mistakes it for main.
    local sha; sha=$(printf 'a%.0s' {1..40})
    touch "$dir/local-commit"; expect 1 "$APPROVE --revision $sha" "Commit aaaaaaaaaaaa is not on the published main"; unchanged; rm "$dir/local-commit"
    touch "$dir/no-github"; expect 2 "$APPROVE --revision $sha" "could not be read"; unchanged; rm "$dir/no-github"
    expect 0 "$APPROVE --revision $sha" "Commit aaaaaaaaaaaa is a temporary pin and no release" "Synced and Healthy at aaaaaaaaaaaa" "!published release"
    expect 0 "$STAGE --revision $sha" "temporary pin and no release" "Every Application follows commit aaaaaaaaaaaa"
    expect 1 "$STAGE" "follows commit aaaaaaaaaaaa, and this run expects main" "Mixed revisions. These Applications do not follow main: platform-kueue"
    expect 1 "$VALIDATE" "Application platform-kueue follows commit aaaaaaaaaaaa, and this run expects main"
    expect 0 "$SHOW 01-kueue" "Would update Application platform-kueue from $K/operator at $sha to $K/operator at refs/heads/main"
    expect 0 "$DEPLOY" "Synced and Healthy at 000000000000"; expect 0 "$STAGE" "Every Application follows main" # The way back.
}
release() { # Only an annotated and published tag is a release. It resolves to the commit that the ApplicationSet follows.
    local sha tag=rhocp-5.0-rhoai-3.6-r1; sha=$(printf 'a%.0s' {1..40})
    expect 1 "$DEPLOY --revision $tag" "$tag is not a published release"; unchanged # Missing, or a plain tag without a commit behind it.
    for tag in v1 rhocp-5.0-rhoai-3.6 rhocp-5.0-rhoai-3.6-r0 aaaaaaaaaaaa main refs/heads/main; do expect 1 "$DEPLOY --revision $tag" "do not fit together"; expect 1 "$STAGE --revision $tag" "do not fit together"; done
    tag=rhocp-5.0-rhoai-3.6-r1; echo "$tag $sha" >"$dir/tags"
    touch "$dir/local-commit"; expect 1 "$APPROVE --revision $tag" "is not on the published main"; unchanged; rm "$dir/local-commit"
    expect 0 "$APPROVE --revision $tag" "$tag is a published release at commit aaaaaaaaaaaa" "Synced and Healthy at aaaaaaaaaaaa" "!temporary pin"
    is "$SET.spec.template.spec.source.targetRevision == \"$sha\""
    expect 0 "$STAGE --revision $tag" "$tag is a published release" "Every Application follows commit aaaaaaaaaaaa"; expect 1 "$STAGE" "this run expects main"
}
mixed_revisions() { # Each Application is healthy at its own commit. Together they are no stage, profile or release.
    local sha tag=rhocp-5.0-rhoai-3.6-r1 check="$RUN validate 01-two" two='.resources["Application/openshift-gitops/platform-maas-operators"]' other
    sha=$(printf 'a%.0s' {1..40}) other=$(printf 'b%.0s' {1..40}); echo "$tag $sha" >"$dir/tags"
    stages "01-two platform-kueue platform-maas-operators"
    expect 0 "$D 01-two --approve-install-plan $KUEUE --approve-install-plan $RHCL --revision $tag"; expect 0 "$check --revision $tag"; save
    state "$two.spec.source.targetRevision = \"$other\" | $two.status.sync.revision = \"$other\""
    for at in "$check" "$check --deployed" "${check/validate/test}"; do
        [[ $at != *test* ]] || printf 'test_platform_kueue() {\n    exit 0\n}\n' >"$dir/repo/deployment/tests/functional/platform-kueue.sh"
        [[ $at != *test* ]] || printf '\n[test](/deployment/tests/functional/platform-kueue.sh)\n' >>"$dir/repo/$K/README.md"
        expect 1 "$at --revision $tag" "Mixed revisions. These Applications do not follow commit aaaaaaaaaaaa: platform-maas-operators" "Application platform-maas-operators follows commit bbbbbbbbbbbb, and this run expects commit aaaaaaaaaaaa" "!Ready:" "!Deployed." "!Validated"
    done
    expect 1 "$RUN validate --component platform-maas-operators --revision $tag" "follows commit bbbbbbbbbbbb"
    # The other checks still run, so the state can be diagnosed.
    expect 1 "$check --revision $tag" "$KUEUE is installed" "$RHCL is installed"
    # While the controller still works on it, the same difference is a delay.
    state "$SET.status.conditions[1].status = \"False\""; expect 2 "$check --revision $tag" "has not moved these Applications to commit aaaaaaaaaaaa yet: platform-maas-operators" "!FAIL"
    # The right target, but an older commit.
    restore; state "$two.status.sync.revision = \"$other\""; expect 2 "$check --revision $tag" "have not reconciled commit aaaaaaaaaaaa yet: platform-maas-operators" "!FAIL" "!Ready:"
    # Following main while the ApplicationSet is pinned.
    restore; state "$two.spec.source.targetRevision = \"refs/heads/main\""; expect 1 "$check --revision $tag" "Mixed revisions" "follows main, and this run expects commit aaaaaaaaaaaa"
    restore; state "$SET.spec.template.spec.source.targetRevision = \"$other\""; expect 1 "$check --revision $tag" "The ApplicationSet enterprise-ai-platform follows commit bbbbbbbbbbbb, and this run expects commit aaaaaaaaaaaa"
    restore; expect 0 "$D 01-two --revision $tag" # A rerun restores the intended state.
    expect 0 "$check --revision $tag"
}
upgrade() {
    expect 0 "$APPROVE"; edit "$K/operator/subscription.yaml" "$KUEUE" kueue-operator.v1.5.9
    expect 1 "$APPROVE" "No component of this deployment pins $KUEUE"
    expect 1 "$VALIDATE" "OLM reports $KUEUE"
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
no_storage() { state 'del(.resources["StorageClass//gp3-csi"])'; stages "01-ai platform-rhoai-operator"; expect 1 "$D 01-ai" "found 0"; unchanged; }
open_data_hub() {
    state '.resources["Subscription/odh/odh"] = {kind: "Subscription", metadata: {namespace: "odh", name: "odh"}, spec: {name: "opendatahub-operator"}}'
    stages "01-ai platform-rhoai-operator"
    expect 1 "$D 01-ai" "Open Data Hub is installed"; unchanged
}
unpublished() {
    echo "$K/operator/namespace.yaml" >"$dir/unpublished"; expect 0 "$SHOW 01-kueue" "is not published as shown here" "Different: $K/operator/namespace.yaml"
    expect 1 "$APPROVE" "differs from commit 000000000000, which Argo CD reads: $K/operator/namespace.yaml"; unchanged
}
publication() { # Whatever decides about a deployment must be in the published commit, tracked or not. This checkout is a real Git repository.
    local change file who git="$tmp/bin/git -C $dir/repo -c user.name=test -c user.email=test@example.invalid" next=$ST/02-link
    printf '.env\n*.log\n' >"$dir/repo/.gitignore"; : >"$dir/real-git"
    record() { FIXTURE="$dir" $git add -A && FIXTURE="$dir" $git commit -qm "$1"; }
    FIXTURE="$dir" $git init -q; record published; FIXTURE="$dir" $git rev-parse HEAD >"$dir/real-git"
    expect 0 "$SHOW 01-kueue" "!not published"; expect 0 "$APPROVE"; expect 0 "$STAGE"; cp -R "$dir/repo" "$dir/kept"; save
    again() { rm -rf "$dir/repo"; cp -R "$dir/kept" "$dir/repo"; }
    # refused <subject> <file>: a plan stays possible, and nothing else.
    refused() {
        mark; expect 0 "$SHOW 01-kueue" "$1 is not published as shown here" "$2"
        expect 1 "$DEPLOY" "$1 in this checkout differs from commit" "$2"; expect 1 "$STAGE" "$1 in this checkout differs from commit" "!Ready:"; unchanged
    }
    # An untracked file, one that .gitignore hides, a changed configuration, a removed file, a step and the protected inputs.
    while IFS='|' read -r who file change; do
        case "$change" in new) echo "x: y" >"$dir/repo/$file" ;; gone) rm "$dir/repo/$file" ;; *) printf '\n# changed\n' >>"$dir/repo/$file" ;; esac
        refused "$who" "$file"; again
    done <<EOF
platform-kueue|$K/operator/notes.txt|new
platform-kueue|$K/operator/debug.log|new
platform-kueue|$K/operator/namespace.yaml|changed
The ApplicationSet of 01-kueue|$P/argocd/base/applicationset.yaml|changed
The deployment command|deployment/lib/platform/operators.sh|changed
The deployment command|deployment/lib/extra.sh|new
The deployment command|deployment/commands/preflight.sh|gone
The deployment command|$P/ARCHITECTURE.md|changed
The deployment command|versions.yaml|changed
EOF
    # A new overlay with its component, first only in the working tree and then in a commit that is not published.
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"
    refused "The ApplicationSet of 01-kueue" "$next/applications.yaml"
    expect 0 "$SHOW 02-link" "platform-maas-operators is not published as shown here" "Would create Application platform-maas-operators"
    expect 1 "$D 02-link --approve-install-plan $RHCL" "platform-maas-operators in this checkout differs from commit"; unchanged
    record next; refused "The ApplicationSet of 01-kueue" "$next/applications.yaml"
    FIXTURE="$dir" $git rev-parse HEAD >"$dir/real-git"; FIXTURE="$dir" "$tmp/bin/oc" poll; expect 0 "$D 02-link --approve-install-plan $RHCL" "$RHCL is installed"; again; restore
    # Guides decide nothing.
    FIXTURE="$dir" $git rev-parse HEAD >"$dir/real-git"; echo "More." >>"$dir/repo/$K/README.md"; expect 0 "$SHOW 01-kueue" "!not published"
}
not_fetched() { touch "$dir/not-fetched"; expect 2 "$APPROVE" "does not have commit" "git fetch"; unchanged; }
no_github() { touch "$dir/no-github"; expect 2 "$APPROVE" "could not be read"; unchanged; }
foreign_application() { # The controller would adopt any Application of that name without asking.
    local change
    state "$APP = {kind: \"Application\", metadata: {namespace: \"openshift-gitops\", name: \"platform-kueue\"}, spec: {project: \"default\"}}"
    expect 1 "$APPROVE" "Another Application named platform-kueue exists"; expect 1 "$APPROVE --take-over platform-kueue" "Another Application named platform-kueue exists"; unchanged
    state "del($APP)"; direct platform-kueue "$K/operator"; save
    expect 2 "$APPROVE" "was registered directly" "deploy with: --take-over platform-kueue"; unchanged
    for change in '.metadata.ownerReferences = [{kind: "ApplicationSet", name: "other", controller: true}]' '.metadata.labels = {}' '.metadata.annotations = {"argocd.argoproj.io/tracking-id": "root:x"}' \
        '.metadata.finalizers = ["resources-finalizer.argocd.argoproj.io"]' '.spec.project = "default"' '.spec.source.repoURL = "https://example.com/x.git"' '.spec.syncPolicy.automated.prune = true' '.spec.ignoreDifferences = [{kind: "x"}]'; do
        restore; state "$APP |= ($change)"; mark; expect 1 "$APPROVE --take-over platform-kueue" "Another Application named platform-kueue exists"; unchanged
    done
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
    local core=$P/components/openshift-ai/instance DSCI='.resources["DSCInitialization//default-dsci"]' BOARD='.resources["OdhDashboardConfig/redhat-ods-applications/odh-dashboard-config"]'
    local deploy="$D 02-core" both="--take-over default-dsci --take-over odh-dashboard-config" change
    local approve="$deploy"
    stages "01-ai platform-rhoai-operator" "02-core platform-rhoai-core"
    # The real configuration of Core, with one dependency.
    for change in OBSOP MAASOPS KUEUE; do edit "$P/ARCHITECTURE.md" "    $change --> CORE
" ""; done
    expect 0 "$D 01-ai --approve-install-plan $RHOAI"; mark
    state "$DSCI = {kind: \"DSCInitialization\", metadata: {name: \"default-dsci\"}, spec: {monitoring: {managementState: \"Removed\"}}}
        | $BOARD = {kind: \"OdhDashboardConfig\", metadata: {namespace: \"redhat-ods-applications\", name: \"odh-dashboard-config\"}, spec: {}}"
    expect 0 "${deploy/apply --stage/plan}" "DSCInitialization default-dsci exists and was created by OpenShift AI. Argo CD would set" "spec.monitoring.managementState" "OdhDashboardConfig odh-dashboard-config exists"; unchanged
    expect 2 "$approve --take-over default-dsci" "takes over DSCInitialization default-dsci" "deploy with: --take-over odh-dashboard-config"; unchanged
    # Every setting in Git counts, also false. The plan leaves out what already matches and settings that only the product has.
    state "$BOARD.spec = {dashboardConfig: {disableModelCatalog: false}}"
    expect 0 "${deploy/apply --stage/plan}" "spec.dashboardConfig.automl to false (now unset)" "autorag to false (now unset)" "!disableModelCatalog" \
        "disableFeatureStore to true (now unset)" "disableLMEval to false (now unset)" "disablePipelines to false (now unset)" "genAiStudio to false (now unset)" "modelAsService to false (now unset)" "trainingJobs to false (now unset)"
    state "$BOARD.spec.dashboardConfig = {automl: false, autorag: true, disableFeatureStore: true, disableLMEval: null, disablePipelines: \"false\", genAiStudio: false, modelAsService: false, trainingJobs: false}"
    expect 0 "${deploy/apply --stage/plan}" "autorag to false (now true)" "disableLMEval to false (now unset)" 'disablePipelines to false (now "false")' "!automl" "!FeatureStore" "!genAiStudio" "!modelAsService" "!trainingJobs"
    state "$BOARD.spec.dashboardConfig |= (.autorag = false | .disableLMEval = false | .disablePipelines = false)"
    expect 0 "${deploy/apply --stage/plan}" "Argo CD would set nothing new"; state "$BOARD.spec = {}"
    expect 1 "${deploy/apply --stage/plan} --take-over default-dsci" "do not fit together"
    expect 1 "$approve --take-over openshift-operators" "No component of this deployment may take over openshift-operators"; unchanged
    save
    for change in '.annotations["argocd.argoproj.io/tracking-id"] = "other:/x:/x"' '.ownerReferences = [{kind: "Other", name: "x", uid: "x"}]' '.labels["app.kubernetes.io/managed-by"] = "other"'; do
        restore; state "$DSCI.metadata$change"; mark; expect 1 "$approve $both" "DSCInitialization default-dsci exists, but platform-rhoai-core did not create it"; unchanged
    done
    # The same name in another namespace is another resource.
    restore; state "$BOARD.metadata.namespace = \"demo-sandbox\" | .resources[\"OdhDashboardConfig/demo-sandbox/odh-dashboard-config\"] = $BOARD"; mark
    move_board() { find "$dir/repo/$core" -name dashboard-config.yaml -exec sed -i.old "s/namespace: $1/namespace: $2/" {} +; find "$dir/repo/$core" -name '*.old' -delete; }
    move_board redhat-ods-applications demo-sandbox
    expect 1 "$approve $both" "OdhDashboardConfig odh-dashboard-config exists, but platform-rhoai-core did not create it"; unchanged
    move_board demo-sandbox redhat-ods-applications
    restore; expect 0 "$approve $both" "takes over DSCInitialization default-dsci" "takes over OdhDashboardConfig" "Argo CD tracks all 7 resources of platform-rhoai-core"
    expect 0 "$deploy" "!take over" "!takes over"
}
compared_values() { # The comparison behind the takeover plan and the check of Core, for each kind of value.
    local want live result found
    eval "$(sed -n "/^CHANGES=/,/;'\$/p" "$root/deployment/lib/common.sh")"
    while IFS='|' read -r want live result; do
        found=$(jq -nr --argjson want "$want" --argjson live "$live" "$CHANGES"'{want: {kind: "X", spec: $want}, live: {spec: $live}} | [changed_fields.field] | join(" ")')
        [[ $found == "$result" ]] || errors="$errors
    $want in Git, $live on the cluster: found ${found:-nothing}, expected ${result:-nothing}"
    done <<'EOF'
{"a":false}|{}|spec.a
{"a":false}|{"a":true}|spec.a
{"a":false}|{"a":false}|
{"a":null}|{}|
{"a":null}|{"a":1}|spec.a
{"a":1}|{"a":null}|spec.a
{"a":0,"b":""}|{}|spec.a spec.b
{"a":{"b":false,"c":"x"}}|{}|spec.a.b spec.a.c
{"a":{"b":1}}|{"a":"text"}|spec.a
{"a":"1"}|{"a":1}|spec.a
{"a":[1]}|{"a":[1,2]}|spec.a
{"a":[]}|{"a":[1]}|spec.a
{"a":[]}|{}|spec.a
{"a":{}}|{}|spec.a
{"a":{}}|{"a":{"b":1}}|
{"a":1}|{"a":1,"b":2}|
EOF
    : >"$dir/out"
}
take_over_refused() { # Nothing in Git can extend the approval to another component or resource.
    state '.resources["Namespace//openshift-kueue-operator"] = {kind: "Namespace", metadata: {name: "openshift-kueue-operator"}}'
    edit "$K/operator/namespace.yaml" "  labels:" "  annotations:
    rhai-demo/takes-over: the Operator
  labels:"
    expect 1 "$APPROVE --take-over openshift-kueue-operator" "No component of this deployment may take over openshift-kueue-operator"; unchanged
    expect 1 "$APPROVE --take-over default-dsci" "No component of this deployment may take over default-dsci"; unchanged
    expect 1 "$APPROVE" "Namespace openshift-kueue-operator exists, but platform-kueue did not create it"; unchanged
}
registry_link() { # The labels of the model must name the entry that holds its artifact.
    local qwen=$P/models/qwen3-8-27b
    local MODEL='.resources["LLMInferenceService/private-models/qwen3-8-27b"]' link="modelregistry.opendatahub.io"
    stages "01-registry platform-model-registry" "02-model platform-model-qwen3-8-27b"
    printf 'resources:\n  - registered-models.yaml\n' >"$dir/repo/$P/components/model-registry/instance/kustomization.yaml"
    printf 'resources:\n  - model.yaml\n' >"$dir/repo/$qwen/instance/kustomization.yaml"
    ruby -ryaml -rjson -e 'puts JSON.generate(YAML.load_file(ARGV[0]))' "$root/$qwen/instance/model.yaml" >"$dir/model.json"
    jq -r .spec.model.uri "$dir/model.json" >"$dir/uri"
    state "$MODEL = $(<"$dir/model.json")"
    cat >>"$dir/repo/deployment/lib/platform/models.sh" <<'EOF'
forward() { [[ ! -e $FIXTURE/no-registry ]]; }
rest() {
    case "$1 $2" in
        "GET "*/registered_models\?*) echo '{"items": [{"id": "3", "name": "other"}, {"id": "4", "name": "qwen3-8-27b"}]}' ;;
        "GET "*/registered_models/4/versions\?*) echo '{"items": [{"id": "9", "name": "2026-10-08"}]}' ;;
        "GET "*/model_versions/9/artifacts\?*) jq -n --arg uri "$(<"$FIXTURE/uri")" '{items: [{artifactType: "model-artifact", uri: $uri}]}' ;;
        *) return 1 ;;
    esac
}
EOF
    expect 2 "$STEP validate platform-model-qwen3-8-27b --deployed" "is not linked to demo-registry"
    expect 0 "$STEP configure platform-model-qwen3-8-27b" "is linked to its version"; is "$MODEL.metadata.labels | .[\"$link/registered-model-id\"] == \"4\" and .[\"$link/model-version-id\"] == \"9\" and .[\"$link/name\"] == \"demo-registry\""
    mark; expect 0 "$STEP configure platform-model-qwen3-8-27b" "is linked to its version"; unchanged
    expect 0 "$STEP validate platform-model-qwen3-8-27b --deployed" "is linked to its version in demo-registry"; save
    state "$MODEL.metadata.labels[\"$link/registered-model-id\"] = \"3\""; expect 1 "$STEP validate platform-model-qwen3-8-27b --deployed" "linked to another entry"
    restore; touch "$dir/no-registry"; expect 2 "$STEP validate platform-model-qwen3-8-27b --deployed" "could not be compared"; rm "$dir/no-registry"
    echo oci://other >"$dir/uri"; expect 1 "$STEP validate platform-model-qwen3-8-27b --deployed" "linked to another entry"; expect 1 "$STEP configure platform-model-qwen3-8-27b" "is not registered in demo-registry"
}
registry_build() { # The catalog names a tag. Only the approved digest behind it is registered.
    local make="$STEP configure platform-model-registry" approved
    stages "01-registry platform-model-registry"
    printf 'resources:\n  - registered-models.yaml\n' >"$dir/repo/$P/components/model-registry/instance/kustomization.yaml"
    approved=$(sed -n 's/.*"uri": ".*@\(sha256:[0-9a-f]*\)".*/\1/p' "$root/$P/components/model-registry/instance/registered-models.yaml")
    state '.resources += (["demo-registry", "model-catalog"] | map({key: "Deployment/rhoai-model-registries/\(.)", value: {kind: "Deployment", metadata: {namespace: "rhoai-model-registries", name: .}, status: {availableReplicas: 1}}}) | from_entries)'
    cat >>"$dir/repo/deployment/lib/platform/models.sh" <<'EOF'
forward() { :; }
oc() { if [[ $* == *"create -f -"* ]]; then cat >/dev/null; jq -n --arg digest "$(<"$FIXTURE/digest")" '{status: {images: [if $digest == "" then {} else {image: {metadata: {name: $digest}}} end]}}'; else command oc "$@"; fi; }
rest() {
    case "$1 $2" in
        "GET "*/models\?*) echo '{"items": [{"source_id": "red_hat", "name": "RedHatAI/Qwen"}]}' ;;
        "GET "*/artifacts\?artifactType=model-artifact*) echo '{"items": [{"uri": "oci://registry.redhat.io/rhai/modelcar-redhatai-qwen3-8-27b-nvfp4:3.0"}]}' ;;
        "GET "*/registered_models\?*) echo '{"items": []}' ;;
        "POST "*) echo "$3" >>"$FIXTURE/posted"; echo '{"id": "1"}' ;;
        *) return 1 ;;
    esac
}
EOF
    echo sha256:other >"$dir/digest"; expect 1 "$make" "offers another build of qwen3-8-27b: modelcar-redhatai-qwen3-8-27b-nvfp4:3.0 is sha256:other"
    : >"$dir/digest"; expect 1 "$make" "did not say which build"
    [[ ! -e $dir/posted ]] || errors="$errors
    registered a build that nobody approved"
    echo "$approved" >"$dir/digest"; expect 0 "$make" "offers the approved artifact" "Registered qwen3-8-27b"
    grep -q "$approved" "$dir/posted" || errors="$errors
    registered another artifact"
}
gateway() { # The inference gateway stays inside the cluster, and Authorino gets TLS once.
    local maas="$D 01-link" check="$RUN validate --component platform-maas-operators"
    stages "01-link platform-maas-operators"
    expect 0 "$maas --approve-install-plan $RHCL" "Authorino uses TLS" "Every custom resource of platform-maas-operators reports that it is ready (4)" "reachable only inside the cluster"
    is '.resources["Authorino/kuadrant-system/authorino"].spec.listener.tls.enabled'
    mark; expect 0 "$maas" "Authorino uses TLS"
    if grep -qE '^(annotate service|patch authorino)' "$dir/calls"; then errors="$errors
    a rerun configured Authorino again"; fi
    save; state '.resources["Service/openshift-ingress/openshift-ai-inference-openshift-ai-inference"].spec.type = "LoadBalancer"'; expect 1 "$check" "exposed through a LoadBalancer service"
    restore; state '.resources["Kuadrant/kuadrant-system/kuadrant"].status.conditions = [{type: "Ready", status: "False", reason: "MissingDependency"}]'; expect 2 "$check" "Kuadrant kuadrant is not ready (Ready: MissingDependency)"
    restore; state 'del(.resources["Authorino/kuadrant-system/authorino"].spec)'; expect 2 "$check" "Authorino does not use TLS"
}
gateway_authentication() { # Only a route proves that the inference gateway enforces its policy. The first model waits for that.
    local kind='openshift-ingress/openshift-ai-inference'
    local check="$STEP validate platform-inference-services" policy='.resources["AuthPolicy/openshift-ingress/openshift-ai-inference-authn"]'
    all_steps "$dir/repo"
    state '.resources += {"HardwareProfile/redhat-ods-applications/nvidia-rtx-pro-6000": {kind: "HardwareProfile", metadata: {namespace: "redhat-ods-applications", name: "nvidia-rtx-pro-6000"}},
        "LLMInferenceServiceConfig/redhat-ods-applications/preset": {kind: "LLMInferenceServiceConfig", metadata: {namespace: "redhat-ods-applications", name: "preset"}},
        "Gateway/'$kind'": {kind: "Gateway", metadata: {namespace: "openshift-ingress", name: "openshift-ai-inference"}, status: {conditions: [{type: "Programmed", status: "True"}]}}}
        | reduce ("llmisvc-controller-manager", "odh-model-controller") as $n (.; .resources["Deployment/redhat-ods-applications/" + $n] = {kind: "Deployment", metadata: {namespace: "redhat-ods-applications", name: $n}, spec: {replicas: 1}, status: {availableReplicas: 1, updatedReplicas: 1}})'
    expect 2 "$check" "has not added its authentication"
    state "$policy"' = {kind: "AuthPolicy", metadata: {namespace: "openshift-ingress", name: "openshift-ai-inference-authn"}, status: {conditions: [{type: "Accepted", status: "True"}, {type: "Enforced", status: "False", reason: "Unknown"}]}}'
    expect 2 "$check" "its authentication is unproven" "!has not added"
    state '.resources["HTTPRoute/checks/test"] = {kind: "HTTPRoute", metadata: {namespace: "checks", name: "test"}, spec: {parentRefs: [{name: "openshift-ai-inference", namespace: "openshift-ingress"}]}}'
    expect 2 "$check" "Authentication on the inference gateway is not Enforced (Unknown)"
    state "$policy.status.conditions[1] = {type: \"Enforced\", status: \"True\"}"; expect 0 "$check" "Authentication on the inference gateway is Enforced"
    state "del($policy)"; expect 1 "$check" "serves 1 route(s) without authentication"
}
no_authorino() { stages "01-link platform-maas-operators"; fault no-authorino; limit=25 expect 1 "$D 01-link --approve-install-plan $RHCL" "did not create Authorino"; }
database() { # Credentials are created once and never printed.
    local make="$STEP configure platform-mlflow"
    all_steps "$dir/repo"
    expect 0 "$make --plan" "Would create"; unchanged
    expect 0 "$make" "Created the credentials of mlflow-database"
    is '.resources["Secret/redhat-ods-applications/mlflow-database"].stringData | (.password | length) == 48 and (.uri | endswith("/mlflow?sslmode=disable"))'
    if grep -qF "$(jq -r '.resources["Secret/redhat-ods-applications/mlflow-database"].stringData.password' "$dir/state.json")" "$dir/out-all" "$dir/calls"; then errors="$errors
    a password was printed or passed as an argument"; fi
    cp "$dir/state.json" "$dir/first"; expect 0 "$make" "exist and stay unchanged"
    cmp -s "$dir/first" "$dir/state.json" || errors="$errors
    a rerun changed the credentials"
}
lost_credentials() { # Without its credentials, a database that runs or has data never gets new ones. Damaged credentials are never used.
    local make="$STEP configure platform-mlflow" at=redhat-ods-applications secret='.resources["Secret/redhat-ods-applications/mlflow-database"]'
    all_steps "$dir/repo"; expect 0 "$make" "Created the credentials"; save
    state "$secret.data.password = (\"other\" | @base64)"; mark; expect 1 "$make" "is incomplete or contradicts itself"; unchanged
    restore; state "del($secret) | .resources[\"StatefulSet/$at/mlflow-database\"] = {kind: \"StatefulSet\", metadata: {namespace: \"$at\", name: \"mlflow-database\", creationTimestamp: \"2026-12-02T00:00:00Z\"}, status: {readyReplicas: 1}}"
    mark; expect 1 "$make" "has data, but its credentials are gone"; unchanged
    state ".resources[\"StatefulSet/$at/mlflow-database\"].status = {} | .resources[\"PersistentVolumeClaim/$at/data-mlflow-database-0\"] = {kind: \"PersistentVolumeClaim\", metadata: {namespace: \"$at\", name: \"data-mlflow-database-0\", creationTimestamp: \"2026-12-01T00:00:00Z\"}}"
    mark; expect 1 "$make" "has data, but its credentials are gone"; unchanged
    state ".resources[\"PersistentVolumeClaim/$at/data-mlflow-database-0\"].metadata.creationTimestamp = \"2026-12-02T00:00:01Z\""; expect 0 "$make" "Created the credentials"
}
with_machines() { # One base MachineSet in each of two zones, one of our models and a pod that holds a GPU.
    stages "01-workers platform-gpu-workers"
    state '.resources += ([("a", "b") | {kind: "MachineSet", metadata: {namespace: "openshift-machine-api", name: "base-\(.)", labels: {"machine.openshift.io/cluster-api-cluster": "demo"}},
        spec: {replicas: 1, template: {metadata: {labels: {"machine.openshift.io/cluster-api-machine-role": "worker"}},
            spec: {providerSpec: {value: {kind: "AWSMachineProviderConfig", instanceType: "m5a.4xlarge", placement: {availabilityZone: "zone-\(.)"}}}}}}}]
        + [{kind: "CustomResourceDefinition", metadata: {name: "llminferenceservices.serving.kserve.io"}},
           {kind: "LLMInferenceService", metadata: {namespace: "private-models", name: "ours", annotations: {"argocd.argoproj.io/tracking-id": "platform-model-ours:x"}}},
           {kind: "LLMInferenceService", metadata: {namespace: "team", name: "theirs", annotations: {}}}]
        | map({key: "\(.kind)/\(.metadata.namespace // "")/\(.metadata.name)", value: .}) | from_entries)'
}
GPU="$RUN gpu"
pod() { state '.resources["Pod/'"$1"'"] = {kind: "Pod", metadata: {namespace: "'"${1%/*}"'", name: "'"${1#*/}"'"}, spec: {nodeName: "gpu", containers: [{resources: {limits: {"nvidia.com/gpu": "1"}}}]}, status: {phase: "Running"}}'; }
gpu_capacity() { # Machines exist without cost until someone accepts it. A pause never ends the work of others.
    with_machines
    expect 2 "$GPU status" "has no GPU MachineSets yet"
    expect 0 "$STEP configure platform-gpu-workers --plan" "Would write the GPU MachineSet for zone-a" "zone-b"; unchanged
    expect 0 "$STEP configure platform-gpu-workers" "Wrote the GPU MachineSet for zone-a with zero replicas"
    is '[.resources[] | select(.kind == "MachineSet" and .spec.template.spec.providerSpec.value.instanceType == "g7e.2xlarge") | .spec.replicas] == [0, 0]'
    mark; expect 0 "$STEP configure platform-gpu-workers" "matches Git"; unchanged
    for want in resume "resume --zone zone-a" "resume --accept-cost"; do expect 1 "$GPU $want" "A GPU costs money until you pause it"; done
    for want in "pause --zone zone-a" "" start; do expect 1 "$GPU $want" "do not fit together"; done; unchanged
    expect 1 "$GPU resume --zone zone-c --accept-cost" "No GPU MachineSet for zone-c"; unchanged
    expect 0 "$GPU resume --zone zone-a --accept-cost" "One GPU is available in zone-a and billed"
    is '.resources["MachineSet/openshift-machine-api/demo-gpu-zone-a"].spec.replicas == 1'
    mark; expect 1 "$GPU resume --zone zone-b --accept-cost" "Another zone already has a GPU worker"
    if grep -q '^scale' "$dir/calls"; then errors="$errors
    started a second GPU"; fi
    expect 0 "$STEP validate platform-gpu-workers" "1 GPU worker(s) Ready"
    pod private-models/model; pod team/work; mark
    limit=1 expect 2 "$GPU pause" "still hold a GPU: team/work" "!no GPU machine is left"
    if grep -q '^scale' "$dir/calls"; then errors="$errors
    removed the machine under the work of others"; fi
    state 'del(.resources["Pod/team/work"])'
    expect 0 "$GPU pause" "no GPU machine is left"
    is '.resources["LLMInferenceService/private-models/ours"].metadata.annotations["serving.kserve.io/stop"] == "true" and .resources["LLMInferenceService/team/theirs"].metadata.annotations == {}'
    is 'all(.resources[] | select(.kind == "MachineSet" and (.metadata.name | startswith("demo-gpu"))); .spec.replicas == 0)'
    expect 0 "$GPU status" "No GPU machine exists"
    expect 0 "$GPU pause"; expect 0 "$GPU resume --zone zone-b --accept-cost" "Models are starting"; expect 0 "$GPU status" "AWS bills the GPU machine demo-gpu-zone-b-x1 (Running)"
    is '.resources["LLMInferenceService/private-models/ours"].metadata.annotations["serving.kserve.io/stop"] == null'
}
gpu_machine() { # A MachineSet with zero replicas is no proof that AWS stopped billing, and another node is no proof that our GPU works.
    with_machines; expect 0 "$STEP configure platform-gpu-workers"; save
    state '.faults = ["refused-machine"]'; expect 1 "$GPU resume --zone zone-a --accept-cost" "AWS did not provide a GPU machine in zone-a" "!Models are starting"
    restore; state '.resources["Node//other"] = {kind: "Node", metadata: {name: "other", labels: {"cluster-api/accelerator": "x"}}, status: {allocatable: {"nvidia.com/gpu": "1"}, conditions: [{type: "Ready", status: "True"}]}}'
    expect 0 "$GPU resume --zone zone-a --accept-cost"; state '.resources["Node//gpu"].status.allocatable = {}'; limit=1 expect 2 "$GPU resume --zone zone-a --accept-cost" "No GPU is available yet in zone-a"
    state '.faults = ["stuck-machine"]'; limit=1 expect 2 "$GPU pause" "GPU machines still exist: demo-gpu-zone-a-x1" "!no GPU machine is left"
    mark; expect 2 "$GPU resume --zone zone-b --accept-cost" "The previous GPU machine is still being removed"; unchanged
}
gpu_changed() { # A MachineSet with machines is never rewritten. One with a foreign owner is never adopted.
    with_machines; expect 0 "$STEP configure platform-gpu-workers"; save
    state '.resources["MachineSet/openshift-machine-api/demo-gpu-zone-a"].spec |= (.replicas = 1 | .template.spec.providerSpec.value.instanceType = "other")'; mark
    expect 1 "$STEP configure platform-gpu-workers" "differs from Git and has 1 machine(s)"; unchanged
    restore; state 'del(.resources["MachineSet/openshift-machine-api/demo-gpu-zone-a"].metadata.labels["app.kubernetes.io/component"])'
    expect 1 "$STEP configure platform-gpu-workers" "Another MachineSet uses the name"; unchanged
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
    mkdir -p "$dir/repo/$K/instance" "$dir/repo/$K/aggregate"
    printf 'apiVersion: kueue.openshift.io/v1\nkind: Operand\nmetadata:\n  name: cluster\n  namespace: openshift-kueue-operator\n  annotations:\n    argocd.argoproj.io/sync-wave: "1"\n    argocd.argoproj.io/sync-options: SkipDryRunOnMissingResource=true\n' >"$dir/repo/$K/instance/operand.yaml"
    printf 'apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources:\n  - operand.yaml\n' >"$dir/repo/$K/instance/kustomization.yaml"
    printf 'apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources:\n  - ../operator\n  - ../instance\n' >"$dir/repo/$K/aggregate/kustomization.yaml"
    edit "$ST/01-kueue/applications.yaml" kueue/operator kueue/aggregate; edit "$P/ARCHITECTURE.md" 'redhat-build-of-kueue/operator`' 'redhat-build-of-kueue/aggregate`'
    edit "deployment/bootstrap/instance/controller-role.yaml" "rules:" "rules:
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
    fault mixed-plan; edit "$K/operator/subscription.yaml" "  annotations:
" "  annotations:
    rhai-demo/installs-with: other-operator.v1
"
    expect 0 "$SHOW 01-kueue" "installs $KUEUE together with other-operator.v1"
    expect 2 "$DEPLOY" "waits for approval to install $KUEUE together with other-operator.v1" "!Approved"
    expect 0 "$APPROVE" "for $KUEUE together with other-operator.v1" "$KUEUE is installed and available"
}
csv_failed() { fault csv-failed; expect 1 "$APPROVE" "$KUEUE failed to install"; }
no_plan() { fault no-plan; limit=1 expect 1 "$APPROVE" "kueue-operator was not ready in time (installed build: none"; }
no_api() { fault no-api; limit=25 expect 2 "$APPROVE" "The cluster does not serve these APIs of kueue-operator that the platform requires: kueues.kueue.openshift.io" "Stopped at platform-kueue"; }
required_apis() { # The list of the platform counts, whatever the installed build declares.
    local crd='.resources["CustomResourceDefinition//kueues.kueue.openshift.io"]' csv=".resources[\"ClusterServiceVersion/openshift-kueue-operator/$KUEUE\"]"
    local missing="The cluster does not serve these APIs of kueue-operator that the platform requires: kueues.kueue.openshift.io" served="The cluster serves the 1 API(s) of kueue-operator that the platform requires"
    expect 0 "$APPROVE"; expect 0 "$VALIDATE" "$served"; save
    state "del($crd)"; expect 2 "$VALIDATE" "$missing" "these APIs of $KUEUE:"
    restore; state "del($crd, $csv.spec.customresourcedefinitions)"; expect 2 "$VALIDATE" "$missing" "$KUEUE is installed and available" "!API(s) of $KUEUE"; limit=1 expect 2 "$DEPLOY" "$missing" "Stopped at platform-kueue"
    restore; state "del($crd) | $csv.spec.customresourcedefinitions.owned = [{name: \"others.kueue.openshift.io\"}]"; state '.resources["CustomResourceDefinition//others.kueue.openshift.io"] = {kind: "CustomResourceDefinition", metadata: {name: "others.kueue.openshift.io"}, status: {conditions: [{type: "Established", status: "True"}]}}'
    expect 2 "$VALIDATE" "$missing" "The cluster serves the 1 API(s) of $KUEUE"
    restore; state "$crd.status.conditions[0].status = \"False\""; expect 2 "$VALIDATE" "$missing"
    restore; state "del($csv.spec.customresourcedefinitions)"; expect 0 "$VALIDATE" "$served" # The API is served, so nothing is missing.
}
required_apis_of_three() { # One missing API of one Operator among three.
    local watch="$RUN validate --component platform-observability-operators"
    stages "01-observability platform-observability-operators"
    expect 0 "$OBS_APPROVE"; state 'del(.resources["CustomResourceDefinition//uiplugins.observability.openshift.io"]) | .resources["ClusterServiceVersion/openshift-cluster-observability-operator/'$COO'"].spec.customresourcedefinitions.owned |= map(select(.name | startswith("uiplugins") | not))'
    expect 2 "$watch" "these APIs of cluster-observability-operator that the platform requires: uiplugins.observability.openshift.io" "The cluster serves the 1 API(s) of tempo-product that the platform requires" "The cluster serves the 6 API(s) of $COO"
}
arguments() {
    local text="do not fit together" names="Nothing in Git deploys" id
    expect 1 "$RUN apply" "Name a target."; expect 1 "$DEPLOY 01-kueue" "Name one target."; expect 1 "$SHOW 01-kueue --approve-install-plan $KUEUE" "$text"; expect 1 "$DEPLOY --force" "$text"
    expect 1 "$DEPLOY --plan" "Use: ./deployment/deploy.sh plan"; expect 1 "$DEPLOY --revision" "--revision needs a value"; expect 1 "$DEPLOY --revision main" "$text"; expect 1 "$DEPLOY --approve-install-plan $RHCL" "No component of this deployment pins $RHCL"
    for id in platform-kueue "$P/argocd/base" "$K/operator" "$ST/01-kueue" 02-kueue 'x;y'; do expect 1 "$RUN apply $id" "$names $id."; done
    expect 1 "$RUN validate" "Name a target."; expect 1 "$VALIDATE --fix" "$text"; expect 1 "$VALIDATE 01-kueue" "Name a target or components, not both"; expect 1 "$RUN validate --component platform-none" "platform-none does not exist"
    expect 1 "$RUN apply --component platform-kueue" "A component is deployed with its stage"; expect 1 "$RUN deploy" "Unknown command: deploy."; expect 1 "$RUN apply bootstrap" "Use the command bootstrap."; expect 1 "$RUN status now" "$text"
    expect 1 "$RUN test 01-kueue" "No functional test covers this target, so nothing was tested"; expect 1 "$RUN validate 01-kueue --test" "$text"; unchanged
}

# maas: what Task 006 will do in this respect. A later stage gives OpenShift AI another configuration, in an overlay of the same component.
maas() {
    local core=$P/components/openshift-ai change
    stages "01-ai platform-rhoai-operator" "02-core platform-rhoai-core"
    for change in OBSOP MAASOPS KUEUE; do edit "$P/ARCHITECTURE.md" "    $change --> CORE
" ""; done
    mkdir -p "$dir/repo/$core/overlays/maas" "$dir/repo/$ST/03-maas"
    printf 'resources:\n  - ../../instance\npatches:\n  - path: models-as-a-service.yaml\n  - path: dashboard.yaml\n' >"$dir/repo/$core/overlays/maas/kustomization.yaml"
    printf 'apiVersion: datasciencecluster.opendatahub.io/v3\nkind: DataScienceCluster\nmetadata:\n  name: default-dsc\nspec:\n  components:\n    aigateway:\n      managementState: Managed\n      modelsAsAService:\n        managementState: Managed\n' >"$dir/repo/$core/overlays/maas/models-as-a-service.yaml"
    printf 'apiVersion: opendatahub.io/v1alpha\nkind: OdhDashboardConfig\nmetadata:\n  name: odh-dashboard-config\n  namespace: redhat-ods-applications\nspec:\n  dashboardConfig:\n    modelAsService: true\n' >"$dir/repo/$core/overlays/maas/dashboard.yaml"
    printf 'resources:\n  - ../02-core\npatches:\n  - path: applications.yaml\n    target:\n      kind: ApplicationSet\n' >"$dir/repo/$ST/03-maas/kustomization.yaml"
    printf -- '- op: test\n  path: /spec/generators/0/list/elements/1/name\n  value: platform-rhoai-core\n- op: replace\n  path: /spec/generators/0/list/elements/1/path\n  value: %s\n' "$core/overlays/maas" >"$dir/repo/$ST/03-maas/applications.yaml"
}
extended() { # The same Application and the same owner, with other settings. Clusters at the earlier stage notice nothing.
    local core=$P/components/openshift-ai DSC='.resources["DataScienceCluster//default-dsc"]' CORE='.resources["Application/openshift-gitops/platform-rhoai-core"]' ids
    maas; expect 0 "$D 01-ai --approve-install-plan $RHOAI"; expect 0 "$D 02-core"; is "$DSC.spec.components.aigateway.managementState == \"Removed\""
    ids=$(jq -c '[.resources | keys[]]' "$dir/state.json"); mark
    expect 0 "$SHOW 02-core" "!Would"; expect 0 "$RUN validate 02-core"
    expect 0 "$SHOW 03-maas" "Would update Application platform-rhoai-core from $core/instance at refs/heads/main to $core/overlays/maas at refs/heads/main" \
        'Would change DataScienceCluster default-dsc: spec.components.aigateway.managementState to "Managed" (now "Removed")' "spec.dashboardConfig.modelAsService to true (now false)"; unchanged
    # The earlier stage must be in order first.
    save; state "$DSC.status.conditions[0].status = \"False\""; mark; expect 2 "$D 03-maas" "platform-rhoai-core is not ready, so nothing new was started"; unchanged; restore
    expect 0 "$D 03-maas" "The ApplicationSet enterprise-ai-platform matches 03-maas" "!take over"
    is "$DSC.spec.components.aigateway.modelsAsAService.managementState == \"Managed\""; is "$DSC.metadata.annotations[\"argocd.argoproj.io/tracking-id\"] | startswith(\"platform-rhoai-core:\")"
    is "$CORE.metadata.ownerReferences[0].name == \"enterprise-ai-platform\""; is "[.resources | keys[]] == $ids"
    expect 0 "$SHOW 03-maas" "!Would"; expect 0 "$RUN validate 03-maas"; expect 0 "$RUN validate --component platform-rhoai-core"; mark
    expect 1 "$D 02-core" "The cluster is at a later stage, which also deploys or changes platform-rhoai-core"; unchanged; expect 1 "$RUN validate 02-core" "differs from 02-core"
}
reported() { # Core reports the state of a component that the same stage adds, and that one waits for its configuration. So the added one comes first.
    local core=$P/components/openshift-ai at
    maas; mv "$dir/repo/$core/overlays" "$dir/overlays"
    stages "01-ai platform-rhoai-operator" "02-core platform-rhoai-core" "03-kueue platform-kueue"
    mv "$dir/overlays" "$dir/repo/$core/overlays"; cp "$dir/repo/$ST/03-kueue/applications.yaml" "$dir/kueue"
    { printf -- '- op: test\n  path: /spec/generators/0/list/elements/1/name\n  value: platform-rhoai-core\n- op: replace\n  path: /spec/generators/0/list/elements/1/path\n  value: %s\n' "$core/overlays/maas"; cat "$dir/kueue"; } >"$dir/repo/$ST/03-kueue/applications.yaml"
    cat >"$dir/repo/deployment/lib/platform/extra.sh" <<'EOF'
configure_platform_kueue() {
    [[ ${1:-} == --plan ]] || : >"$FIXTURE/configured"
    finish
}
validate_platform_rhoai_core() {
    [[ $(live_application platform-kueue) == null || -e $FIXTURE/configured ]] || report PENDING "Core waits for Kueue"
    finish
}
EOF
    for at in "$core" "$K"; do printf '\n[step](../../../../deployment/lib/platform/extra.sh)\n' >>"$dir/repo/$at/README.md"; done
    expect 0 "$D 01-ai --approve-install-plan $RHOAI"; expect 0 "$D 02-core"
    limit=5 expect 0 "$D 03-kueue --approve-install-plan $KUEUE" "The ApplicationSet enterprise-ai-platform matches 03-kueue" "!Core waits for Kueue"
}
inherited() { # Git changed Core at an earlier stage after this one was deployed. Core is judged as it runs, and then it gets the change.
    local core=$P/components/openshift-ai DSC='.resources["DataScienceCluster//default-dsc"]' CORE='.resources["Application/openshift-gitops/platform-rhoai-core"]' next="$D 04-link" ids
    local all="--approve-install-plan $RHOAI --approve-install-plan $KUEUE --approve-install-plan $RHCL"
    maas; mv "$dir/repo/$core/overlays" "$dir/overlays"
    stages "01-ai platform-rhoai-operator" "02-core platform-rhoai-core" "03-kueue platform-kueue" "04-link platform-maas-operators"
    expect 0 "$RUN apply link $all"; ids=$(jq -c '[.resources | keys[]]' "$dir/state.json"); save
    mv "$dir/overlays" "$dir/repo/$core/overlays"; cp "$dir/repo/$ST/03-kueue/applications.yaml" "$dir/kueue"
    { printf -- '- op: test\n  path: /spec/generators/0/list/elements/1/name\n  value: platform-rhoai-core\n- op: replace\n  path: /spec/generators/0/list/elements/1/path\n  value: %s\n' "$core/overlays/maas"; cat "$dir/kueue"; } >"$dir/repo/$ST/03-kueue/applications.yaml"
    mark; expect 0 "$SHOW 04-link" "Would update Application platform-rhoai-core from $core/instance at refs/heads/main to $core/overlays/maas at refs/heads/main" "!Would create"; unchanged
    # What runs must be in order and as our ApplicationSet generated it. Going back to the changed stage stays impossible.
    state "$DSC.status.conditions[0].status = \"False\""; mark; expect 2 "$next" "platform-rhoai-core is not ready, so nothing new was started"; unchanged; restore
    state "$CORE.spec.source.path = \"other\""; mark; expect 1 "$next" "platform-rhoai-core is not ready, so nothing new was started"; unchanged; restore
    mark; expect 1 "$D 03-kueue" "The cluster is at a later stage"; unchanged
    expect 0 "$next" "The ApplicationSet enterprise-ai-platform matches 04-link"
    is "$CORE.spec.source.path == \"$core/overlays/maas\""; is "$DSC.spec.components.aigateway.modelsAsAService.managementState == \"Managed\""; is "[.resources | keys[]] == $ids"
    expect 0 "$SHOW 04-link" "!Would"; expect 0 "$RUN validate 04-link"
    # A stage that starts something new still waits until the changed stage before it is deployed.
    restore; state "$SET.spec.generators[0].list.elements |= map(select(.name != \"platform-maas-operators\")) | del(.resources[\"Application/openshift-gitops/platform-maas-operators\"])"
    mark; expect 1 "$next $all" "platform-rhoai-core is not ready, so nothing new was started"; unchanged
}
contract_overlay() { # Any setting may change, visibly and inside the component that owns it. Nothing disappears, and nothing changes in silence.
    local core=$P/components/openshift-ai over=$P/components/openshift-ai/overlays/maas stage=$ST/03-maas
    maas; expect 0 "$CHECK" "Checked 2 components in 3 stages" '03-maas changes DataScienceCluster default-dsc of platform-rhoai-core: spec.components.aigateway.managementState from "Removed" to "Managed"' "dashboardConfig.modelAsService from false to true"
    cp -R "$dir/repo/$core/overlays" "$dir/kept"; cp -R "$dir/repo/$stage" "$dir/kept-stage"
    again() { rm -r "$dir/repo/$core/overlays" "$dir/repo/$stage"; cp -R "$dir/kept" "$dir/repo/$core/overlays"; cp -R "$dir/kept-stage" "$dir/repo/$stage"; }
    edit "$over/dashboard.yaml" "spec:" '$patch: delete
spec:'; expect 1 "$CHECK" "$over/dashboard.yaml removes OdhDashboardConfig" "$stage no longer delivers OdhDashboardConfig"; expect 1 "$D 03-maas" "not valid"; unchanged; again
    printf 'commonAnnotations:\n  example: "1"\n  argocd.argoproj.io/sync-wave: "9"\n' >>"$dir/repo/$over/kustomization.yaml"; expect 1 "$CHECK" "and no patch sets it: metadata.annotations.argocd.argoproj.io/sync-wave"; again
    printf 'apiVersion: v1\nkind: Namespace\nmetadata:\n  name: redhat-ods-operator\n' >"$dir/repo/$over/extra.yaml"; edit "$over/kustomization.yaml" "patches:" "  - extra.yaml
patches:"; expect 1 "$CHECK" "Namespace redhat-ods-operator belongs to both"; again # Another component owns it.
    edit "$over/kustomization.yaml" "../../instance" "../../../redhat-connectivity-link/instance"; expect 1 "$CHECK" "is outside $core"; again
    edit "$over/kustomization.yaml" "patches:" "  - ../../operator
patches:"; expect 1 "$CHECK" "$over must build on exactly one source or overlay of its component"; again
    edit "$stage/applications.yaml" "$over" "$P/components/other/overlays/maas"; expect 1 "$CHECK" "A later stage may only use an overlay of the same component, in $core/overlays/" "No stage deploys $over"; again
    edit "$stage/applications.yaml" "value: platform-rhoai-core" "value: platform-kueue"; expect 1 "$CHECK"; again # The guard of the patch.
    edit "$stage/applications.yaml" "elements/1/path
  value: $over" "elements/1/name
  value: platform-core"; expect 1 "$CHECK" "$stage does not keep every component of the earlier stages"; again
    expect 0 "$CHECK"
}
# functional <ID> <directory>: a functional test that ends with the exit code in the file functional. With a file "silent" it shows nothing.
functional() {
    printf 'test_%s() {\n    [[ -e $FIXTURE/silent ]] || report PASS "%s was tested"\n    case $(<"$FIXTURE/functional") in 1) report FAIL "%s failed" ;; 2) report PENDING "%s waits" ;; esac\n    finish\n}\n' \
        "${1//-/_}" "$1" "$1" "$1" >"$dir/repo/deployment/tests/functional/$1.sh"
    printf '\nThe [functional test](/deployment/tests/functional/%s.sh) shows the result.\n' "$1" >>"$dir/repo/$2/README.md"; echo 0 >"$dir/functional"
}
functional_kueue() { functional platform-kueue "$K"; }
# requires <profile> <ID>: the architecture names this functional test for the profile, and no other.
requires() { ruby -E UTF-8 -i -pe 'BEGIN { profile, id = ARGV.shift(2) }; $_.sub!(/\| [^|]* \|$/) { "| `#{id}` |" } if $_.start_with?("| `#{profile}` |")' "$1" "$2" "$dir/repo/$P/ARCHITECTURE.md"; }
# profile_stage: Kueue stands in for a whole profile.
profile_stage() {
    stages "01-openshift-ai-foundation platform-kueue" "02-next platform-maas-operators"; requires openshift-ai-foundation platform-kueue; functional_kueue
    expect 0 "$D 01-openshift-ai-foundation --approve-install-plan $KUEUE" "Deployed. Check whether it is ready" "!was tested"
}
# small_platform: one component stands in for each profile, so this Platform is complete.
small_platform() {
    stages "01-openshift-ai-foundation platform-kueue" "02-models-as-a-service platform-maas-operators"
    requires openshift-ai-foundation platform-kueue; requires models-as-a-service platform-maas-operators
    ruby -E UTF-8 -i -ne 'print unless $_.match?(/^\| [A-Z]+ \| `platform-(?!kueue|maas-operators)/) || $_.match?(/ --> /)' "$dir/repo/$P/ARCHITECTURE.md"
    functional_kueue; functional platform-maas-operators "$LINK"
}
profile_acceptance() { # Deployed, ready and validated are three answers.
    local check="$RUN validate openshift-ai-foundation" try="$RUN test openshift-ai-foundation" go="$RUN apply openshift-ai-foundation --test"
    profile_stage; mark
    expect 0 "$check --deployed" "Deployed. This does not show that" "!Ready:"
    expect 0 "$check" "Ready: every check of 01-openshift-ai-foundation passes" "No functional test ran" "!was tested" "!Validated"; unchanged
    expect 0 "$try" "platform-kueue was tested" "Validated: the functional tests of openshift-ai-foundation pass"; expect 0 "$go" "Validated: the functional tests of openshift-ai-foundation pass"
    echo 1 >"$dir/functional"; expect 1 "$try" "platform-kueue was tested" "!Validated"; expect 1 "$go" "Not validated: a functional test failed" "!Validated:"
    echo 2 >"$dir/functional"; expect 2 "$try" "!Validated"; expect 2 "$go" "Not validated: a functional test is pending" "!Validated:"; echo 0 >"$dir/functional"
    # A test that ends well without showing anything was skipped.
    touch "$dir/silent"; expect 2 "$try" "platform-kueue showed no result, so it counts as skipped" "!Validated"; expect 2 "$go" "counts as skipped" "Not validated" "!Validated:"; rm "$dir/silent"
    # Single components never validate a profile, even if they are all of it.
    expect 0 "$RUN test --component platform-kueue" "The functional tests of the named components pass" "This validates no profile or solution" "!Validated"
    state "$CONTROLLER.status = {}"; expect 2 "$try" "!was tested" "!Validated"
    expect 1 "$try --deployed" "do not fit together"
}
profile_tests() { # A profile without one of its mandatory tests is not valid, so nothing can deploy, promote or validate it.
    local test=deployment/tests/functional/platform-kueue.sh try="$RUN test openshift-ai-foundation" missing
    profile_stage; expect 0 "$CHECK"; cp -R "$dir/repo" "$dir/kept"; mark
    again() { rm -rf "$dir/repo"; cp -R "$dir/kept" "$dir/repo"; }
    # refused <finding>: neither the check, a test, a promotion nor a validation accepts it.
    refused() { expect 1 "$CHECK" "$1"; for missing in "$try" "$RUN validate openshift-ai-foundation" "$RUN apply openshift-ai-foundation --test" "$D 02-next --test --approve-install-plan $RHCL"; do expect 1 "$missing" "$1" "!was tested" "!Validated:" "!Ready:"; done; unchanged; again; }
    rm "$dir/repo/$test"; refused "platform-kueue has no functional test in $test, and the profile openshift-ai-foundation requires it"
    edit "$test" "test_platform_kueue" "probe_platform_kueue"; refused "platform-kueue has no functional test in $test"
    requires openshift-ai-foundation platform-mlflow; refused "The profile openshift-ai-foundation is complete without platform-mlflow"
    ruby -E UTF-8 -i -pe '$_.sub!("`platform-kueue` |", " |") if $_.start_with?("| `openshift-ai-foundation`")' "$dir/repo/$P/ARCHITECTURE.md"; refused "names no functional test for the profile openshift-ai-foundation"
    requires models-as-a-service platform-unknown; refused "requires a functional test of platform-unknown for models-as-a-service, but does not list that component"
}
profile_crossing() { # The next profile starts only after the functional tests of the one before, and those run only if someone asks for them.
    local next="$D 02-next --approve-install-plan $RHCL" LATER='.resources["Application/openshift-gitops/platform-maas-operators"]'
    profile_stage; save; mark
    expect 0 "$SHOW 02-next" "This stage follows openshift-ai-foundation. Before anything new starts" "!was tested"; unchanged
    # held <options>: without a passing test in this very run nothing starts.
    held() {
        mark; expect 2 "$next $*" "Ready: openshift-ai-foundation. It must also pass its functional tests" "Rerun with --test" "!was tested"
        echo 2 >"$dir/functional"; expect 2 "$next $* --test" "The functional tests of openshift-ai-foundation do not pass, so nothing new was started"
        echo 1 >"$dir/functional"; expect 1 "$next $* --test" "do not pass, so nothing new was started"; echo 0 >"$dir/functional"
        touch "$dir/silent"; expect 2 "$next $* --test" "counts as skipped" "do not pass, so nothing new was started"; rm "$dir/silent"; unchanged
    }
    held
    # Adopting an Application of the next profile starts that profile, too.
    direct platform-maas-operators "$LINK/aggregate"; state "$LATER.status |= (.sync.status = \"Synced\" | .health.status = \"Healthy\" | .operationState.phase = \"Succeeded\")"; held --take-over platform-maas-operators
    state "$LATER.status.operationState.phase = \"Running\""; mark; expect 2 "$next --test --take-over platform-maas-operators" "cannot be handed over, because it is not Synced and Healthy or still synchronizes"; unchanged; restore
    # So does the rerun after an interruption. The first run stops because nobody approved the Operator build.
    expect 2 "$D 02-next --test" "Ready and tested: openshift-ai-foundation" "waits for approval to install $RHCL"; held
    expect 0 "$next --test" "platform-kueue was tested" "Ready and tested: openshift-ai-foundation" "$RHCL is installed"
    expect 0 "$D 02-next" "!was tested" # Nothing new.
}

# ---- Local configuration ----

demo_users() { # Git defines who the demo users are. The local file supplies only their passwords, once, and no output shows them.
    local go="$STEP configure platform-access" name
    printf '%s\n' RHOAI_ADMIN_USER=ai-admin RHOAI_DEVELOPER_USER=ai-developer >>"$dir/repo/.env"; cp "$dir/repo/.env" "$dir/env"
    all_steps "$dir/repo"; state '.resources["StatefulSet/keycloak/keycloak"] = {kind: "StatefulSet", metadata: {namespace: "keycloak", name: "keycloak"}} | .resources["Group//rhods-admins"] = {kind: "Group", metadata: {name: "rhods-admins"}, users: []}'
    expect 2 "$go" "The user ai-admin does not exist, and .env has no RHOAI_ADMIN_PASSWORD" ".env has no RHOAI_DEVELOPER_PASSWORD"
    printf 'DEMO_AI_ADMIN_PASSWORD=synthetic-old\n' >>"$dir/repo/.env"; expect 2 "$go" ".env has no RHOAI_ADMIN_PASSWORD"
    [[ ! -e $dir/users ]] || errors="$errors
    created a user without a password"
    printf '%s\n' RHOAI_ADMIN_PASSWORD=synthetic-one RHOAI_DEVELOPER_PASSWORD='synthetic $two' >>"$dir/repo/.env"
    expect 0 "$go --plan" "Would create ai-admin and ai-developer"; expect 0 "$go" "Created the user ai-admin" "Created the user ai-developer" "ai-admin is an OpenShift AI administrator" "!synthetic"
    [[ $(<"$dir/users") == $'ai-admin synthetic-one\nai-developer synthetic $two' ]] || errors="$errors
    the users did not get their passwords"
    expect 0 "$go" "The user ai-admin exists and stays unchanged"
    for name in RHOAI_ADMIN_USER RHOAI_DEVELOPER_USER; do echo "$name=someone" >>"$dir/repo/.env"; mark; expect 1 "$go" "$name in .env is not ai-" "!someone"; expect 1 "$go --plan" "$name in .env is not ai-"; cp "$dir/env" "$dir/repo/.env"; done
}
local_settings() { # Whatever else the local file holds, Git decides what is deployed from where. Every name in env.example is read.
    local name
    printf '%s\n' GIT_REPO_URL=https://example.com/other.git GIT_REPO_BRANCH=other OPENAI_API_KEY=synthetic revision=other expected=other root=/tmp >>"$dir/repo/.env"
    expect 0 "$APPROVE" "Synced and Healthy at 000000000000" "!other"; expect 0 "$STAGE" "Every Application follows main" "!synthetic"
    is "$SET.spec.template.spec.source | .targetRevision == \"refs/heads/main\" and .repoURL == \"https://github.com/adnan-drina/rhai-demo.git\""
    for name in $(sed -n 's/^\([A-Z_]*\)=.*/\1/p' "$root/env.example"); do grep -rqw "$name" "$root/deployment/lib" || errors="$errors
    nothing reads $name of env.example"; done
}

# ---- One interface ----

names() { # A profile, a stage or the name of a module is enough. Nobody needs a path.
    local demo=demos/enterprise-rag/gitops name
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"; mark
    expect 0 "$RUN" "Usage: ./deployment/deploy.sh" "platform/01-kueue" "platform/02-link"; expect 0 "$RUN help"; expect 0 "$RUN --help"
    [[ ! -s $dir/calls ]] || errors="$errors
    help called oc"
    for name in 01-kueue kueue platform/01-kueue platform/kueue; do expect 0 "$SHOW $name" "Deploy · 01-kueue · plan only"; done
    expect 0 "$SHOW platform" "Deploy · 02-link · plan only"; expect 1 "$SHOW --stage platform" "--stage needs the name of a stage."; expect 0 "$SHOW --stage kueue" "Deploy · 01-kueue · plan only"; unchanged
    # A demo with a stage of the same name.
    mkdir -p "$dir/repo/$demo"; cp -R "$dir/repo/$P/argocd" "$dir/repo/$demo/argocd"
    expect 1 "$SHOW kueue" "kueue is ambiguous: platform/01-kueue enterprise-rag/01-kueue."; expect 1 "$RUN validate enterprise-rag/none" "Nothing in Git deploys enterprise-rag/none."; unchanged
    (cd "$dir/private" && env -i PATH="$tmp/bin:/bin" FIXTURE="$dir" bash "$dir/repo/$RUN" help >/dev/null) || errors="$errors
    the command depends on the current directory"
}
complete_platform() { # The name of the Platform stands for all of it. As long as Git cannot deploy a part, no result looks complete.
    local open="The Platform is incomplete. Git does not deploy these parts yet:" builds="--approve-install-plan $KUEUE --approve-install-plan $RHCL" name
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"; mark
    expect 0 "$SHOW platform" "Deploy · 02-link · plan only" "INFO     $open" "platform-maas-database, platform-maas, platform-model-publication, platform-external-models"; unchanged
    for name in models-as-a-service ai-ops; do mkdir -p "$dir/repo/gitops/solutions/ai-ops"; : >"$dir/repo/gitops/solutions/ai-ops/README.md"; expect 1 "$RUN apply $name" "$name is planned. Git has nothing to deploy for it yet."; done; unchanged
    expect 0 "$RUN help" "models-as-a-service · planned" "ai-ops · planned"
    expect 2 "$RUN apply platform" "waits for approval to install $KUEUE" "PENDING  $open"
    expect 2 "$RUN apply platform $builds" "Deployed: every stage up to 02-link" "Ready: all services" "PENDING  $open" "The result above covers 02-link"
    expect 2 "$RUN validate platform" "Ready: every check of 02-link passes" "PENDING  $open"; expect 0 "$RUN validate link" "!incomplete"
    save; fault forbidden; expect 2 "$RUN validate platform" "could not be read" "$open"; restore
    # Every component without a stage for each profile is not complete either. With both, the same command can finish.
    small_platform; stages "01-kueue platform-kueue" "02-link platform-maas-operators"; functional_kueue; functional platform-maas-operators "$LINK"; expect 2 "$RUN validate platform" "$open openshift-ai-foundation, models-as-a-service"
    small_platform; expect 0 "$RUN validate platform" "Ready: every check of 02-models-as-a-service passes" "!incomplete"
}
walk() { # One command deploys every stage. It stops for each approval, continues there and says what it did not prove.
    local go="$RUN apply watch"
    stages "01-kueue platform-kueue" "02-link platform-maas-operators" "03-watch platform-observability-operators"; functional_kueue
    expect 0 "$RUN plan watch" "Stages in this order: 01-kueue, 02-link, 03-watch" "installs $KUEUE" "installs $TEMPO" "!are not deployed"; unchanged
    expect 1 "$go --approve-install-plan other.v1" "No component of this deployment pins other.v1"; unchanged
    expect 2 "$go" "waits for approval to install $KUEUE" "Deployed in this run: none" "Stopped at 01-kueue"; is '[.resources[] | select(.kind == "Application")] | length == 1'
    # An approval for a later stage is known, but it does not reach further than its own build.
    expect 2 "$go --approve-install-plan $TEMPO" "waits for approval to install $KUEUE" "Stopped at 01-kueue"
    expect 2 "$go --approve-install-plan $KUEUE" "Deploy · 01-kueue" "Deploy · 02-link" "waits for approval to install $RHCL" "Deployed in this run: 01-kueue" "Stopped at 02-link" "!Deploy · 03-watch"
    expect 0 "$go --approve-install-plan $RHCL --approve-install-plan $COO --approve-install-plan $OTEL --approve-install-plan $TEMPO" "!Deploy · 01-kueue" "Deploy · 02-link" "Deploy · 03-watch" \
        "Deployed: every stage up to 03-watch" "Ready: all services" "Not validated: no functional test ran" "!platform-kueue was tested" "!Validated"
}
walk_again() { # A rerun starts at the stage of the cluster, changes nothing and can add the functional tests. It never goes back.
    local go="$RUN apply link"
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"; functional_kueue; expect 0 "$go --approve-install-plan $KUEUE --approve-install-plan $RHCL"
    cp "$dir/state.json" "$dir/first"; expect 0 "$go" "!Deploy · 01-kueue" "Deploy · 02-link" "!Approved"
    cmp -s "$dir/first" "$dir/state.json" || errors="$errors
    a rerun changed the cluster"
    mark; expect 1 "$RUN apply kueue" "The cluster is at a later stage"; unchanged
    expect 0 "$go --test" "platform-kueue was tested" "Not validated: the functional tests pass, but 02-link is only a part" "!Validated:"
    echo 1 >"$dir/functional"; expect 1 "$go --test" "Deployed: every stage" "Not validated: a functional test failed" "!Validated:"
}
# counted <command>: run it successfully and note how often it checked Kueue completely, ran its functional test and checked the files in Git.
# Only the complete check of a component lists all InstallPlans in the namespace of its Operator.
counted() {
    mark; : >"$dir/contract"; expect 0 "$@"
    count="$(grep -cx 'get InstallPlan.v1alpha1.operators.coreos.com -n openshift-kueue-operator -o json' "$dir/calls") $(grep -c 'platform-kueue was tested' "$dir/out") $(grep -c . "$dir/contract")"
}
walk_once() { # One uninterrupted command checks each component completely when it deploys it, where the next profile needs it, and at the end.
    local count builds="--approve-install-plan $KUEUE --approve-install-plan $RHOAI --approve-install-plan $RHCL --approve-install-plan $COO --approve-install-plan $OTEL --approve-install-plan $TEMPO"
    stages "01-kueue platform-kueue" "02-openshift-ai-foundation platform-rhoai-operator" "03-link platform-maas-operators" "04-watch platform-observability-operators"
    requires openshift-ai-foundation platform-kueue; functional_kueue
    edit "$CHECK" "set -euo pipefail" 'set -euo pipefail; echo run >>"$FIXTURE/contract"'; save
    counted "$RUN apply openshift-ai-foundation --test --approve-install-plan $KUEUE --approve-install-plan $RHOAI" "Checked in this run, unchanged, Synced and Healthy" "Ready: all services" "Validated: the functional tests of openshift-ai-foundation pass"
    [[ $count == "2 1 1" ]] || errors="$errors
    a new profile: $count complete checks, functional tests and checks of Git, expected 2 1 1"
    # A new run stores and assumes nothing. It checks what is there, then the gate of the next profile and the end.
    counted "$RUN apply watch --test $builds" "Ready and tested: openshift-ai-foundation" "Deployed: every stage up to 04-watch"
    [[ $count == "3 2 1" ]] || errors="$errors
    the stages after a profile: $count, expected 3 2 1"
    counted "$RUN validate watch"; [[ $count == "1 0 1" ]] || errors="$errors
    a separate validation: $count, expected 1 0 1"
    restore; counted "$RUN apply watch --test $builds" "Ready and tested: openshift-ai-foundation" "Not validated: the functional tests pass, but 04-watch is only a part"
    [[ $count == "3 2 1" ]] || errors="$errors
    everything in one run: $count, expected 3 2 1"
}
walk_changed() { # What an earlier stage has shown counts only while Argo CD still reports the component as it was. Only a running deployment may claim it.
    local next="deployment/commands/apply.sh $ST/02-link --continued" command at
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"; expect 0 "$APPROVE"; save
    for at in '.status.health.status = "Degraded"|1|Application platform-kueue is Degraded' '.status.health.status = "Progressing"|2|is Synced and Progressing' '.status.sync.status = "OutOfSync"|2|is OutOfSync and Healthy' \
        '.status.conditions = [{type: "SyncError"}]|1|reports SyncError' '.spec.source.path = "other"|1|Its settings differ from Git' '.metadata.ownerReferences = []|2|Application platform-kueue was registered directly'; do
        restore; state "$APP${at%%|*}"; mark; IFS='|' read -r _ command at <<<"$at"
        expect "$command" "$next --approve-install-plan $RHCL" "$at" "!Checked in this run"; unchanged
    done
    # The guard, the published commit, the owner of each resource and every approval hold at each stage.
    restore; state '.server = "https://other.invalid:6443"'; mark; expect 1 "$next" "guard did not pass"; unchanged
    restore; echo "$K/operator/namespace.yaml" >"$dir/unpublished"; expect 1 "$next" "differs from commit"; rm "$dir/unpublished"
    state '.resources["GatewayClass//openshift-default"] = {kind: "GatewayClass", metadata: {name: "openshift-default"}}'; expect 1 "$next" "did not create it"; unchanged
    restore; expect 0 "$next --approve-install-plan $RHCL" "Checked in this run, unchanged, Synced and Healthy"
    restore; expect 2 "$next" "waits for approval to install $RHCL"
    for command in "apply link" "apply --stage link" "plan link" "validate link" "test link" "validate --component platform-kueue"; do
        for at in --continued "--tested x" "--through $ST/02-link"; do mark; expect 1 "$RUN $command $at" "is not an option"; [[ ! -s $dir/calls ]] || unchanged; done
    done
}
walk_gate() { # Argo CD calls the gateway healthy, whoever can reach it. Nothing new starts before the component’s own step has shown that again.
    local next="deployment/commands/apply.sh $ST/02-kueue --continued --approve-install-plan $KUEUE" SERVICE='.resources["Service/openshift-ingress/openshift-ai-inference-openshift-ai-inference"]' TLS='.resources["Authorino/kuadrant-system/authorino"]'
    stages "01-link platform-maas-operators" "02-kueue platform-kueue"; expect 0 "$D 01-link --approve-install-plan $RHCL"; save
    state "$SERVICE.spec.type = \"LoadBalancer\""; mark; expect 1 "$next" "exposed through a LoadBalancer" "platform-maas-operators is not ready, so nothing new was started"; unchanged; restore
    state "$TLS.spec.listener.tls.enabled = false"; mark; expect 2 "$next" "Authorino does not use TLS" "so nothing new was started"; unchanged; restore
    expect 0 "$next" "Checked in this run, unchanged, Synced and Healthy" "$KUEUE is installed"
}
walk_grown() { # Git added a component to a stage that is already deployed. The deployment continues at that stage and loses nothing.
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"; expect 0 "$RUN apply link --approve-install-plan $KUEUE --approve-install-plan $RHCL"
    stages "01-kueue platform-kueue" "02-link platform-maas-operators platform-rhoai-operator" "03-watch platform-observability-operators"
    expect 0 "$RUN status" "stage that Git does not have"
    expect 2 "$RUN apply watch" "!Deploy · 01-kueue" "Deploy · 02-link" "waits for approval to install $RHOAI" "Stopped at 02-link"
    stages "01-kueue platform-kueue"; mark; expect 1 "$RUN apply kueue" "The cluster has components that no stage in Git deploys"; unchanged
}
walk_unready() { # Paused capacity is deployed and not ready. The summary says so.
    stages "01-kueue platform-kueue"; expect 0 "$APPROVE"
    printf 'validate_platform_kueue() {\n    [[ ${1:-} == --deployed ]] || report PENDING "Capacity is paused"\n    finish\n}\n' >"$dir/repo/deployment/lib/platform/extra.sh"; printf '\n[step](../../../../deployment/lib/platform/extra.sh)\n' >>"$dir/repo/$K/README.md"
    expect 0 "$RUN apply kueue" "Capacity is paused" "Deployed: every stage up to 01-kueue" "Not ready yet, for the reasons above" "Not validated" "!Ready:"
    functional_kueue; expect 2 "$RUN apply kueue --test" "the functional tests need everything to be ready" "!platform-kueue was tested"; expect 2 "$RUN validate kueue" "Capacity is paused"
}
shown() { # The status judges nothing and also shows an Application that was registered directly.
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"
    save; state 'del(.resources["ArgoCD/openshift-gitops/openshift-gitops"])'; expect 0 "$RUN status" "OpenShift GitOps: not installed" "deploy.sh preflight"
    restore
    expect 0 "$RUN status" "enterprise-ai-platform · not deployed"; expect 0 "$APPROVE"; mark
    expect 0 "$RUN status" "OpenShift GitOps: Available" "enterprise-ai-platform · stage 01-kueue · follows main" "platform-kueue: Synced, Healthy at 000000000000" "!Ready:" "!Validated"; unchanged
    state "del($SET)"; expect 0 "$RUN status" "enterprise-ai-platform · not deployed" "platform-kueue: Synced, Healthy"; fault forbidden; expect 2 "$RUN status" "could not be read"
}
guarded() { # Every command that reads or writes the cluster checks it first. What says that it is read-only writes nothing.
    local command
    functional_kueue
    expect 0 "$APPROVE"; save; state '.server = "https://other.invalid:6443"'; mark
    for command in status "plan kueue" "apply kueue" "apply --stage kueue" "validate kueue" "validate --component platform-kueue" "test kueue" "test bootstrap" "test --component platform-kueue" "gpu status" "gpu pause" "gpu resume --zone zone-a --accept-cost"; do
        expect 1 "$RUN $command" "guard did not pass" "!other.invalid" "!platform-kueue was tested"
    done
    if grep -qvE '^(whoami|kustomize|version|config)' "$dir/calls"; then errors="$errors
    read a cluster that the guard refuses: $(grep -vE '^(whoami|kustomize)' "$dir/calls" | head -1)"; fi
    restore; mark
    for command in status "plan kueue" "validate kueue" "validate kueue --deployed" "validate --component platform-kueue"; do expect 0 "$RUN $command" "!platform-kueue was tested"; done
    expect 2 "$RUN gpu status"; unchanged
}
sourcing() { # A library and a file of steps define functions. Loading one contacts nothing and leaves nothing behind.
    local at
    all_steps "$dir/repo"; mark
    for at in "$dir"/repo/deployment/lib/*.sh "$dir"/repo/deployment/lib/*/*.sh "$dir"/repo/deployment/tests/functional/*.sh; do
        # shellcheck disable=SC2016
        env -i PATH="$tmp/bin:/bin" TMPDIR="$dir/private" FIXTURE="$dir" bash -c 'set -euo pipefail; before=$(trap); source "$1"; [[ $(trap) == "$before" ]]' - "$at" >"$dir/out" 2>&1 && [[ ! -s $dir/out && ! -s $dir/calls && -z $(ls -A "$dir/private") ]] ||
            errors="$errors
    loading ${at#"$dir/repo/"} has an effect: $(head -1 "$dir/out" "$dir/calls")"
    done
}

# ---- Validate ----

validate_absent() { expect 1 "$VALIDATE" "Application platform-kueue does not exist"; expect 1 "$RUN validate 01-kueue" "The ApplicationSet enterprise-ai-platform does not exist"; unchanged; }
validate_waiting() { expect 2 "$DEPLOY"; mark; expect 2 "$RUN validate --component platform-kueue --deployed" "is Synced and Progressing" "is not installed yet"; unchanged; }
validate_restarting() {
    expect 0 "$APPROVE"; state '.resources["Deployment/openshift-kueue-operator/kueue-operator-controller"].status = {}'
    expect 2 "$VALIDATE" "not available: kueue-operator-controller" "!FAIL"
}
validate_drift() { expect 0 "$APPROVE"; state "$APP.spec.syncPolicy.automated.prune = true"; expect 1 "$VALIDATE" "is not the one in Git"; expect 0 "$DEPLOY"; }
validate_branch() { expect 0 "$APPROVE"; state "$APP.spec.source.targetRevision = \"HEAD\""; expect 1 "$VALIDATE" "follows HEAD, and this run expects main"; }
validate_degraded() { expect 0 "$APPROVE"; state "$APP.status.health.status = \"Degraded\""; expect 1 "$VALIDATE" "is Degraded"; }
validate_behind() { expect 0 "$APPROVE"; state "$APP.status.sync.revision = \"$(printf '%040d' 6)\""; expect 2 "$VALIDATE" "not yet at"; }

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
OBSERVE="$D 01-observability" WATCH="$RUN validate --component platform-observability-operators"
OBS_APPROVE="$OBSERVE --approve-install-plan $COO --approve-install-plan $OTEL --approve-install-plan $TEMPO"
one_controller_missing() { # Three Operators with seven Deployments. Each one counts on its own.
    stages "01-observability platform-observability-operators"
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
    stages "01-observability platform-observability-operators"
    local later
    expect 0 "$OBS_APPROVE"
    later() { state ".resources[\"InstallPlan/$1/$2\"] = {kind: \"InstallPlan\", metadata: {namespace: \"$1\", name: \"$2\"}, spec: {approved: false, clusterServiceVersionNames: [\"$2\"]}}"; }
    later openshift-cluster-observability-operator cluster-observability-operator.v1.5.9; later openshift-opentelemetry-operator opentelemetry-operator.v0.159.0-1
    later openshift-tempo-operator tempo-operator.v0.23.0-1; later openshift-tempo-operator tempo-operator-extras.v1.0.0
    expect 0 "$WATCH" "not approved: cluster-observability-operator.v1.5.9" "not approved: opentelemetry-operator.v0.159.0-1" "not approved: tempo-operator.v0.23.0-1. Plan" "!extras"
}
partly_installed() { # One Operator lost its Subscription and its build. Argo CD recreates the Subscription and only that build needs approval.
    stages "01-observability platform-observability-operators"
    expect 0 "$OBS_APPROVE"
    state 'del(.resources["Subscription/openshift-tempo-operator/tempo-product"], .resources["ClusterServiceVersion/openshift-tempo-operator/'$TEMPO'"], .resources["InstallPlan/openshift-tempo-operator/install-tempo-operator-v0-22-0-7"])'
    expect 2 "$WATCH" "Subscription tempo-product does not exist" "$TEMPO is not installed yet" "$OTEL is installed and available"
    expect 2 "$OBSERVE" "waits for approval to install $TEMPO"
    expect 0 "$OBSERVE --approve-install-plan $TEMPO" "$TEMPO is installed and available"
}
leftover_build() { # Never take over an installation that this project did not create.
    stages "01-observability platform-observability-operators"
    local csv='{kind: "ClusterServiceVersion", metadata: {namespace: "NS", name: "'$TEMPO'"}, status: {phase: "Succeeded"}}' namespace
    for namespace in openshift-tempo-operator elsewhere; do
        state ".resources = {\"ClusterServiceVersion/$namespace/$TEMPO\": ${csv/NS/$namespace}}  + (.resources | with_entries(select(.value.kind != \"ClusterServiceVersion\")))"; mark
        expect 1 "$OBS_APPROVE" "$TEMPO is already installed in $namespace without a Subscription that Git defines"; unchanged
    done
    state ".resources[\"ClusterServiceVersion/elsewhere/$TEMPO\"].metadata.labels = {\"olm.copiedFrom\": \"openshift-tempo-operator\"}"
    expect 0 "$OBS_APPROVE" "$TEMPO is installed and available"; expect 0 "$OBSERVE"
}
dependency_stopped() { # An earlier component without its controller must stop the next stage.
    stages "01-ai platform-rhoai-operator" "02-kueue platform-kueue"; needs KUEUE RHOAI
    expect 0 "$D 01-ai --approve-install-plan $RHOAI"
    state '.resources["Deployment/redhat-ods-operator/rhods-operator-controller"].spec.replicas = 0'; mark
    expect 1 "$D 02-kueue --approve-install-plan $KUEUE" "is scaled to zero" "platform-rhoai-operator is not ready"; unchanged; is "$APP == null"
}

# ---- Lifecycle settings ----

settings_application() { # The controller restores every setting of an Application. Until then, validation reports it.
    local change
    expect 0 "$APPROVE"; save
    while read -r change; do
        restore; state "$change"; expect 1 "$VALIDATE" "Application platform-kueue is not the one in Git"
        FIXTURE="$dir" "$tmp/bin/oc" poll; expect 0 "$VALIDATE"
    done <<EOF
$APP.spec.syncPolicy.automated.enabled = false
$APP.spec.syncPolicy.automated.prune = true
$APP.spec.syncPolicy.syncOptions = ["Replace=true"]
$APP.spec.ignoreDifferences = [{group: "operators.coreos.com", kind: "Subscription", jsonPointers: ["/spec"]}]
$APP.spec.sources = [{repoURL: "https://example.com/x.git"}]
$APP.metadata.finalizers = ["resources-finalizer.argocd.argoproj.io/background"]
del($APP.spec.syncPolicy.automated)
EOF
    restore; state "$APP.spec.syncPolicy.syncOptions = [] | $APP.metadata.annotations[\"argocd.argoproj.io/refresh\"] = \"normal\""; expect 0 "$VALIDATE" # The same meaning as Git.
}
settings_set() { # What a deployment cannot undo stops it before the first write. It restores the rest.
    local change check="$RUN validate 01-kueue"
    expect 0 "$APPROVE"; expect 0 "$check"; save
    while read -r change; do
        restore; state "$SET.$change"; mark
        expect 1 "$check" "The ApplicationSet enterprise-ai-platform differs from 01-kueue"; expect 1 "$DEPLOY" "has settings that Git does not contain"; expect 1 "$SHOW 01-kueue" "has settings that Git does not contain"; unchanged
    done <<'EOF'
spec.strategy = {type: "RollingSync"}
spec.templatePatch = "spec: {}"
spec.ignoreApplicationDifferences = [{jsonPointers: ["/spec/syncPolicy"]}]
spec.template.spec.syncPolicy.syncOptions = ["Replace=true"]
EOF
    while read -r change; do
        restore; state "$SET.$change"; expect 1 "$check" "differs from 01-kueue"; expect 0 "$DEPLOY" "matches 01-kueue"; expect 0 "$check"
    done <<'EOF'
spec.syncPolicy.applicationsSync = "sync"
spec.syncPolicy.preserveResourcesOnDeletion = false
spec.template.spec.syncPolicy.automated.prune = true
metadata.finalizers = []
EOF
    # The API can add empty values.
    restore; state "$SET.spec.generators[0].list.template = {metadata: {}, spec: {project: \"\"}}"; expect 0 "$check"; expect 0 "$DEPLOY"
}
set_errors() { # The controller reports what it could not generate.
    local check="$RUN validate 01-kueue"
    expect 0 "$APPROVE"; save
    state "$SET.status.conditions[0].status = \"True\""; expect 1 "$check" "reports an error"
    restore; state "$SET.status.conditions[1].status = \"False\""; expect 2 "$check" "has not generated every Application yet"
    restore; state "del($SET.status)"; expect 2 "$check" "has not generated every Application yet"
    restore; state "del($SET, $APP)"; fault generated-0; limit=1 expect 1 "$DEPLOY" "did not generate Application platform-kueue"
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
    expect 0 "$APPROVE"; state "del($APP)"; expect 1 "$VALIDATE" "does not exist"
    expect 0 "$DEPLOY" "Argo CD tracks all 3 resources" "!Approved"
}
managed_set() { # An app of apps would overrule a deployment, and an Application belongs to one ApplicationSet.
    expect 0 "$APPROVE"; save; state "$SET.metadata.annotations[\"argocd.argoproj.io/tracking-id\"] = \"root:argoproj.io/ApplicationSet:openshift-gitops/enterprise-ai-platform\""; mark
    expect 1 "$DEPLOY" "Another ApplicationSet named enterprise-ai-platform exists"; unchanged
    restore; state "$SET.metadata.labels = {}"; expect 1 "$DEPLOY" "Another ApplicationSet named"
    restore; state "$APP.metadata.ownerReferences[0].name = \"other\""; mark; expect 1 "$VALIDATE" "The ApplicationSet enterprise-ai-platform does not manage it"; expect 1 "$DEPLOY" "Another Application named platform-kueue exists"; unchanged
    restore; state "del($APP.metadata.ownerReferences)"; expect 1 "$VALIDATE" "The ApplicationSet enterprise-ai-platform does not manage it"
}
validate_unreadable() { expect 0 "$APPROVE"; fault forbidden; expect 2 "$VALIDATE" "could not be read"; }

# ---- Offline check ----

contract() { stages "01-operators $FOUR" "02-workers platform-gpu-workers"; expect 0 "$CHECK" "Checked 5 components in 2 stages"; unchanged; }
rehearsal() { # The disposable ApplicationSet proves something about the real one only while both have the same settings, and so do the two Applications.
    local at=$root/deployment/tests/rehearsal like='walk(if type == "string" and (startswith("gitops/") or . == "{{ .path }}") then "path" else . end)'
    expect 0 "$CHECK"
    json() { ruby -ryaml -rjson -e 'puts JSON.generate(YAML.safe_load(File.read(ARGV[0])))' "$1" | jq -S "$2 | $like"; }
    [[ $(json "$at/applicationset.yaml" '.metadata.name = "x" | del(.spec.generators[0].list.elements, .spec.template.spec.source.kustomize)') == "$(json "$root/$P/argocd/base/applicationset.yaml" '.metadata.name = "x" | del(.spec.generators[0].list.elements)')" ]] || errors="$errors
    the rehearsal does not use the settings of the real ApplicationSet"
    [[ $(json "$at/application.yaml" .spec) == "$(json "$at/applicationset.yaml" .spec.template.spec)" ]] || errors="$errors
    the ApplicationSet would generate another Application than the one that is registered"
    json "$at/applicationset.yaml" . | jq -e '[.metadata.name, .spec.generators[0].list.elements[].name, .spec.template.spec.source.kustomize.namespace] == ["applicationset-rehearsal", "applicationset-rehearsal", "applicationset-rehearsal"]' >/dev/null || errors="$errors
    the rehearsal could touch something else"
}
rehearsal_commands() { # Every command of the rehearsal and the rollback, as a person would run it, against clients that only record. None may act without the guard and a published commit.
    local good=1111111111111111111111111111111111111111 other=2222222222222222222222222222222222222222 case at="$dir/guide" writes='(apply|patch application)'
    mkdir -p "$at/bin"; cp -R "$root/deployment/tests/rehearsal" "$dir/repo/deployment/tests/"
    # Each block ends in "true", because a person goes on typing after an error. Only deploy.sh is left out, which has its own tests.
    : >"$dir/out"; ruby -E UTF-8 -e 'text = ARGV.map { |f| File.read(f) }; text[1] = text[1][/^\*\*Rollback\.\*\*.*?^### /m]
        blocks = text.join("\n").scan(/^ *```bash\n(.*?)^ *```/m).flatten.reject { |b| b.lstrip.start_with?("./deployment/deploy.sh") }
        puts blocks.map { |b| b.gsub("<name>", "platform-kueue").gsub("<earlier directory>", "earlier").gsub(/<pinned commit SHA>/, "\"$PIN\"") + "true\n" }' \
        "$root/deployment/tests/rehearsal/README.md" "$root/deployment/README.md" >"$at/commands"
    cat >"$at/bin/oc" <<'OC'
#!/bin/bash
case "$*" in
    *"whoami --show-server") [[ -n $SERVER ]] && echo "$SERVER" ;;
    *whoami) [[ -n $WHO ]] && echo "$WHO" ;;
    *) echo "$*" >>"$LIVE"; if [[ $* == *"-f -" ]]; then grep targetRevision >>"$LIVE"; fi; [[ $* != "get application,"* ]] || echo "$EXISTS" ;;
esac
OC
    cat >"$at/bin/git" <<'GIT'
#!/bin/bash
case "$1" in
    ls-remote) [[ -n $PIN ]] && printf '%s\trefs/heads/main\n' "$PIN" ;;
    fetch) [[ -z $OFFLINE ]] ;;
    merge-base) [[ $3 == "$GOOD" && $4 == FETCH_HEAD ]] ;;
    *) exit 99 ;;
esac
GIT
    chmod +x "$at/bin/"*
    # guide <setting>...: run all commands and leave what reached the cluster in "$at/live".
    guide() {
        : >"$at/live"
        (cd "$dir/repo" && env -i PATH="$at/bin:$tmp/bin:/bin" SERVER=https://api.demo.invalid:6443 WHO=demo-operator GOOD=$good PIN=$good LIVE="$at/live" "$@" bash "$at/commands" >"$at/out" 2>&1) || true
    }
    guide A=b
    [[ $(grep -cE "^$writes|^delete|^patch configmap" "$at/live") == 10 && $(grep -c "$good" "$at/live") == 4 ]] || errors="$errors
    the commands do not do what the guide describes: $(<"$at/live")"
    grep -q "Nothing named applicationset-rehearsal exists" "$at/out" || errors="$errors
    a clean start is not confirmed"
    guide EXISTS=application/applicationset-rehearsal
    grep -q "Stop: application/applicationset-rehearsal" "$at/out" || errors="$errors
    existing resources are not reported"
    for case in SERVER= SERVER=https://other.invalid:6443 WHO= WHO=someone; do
        guide "$case"
        [[ ! -s $at/live ]] || errors="$errors
    $case: reached the cluster without the guard: $(<"$at/live")"
        ! grep -q "Nothing named" "$at/out" || errors="$errors
    $case: a failed guard looks like a clean start"
    done
    mv "$dir/repo/.env" "$dir/env"; guide A=b; mv "$dir/env" "$dir/repo/.env"
    [[ ! -s $at/live ]] || errors="$errors
    without .env: reached the cluster"
    for case in PIN= PIN=1111111 PIN=refs/heads/main PIN=${good}1 PIN=$other OFFLINE=1; do
        guide "$case"
        ! grep -qE "^$writes" "$at/live" || errors="$errors
    $case: registered, adopted or restored without a verified commit: $(<"$at/live")"
        ! grep -q "^Pinned to" "$at/out" || errors="$errors
    $case: confirmed"
    done
}
cleanup() { # A cache of Git does not count, and everything that the deployment itself leaves does.
    local step=deployment/commands/apply.sh
    : >"$dir/real-git"; expect 0 "$RUN help"
    (cd "$dir/repo" && env -i PATH="$tmp/bin:/bin" TMPDIR="$dir/private" FIXTURE="$dir" git version >/dev/null)
    [[ -e $dir/git-cache/cache ]] && ! left_files || errors="$errors
    a cache of Git counts as a file of the deployment"
    rm "$dir/real-git"
    # Named like the cache of Xcode, because no name is excepted.
    ruby -i -pe 'puts "mktemp \"$TMPDIR/xcrun_db.XXXXXX\" >/dev/null" if $. == 2' "$dir/repo/$step"
    expect 0 "$SHOW 01-kueue"
    left_files || errors="$errors
    a file that the deployment leaves is not noticed"
    rm "$dir/private/"*
}
contract_stages() { # A stage keeps everything from the earlier ones and changes nothing but the list.
    local one=$ST/01-kueue two=$ST/02-link
    stages "01-kueue platform-kueue" "02-link platform-maas-operators"; expect 0 "$CHECK" "Checked 2 components in 2 stages"; cp -R "$dir/repo/$ST" "$dir/kept"
    again() { rm -r "$dir/repo/$ST"; cp -R "$dir/kept" "$dir/repo/$ST"; }
    edit "$two/kustomization.yaml" ../01-kueue ../../base; expect 1 "$CHECK" "$two does not keep every component of the earlier stages"; expect 1 "$DEPLOY" "not valid"; unchanged; again
    printf 'patches:\n  - path: applications.yaml\n    target:\n      kind: ApplicationSet\nresources:\n  - ../01-kueue\n' >"$dir/repo/$two/kustomization.yaml"; echo '[]' >"$dir/repo/$two/applications.yaml"; expect 1 "$CHECK" "$two changes nothing" "No stage in argocd/overlays/ selects $LINK"; again
    edit "$two/applications.yaml" platform-maas-operators platform-kueue; expect 1 "$CHECK" "platform-kueue is selected twice"; again
    edit "$two/applications.yaml" "    name: platform-maas-operators" "    name: platform-maas-operators
    wave: 1"; expect 1 "$CHECK" "$two needs exactly a name and a path"; again
    edit "$two/applications.yaml" "connectivity-link/aggregate" "connectivity-link/features"; expect 1 "$CHECK" "must name operator/, instance/, aggregate/ or an overlay of a component in its own module"; again
    edit "$two/applications.yaml" "$LINK" "gitops/solutions/ai-ops/components/link"; expect 1 "$CHECK" "of a component in its own module"; again
    edit "$one/applications.yaml" "kueue/operator" "kueue/instance"; expect 1 "$CHECK" "$K/instance/kustomization.yaml is missing" "No stage deploys $K/operator"; expect 1 "$DEPLOY" "not valid"; unchanged; again
    printf 'apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: x\n' >"$dir/repo/$two/extra.yaml"; expect 1 "$CHECK" "$two/extra.yaml is misplaced"; edit "$two/kustomization.yaml" "resources:" "resources:
  - extra.yaml"; expect 1 "$CHECK" "$two changes more than the list of components"; again
    rm -r "$dir/repo/$ST"; expect 1 "$CHECK" "$P/argocd has no stage"
}
# solution <name>: give a checkout this solution, with one stage and one component of its own.
solution() {
    local at=gitops/solutions/$1
    mkdir -p "$dir/repo/$at/components/app/instance"; echo "# $1" >"$dir/repo/$at/README.md"; ruby -E UTF-8 -ne 'print unless $_.include?(".sh)")' "$root/$K/README.md" >"$dir/repo/$at/components/app/README.md"
    cp -R "$dir/repo/$P/argocd" "$dir/repo/$at/argocd"; rm -r "$dir/repo/$at/argocd/overlays/"*; mkdir "$dir/repo/$at/argocd/overlays/01-app"
    edit "$at/argocd/base/applicationset.yaml" "name: enterprise-ai-platform" "name: $1"
    cp "$dir/repo/$ST"/01-*/kustomization.yaml "$dir/repo/$at/argocd/overlays/01-app/"
    printf -- '- op: add\n  path: /spec/generators/0/list/elements/-\n  value:\n    name: %s-app\n    path: %s\n' "$1" "$at/components/app/instance" >"$dir/repo/$at/argocd/overlays/01-app/applications.yaml"
    printf 'apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: %s\n  namespace: demo-sandbox\n' "$1" >"$dir/repo/$at/components/app/instance/config.yaml"
    printf 'apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources:\n  - config.yaml\n' >"$dir/repo/$at/components/app/instance/kustomization.yaml"
}
solutions() { # Each solution is found by its directory and builds on the complete Platform. Neither the Platform nor another solution changes.
    local one=gitops/solutions/ai-ops go="$RUN apply ai-ops" builds="--approve-install-plan $KUEUE --approve-install-plan $RHCL"
    small_platform; solution ai-ops; solution ai-data; functional ai-ops-app "$one/components/app"; expect 0 "$CHECK" "Checked 4 components in 4 stages"
    expect 0 "$RUN help" "ai-ops/01-app" "ai-data/01-app" "!ai-ops · planned"; expect 1 "$SHOW app" "app is ambiguous: ai-data/01-app ai-ops/01-app."
    # held <exit code> <text>...: nothing of the solution starts.
    held() { local code=$1; shift; mark; expect "$code" "$go --test" "$@" "nothing new was started" "!ai-ops-app was tested"; unchanged; }
    held 1 "The ApplicationSet enterprise-ai-platform"; expect 0 "$SHOW ai-ops" "This stage follows the Enterprise AI Platform" "Would create Application ai-ops-app"; unchanged
    expect 0 "$RUN apply openshift-ai-foundation --approve-install-plan $KUEUE"; held 1 "Application platform-maas-operators does not exist"
    expect 0 "$RUN apply platform --test $builds" "Validated: the functional tests of models-as-a-service pass"; save
    # Deployed is not enough. The Platform must be ready and pass its functional tests in this run.
    state "$CONTROLLER.status = {}"; held 2 "The Platform is not ready"; restore
    mark; expect 2 "$go" "Ready: the Enterprise AI Platform. It must also pass its functional tests" "Rerun with --test"; unchanged
    echo 1 >"$dir/functional"; held 1 "The functional tests of the Enterprise AI Platform do not pass"; echo 2 >"$dir/functional"; held 2 "do not pass"; echo 0 >"$dir/functional"
    touch "$dir/silent"; held 2 "counts as skipped"; rm "$dir/silent"
    # The Platform is tested before the solution starts, and that also counts at the end of the same run.
    expect 0 "$go --test" "Ready and tested: the Enterprise AI Platform" "The ApplicationSet ai-ops matches 01-app" "ai-ops-app was tested" "Validated: the functional tests of ai-ops pass" "!ai-data" "!incomplete"
    [[ $(grep -c 'platform-kueue was tested' "$dir/out") == 1 ]] || errors="$errors
    the functional tests of the Platform did not run exactly once"
    is '[.resources[] | select(.kind == "ApplicationSet") | .metadata.name] | sort == ["ai-ops", "enterprise-ai-platform"]'; is '.resources["Application/openshift-gitops/ai-data-app"] == null'
    expect 0 "$RUN status" "enterprise-ai-platform · stage 02-models-as-a-service" "ai-ops · stage 01-app" "ai-data · not deployed"
    # A result about a solution includes the Platform and no other solution.
    expect 0 "$RUN validate ai-ops" "Enterprise AI Platform, which this builds on" "platform-maas-operators" "Ready: every check of 01-app passes" "!ai-data"; expect 0 "$RUN test ai-ops" "platform-kueue was tested" "ai-ops-app was tested" "Validated: the functional tests of ai-ops pass"
    touch "$dir/silent"; expect 2 "$RUN test ai-ops" "counts as skipped" "!Validated"; rm "$dir/silent"
    save; state "$CONTROLLER.status = {}"; for at in "validate ai-ops" "test ai-ops" "validate --component ai-ops-app"; do expect 2 "$RUN $at" "!Ready:" "!Validated" "!was tested"; done; restore
    expect 0 "$go" "!was tested" # Nothing new.
    # Without a functional test of its own, a solution can be deployed and never validated.
    expect 1 "$RUN apply ai-data --test" "Ready and tested: the Enterprise AI Platform" "Deployed: every stage up to 01-app" "No functional test covers this target" "Not validated" "!Validated:"
    # A Platform that lacks a component in Git is incomplete, whatever runs.
    printf '| OTHER | `platform-other` | x |\n' >>"$dir/repo/$P/ARCHITECTURE.md"; mark; expect 2 "$RUN validate ai-ops" "The Platform is incomplete. Git does not deploy these parts yet: platform-other" "!Ready:"; unchanged
}
solution_early() { # The Platform of this checkout has one component. A solution and a demo can be planned, and nothing else.
    local demo=demos/rag/gitops name
    solution ai-ops; functional ai-ops-app gitops/solutions/ai-ops/components/app
    mkdir -p "$dir/repo/${demo%/*}"; cp -R "$dir/repo/gitops/solutions/ai-ops" "$dir/repo/$demo"; edit "$demo/argocd/base/applicationset.yaml" "name: ai-ops" "name: rag"
    mv "$dir/repo/$demo/components/app" "$dir/repo/$demo/app"; rm -r "$dir/repo/$demo/components" "$dir/repo/$demo/README.md"; edit "$demo/app/instance/config.yaml" "name: ai-ops" "name: rag"
    edit "$demo/argocd/overlays/01-app/applications.yaml" ai-ops-app rag-app; edit "$demo/argocd/overlays/01-app/applications.yaml" gitops/solutions/ai-ops/components/app "$demo/app"
    expect 0 "$APPROVE"; mark
    for name in ai-ops rag; do
        expect 0 "$SHOW $name" "The Platform is incomplete. Git does not deploy these parts yet:" "Would create Application $name-app"
        expect 2 "$RUN apply $name --test" "The Platform is incomplete" "The Platform is not ready, so nothing new was started"; expect 2 "$RUN apply $name" "nothing new was started"
        expect 1 "$RUN validate $name" "The Platform is incomplete" "!Ready:"
    done; unchanged
}
contract_solutions() { # One owner across all of them, and nothing below a solution builds on it.
    local one=gitops/solutions/ai-ops two=gitops/solutions/ai-data
    solution ai-ops; solution ai-data; expect 0 "$CHECK"; cp -R "$dir/repo" "$dir/kept"
    again() { rm -rf "$dir/repo"; cp -R "$dir/kept" "$dir/repo"; }
    edit "$two/components/app/instance/config.yaml" "name: ai-data" "name: ai-ops"; expect 1 "$CHECK" "ConfigMap demo-sandbox/ai-ops belongs to both ai-data-app and ai-ops-app"; again
    edit "$two/argocd/overlays/01-app/applications.yaml" "$two/components" "$one/components"; expect 1 "$CHECK" "of a component in its own module, not $one/components/app/instance"; again
    edit "$ST/01-kueue/applications.yaml" "$K/operator" "$one/components/app/instance"; expect 1 "$CHECK" "of a component in its own module, not $one/components/app/instance"; again
    edit "$K/operator/kustomization.yaml" "  - namespace.yaml" "  - namespace.yaml
  - ../../../../solutions/ai-ops/components/app/instance"; expect 1 "$CHECK" "which is outside $K"; again
    edit "$P/ARCHITECTURE.md" "    RHOAI --> CORE" "    AIOPS --> CORE"; expect 1 "$CHECK" "has a line that this check cannot read"; again
    edit "$two/argocd/base/applicationset.yaml" "name: ai-data" "name: ai-ops"; expect 1 "$CHECK" "$two/argocd/base must hold one ApplicationSet with the name of its module"; again
    # AI Ops is also the name of a scenario.
    mkdir -p "$dir/repo/demos/ai-ops/gitops"; cp -R "$dir/repo/$one/argocd" "$dir/repo/demos/ai-ops/gitops/argocd"; expect 1 "$CHECK" "demos/ai-ops/gitops and $one would share the ApplicationSet ai-ops"
}
contract_bootstrap() { # Bootstrap delivers what the ApplicationSets need, so none of them may manage it.
    edit "$ST/01-kueue/applications.yaml" "$K/operator" deployment/bootstrap/instance; expect 1 "$CHECK" "of a component in its own module, not deployment/bootstrap/instance"
    edit "$ST/01-kueue/applications.yaml" deployment/bootstrap/instance "$K/operator"; expect 0 "$CHECK"
    cp "$dir/repo/deployment/bootstrap/instance/controller-role-binding.yaml" "$dir/repo/$K/operator/"; edit "$K/operator/kustomization.yaml" "  - namespace.yaml" "  - namespace.yaml
  - controller-role-binding.yaml"; expect 1 "$CHECK" "belongs to both the bootstrap and platform-kueue"
}
contract_demo() { # A demo has its own ApplicationSet. A reusable module cannot select its components.
    local demo=demos/rag/gitops
    mkdir -p "$dir/repo/$demo/app/instance"; cp "$dir/repo/$K/README.md" "$dir/repo/$demo/app/"; cp -R "$dir/repo/$P/argocd" "$dir/repo/$demo/argocd"
    edit "$demo/argocd/base/applicationset.yaml" "name: enterprise-ai-platform" "name: rag"
    edit "$demo/argocd/overlays/01-kueue/applications.yaml" platform-kueue demo-app; edit "$demo/argocd/overlays/01-kueue/applications.yaml" "$K/operator" "$demo/app/instance"
    printf 'apiVersion: v1\nkind: ConfigMap\nmetadata:\n  name: demo-app\n  namespace: demo-sandbox\n' >"$dir/repo/$demo/app/instance/config.yaml"
    printf 'apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources:\n  - config.yaml\n' >"$dir/repo/$demo/app/instance/kustomization.yaml"
    expect 0 "$CHECK" "Checked 2 components in 2 stages"; expect 2 "$RUN apply --stage rag/01-kueue --test" "The Platform is incomplete" "nothing new was started"; unchanged
    mkdir -p "$dir/repo/demos/rag/fixtures"; application platform-kueue "$dir/repo/demos/rag/fixtures/application.yaml"; expect 0 "$CHECK"
    edit "$ST/01-kueue/applications.yaml" "$K/operator" "$demo/app/instance"; expect 1 "$CHECK" "of a component in its own module, not $demo/app/instance"
    edit "$ST/01-kueue/applications.yaml" "$demo/app/instance" "$K/operator"; edit "$demo/argocd/base/applicationset.yaml" "name: rag" "name: enterprise-ai-platform"; expect 1 "$CHECK" "$demo/argocd/base must hold one ApplicationSet with the name of its module"
}
contract_inventory() { # The inventory names the entry point, so a component cannot move or change its source unnoticed.
    edit "$P/ARCHITECTURE.md" '| `platform-kueue` |' '| `platform-queue` |'; expect 1 "$CHECK" "does not match the inventory"
    edit "$P/ARCHITECTURE.md" '| `platform-queue` |' '| `platform-kueue` |'; expect 0 "$CHECK"
    mv "$dir/repo/$K" "$dir/repo/$P/components/kueue"; edit "$ST/01-kueue/applications.yaml" redhat-build-of-kueue kueue; expect 1 "$CHECK" "platform-kueue in $P/components/kueue/operator does not match the inventory"
}
contract_graph() { # The stages must follow the protected graph.
    stages "01-both platform-kueue platform-rhoai-operator"; expect 0 "$CHECK"
    needs KUEUE RHOAI; expect 1 "$CHECK" "platform-kueue needs platform-rhoai-operator, which must be in an earlier stage"; expect 1 "$SHOW 01-both" "not valid"
    stages "01-kueue platform-kueue" "02-ai platform-rhoai-operator"; expect 1 "$CHECK" "platform-kueue needs platform-rhoai-operator, which must be in an earlier stage"
    stages "01-ai platform-rhoai-operator" "02-kueue platform-kueue"; expect 0 "$CHECK"
    stages "01-kueue platform-kueue"; expect 1 "$CHECK" "platform-kueue needs platform-rhoai-operator, which no stage selects"
    edit "$P/ARCHITECTURE.md" "RHOAI --> KUEUE" "RHOAI ==> KUEUE"; expect 1 "$CHECK" "a line that this check cannot read: RHOAI ==> KUEUE"
}
# application <ID> <file>: an Application, as someone could write it by hand. direct <ID> <path> [<revision>]: one that is registered without the ApplicationSet.
application() { printf 'apiVersion: argoproj.io/v1alpha1\nkind: Application\nmetadata:\n  name: %s\n  namespace: openshift-gitops\n' "$1" >"$2"; }
direct() {
    state ".resources[\"Application/openshift-gitops/$1\"] = {kind: \"Application\", metadata: {namespace: \"openshift-gitops\", name: \"$1\", labels: {\"app.kubernetes.io/managed-by\": \"rhai-demo\"}},
        spec: {project: \"rhai-demo\", source: {repoURL: \"https://github.com/adnan-drina/rhai-demo.git\", path: \"$2\", targetRevision: \"${3:-refs/heads/main}\"}, destination: {server: \"https://kubernetes.default.svc\"}, syncPolicy: {automated: {prune: false, selfHeal: true}}}}"
    FIXTURE="$dir" "$tmp/bin/oc" poll
}
contract_set() { # The settings that keep deployed resources safe and every Application inside the project.
    local base=$P/argocd/base/applicationset.yaml old new text
    cp "$dir/repo/$base" "$dir/kept"
    while IFS='|' read -r old new text; do
        edit "$base" "$old" "$new"; expect 1 "$CHECK" "$P/argocd/base $text"; expect 1 "$DEPLOY" "not valid"; unchanged; cp "$dir/kept" "$dir/repo/$base"
    done <<'EOF'
prune: false|prune: true|must synchronize and self-heal automatically, and never prune
selfHeal: true|selfHeal: false|must synchronize and self-heal automatically, and never prune
applicationsSync: create-update|applicationsSync: sync|must never delete Applications or their resources
preserveResourcesOnDeletion: true|preserveResourcesOnDeletion: false|must never delete Applications or their resources
- resources-finalizer.argocd.argoproj.io|- other|must never delete Applications or their resources
project: rhai-demo|project: default|must use the project rhai-demo
targetRevision: refs/heads/main|targetRevision: HEAD|must use the project rhai-demo, main of this repository
path: '{{ .path }}'|path: gitops|must use the project rhai-demo
name: enterprise-ai-platform|name: other|must hold one ApplicationSet with the name of its module
  goTemplate: true|  strategy: {type: RollingSync}|uses more than an empty list generator and the approved settings: strategy
      project: rhai-demo|      ignoreDifferences: []|must use the project rhai-demo
- list:|- clusters:|uses more than an empty list generator
EOF
    expect 0 "$CHECK"
}
generated_application() { # The Application is the one that was registered directly before, now with an owner.
    expect 0 "$APPROVE"; cp "$dir/state.json" "$dir/generated"
    state "del($SET, $APP)"; direct platform-kueue "$K/operator"
    [[ $(jq -S "$APP | .spec, .metadata.labels, .metadata.name" "$dir/generated") == "$(jq -S "$APP | .spec, .metadata.labels, .metadata.name" "$dir/state.json")" ]] || errors="$errors
    the generated Application differs from the direct one"
    jq -e "$APP.metadata.finalizers == []" "$dir/generated" >/dev/null || errors="$errors
    deleting the Application would delete its resources"
}
# commit <SHA>: record this checkout as a commit. publish <SHA>: move main to it, and Argo CD notices. switch <SHA>: check it out.
commit() { mkdir -p "$dir/revisions"; cp -R "$dir/repo" "$dir/revisions/$1"; echo "$1" >>"$dir/revisions/log"; }
publish() { echo "$1" >"$dir/revisions/main"; FIXTURE="$dir" "$tmp/bin/oc" poll; }
switch() { rm -rf "$dir/repo"; cp -R "$dir/revisions/$1" "$dir/repo"; }
# continuous: every resource is still the one from before the move. Only Applications change.
continuous() { [[ $(jq -S '.resources | with_entries(select(.value.kind | startswith("Application") | not))' "$dir/state.json") == "$(jq -S '.resources | with_entries(select(.value.kind | startswith("Application") | not))' "$dir/before")" ]] || errors="$errors
    a resource changed: $1"; }
# sources <text>...: "<directory> <revision> <owner>" of the Applications of Kueue, Connectivity Link and the observability Operators, in this order.
sources() {
    local found
    found=$(jq -r '["platform-kueue", "platform-maas-operators", "platform-observability-operators"][] as $id | .resources["Application/openshift-gitops/\($id)"]
        | "\(.spec.source.path | split("/")[3]) \(.spec.source.targetRevision[0:9]) \(.metadata.ownerReferences // [] | if . == [] then "direct" else "set" end)"' "$dir/state.json")
    [[ $found == "$(printf '%s\n' "$@")" ]] || errors="$errors
    unexpected sources: $(tr '\n' ',' <<<"$found")"
}
adopted() { # deployment/README.md, "Move to the ApplicationSet": from pinned direct Applications, with an interruption, a rerun and the way back.
    local ids="platform-kueue platform-maas-operators platform-observability-operators" main=refs/head id
    local all="--take-over platform-kueue --take-over platform-maas-operators --take-over platform-observability-operators" move="$D 01-operators"
    local old new approve="--approve-install-plan $KUEUE --approve-install-plan $RHCL --approve-install-plan $COO --approve-install-plan $OTEL --approve-install-plan $TEMPO"
    old=$(printf 'c%.0s' {1..40}) new=$(printf 'e%.0s' {1..40})
    stages "01-operators $ids"; cp -R "$dir/repo" "$dir/moved"
    # The earlier commit has other directory names.
    mv "$dir/repo/$K" "$dir/repo/$P/components/kueue"; mv "$dir/repo/$LINK" "$dir/repo/$P/components/link"; mv "$dir/repo/$P/components/observability-operators" "$dir/repo/$P/components/watch"
    for id in redhat-build-of-kueue:kueue redhat-connectivity-link:link observability-operators:watch; do edit "$ST/01-operators/applications.yaml" "components/${id%:*}/" "components/${id#*:}/"; edit "$P/ARCHITECTURE.md" "components/${id%:*}/" "components/${id#*:}/"; done
    commit "$old"; publish "$old"; expect 0 "$move $approve"
    # The Applications as the earlier tooling registered and pinned them.
    state "del($SET) | .resources |= with_entries(select(.value.kind != \"Application\"))"
    direct platform-kueue "$P/components/kueue/operator" "$old"; direct platform-maas-operators "$P/components/link/aggregate" "$old"; direct platform-observability-operators "$P/components/watch/operator" "$old"
    sources "kueue ccccccccc direct" "link ccccccccc direct" "watch ccccccccc direct"; cp "$dir/state.json" "$dir/before"
    rm -r "$dir/repo"; mv "$dir/moved" "$dir/repo"; commit "$new"; publish "$new"; sources "kueue ccccccccc direct" "link ccccccccc direct" "watch ccccccccc direct"; continuous "published"
    # Nothing is adopted unless someone names every Application.
    mark; expect 0 "${move/apply --stage/plan}" "platform-kueue was registered directly. The ApplicationSet would move it from $P/components/kueue/operator at $old to $K/operator at refs/heads/main" "--take-over platform-observability-operators"
    expect 2 "$move" "deploy with: --take-over platform-kueue"; expect 2 "$move --take-over platform-kueue --take-over platform-maas-operators" "deploy with: --take-over platform-observability-operators"; unchanged
    # Interrupted after the first. The others still read their pinned commit, and the same command continues.
    fault generated-1; limit=1 expect 1 "$move $all" "did not generate Application platform-maas-operators"
    # The interrupted state can be read, and it does not pass.
    expect 2 "$RUN validate 01-operators" "has not moved these Applications to main yet: platform-maas-operators, platform-observability-operators" "Synced and Healthy at eeeeeeeeeeee" "!Ready:"
    save; state "$SET.status.conditions[1].status = \"True\""; expect 1 "$RUN validate 01-operators" "Mixed revisions" "!Ready:"; restore
    sources "redhat-build-of-kueue $main set" "link ccccccccc direct" "watch ccccccccc direct"; continuous "interrupted"; cp "$dir/state.json" "$dir/interrupted"
    # The controller finishes by itself once it runs again, and a rerun confirms it.
    fault none; FIXTURE="$dir" "$tmp/bin/oc" poll; sources "redhat-build-of-kueue $main set" "redhat-connectivity-link $main set" "observability-operators $main set"; continuous "continued"
    expect 0 "$move" "Synced and Healthy at eeeeeeeeeeee" "The ApplicationSet enterprise-ai-platform matches 01-operators" "!Approved"; expect 0 "${move/apply --stage/plan}" "Unchanged: Application platform-kueue" "!Would"; continuous "moved"
    # A source that is not there yet leaves the resources alone.
    cp "$dir/before" "$dir/state.json"; fault no-source-platform-maas-operators; limit=1 expect 1 "$move $all" "platform-maas-operators did not sync commit eeeeeeeeeeee" "ComparisonError"; continuous "without a source"
    # Back: delete the ApplicationSet, which releases the Applications, and give each its earlier source.
    cp "$dir/interrupted" "$dir/state.json"; fault none; FIXTURE="$dir" "$tmp/bin/oc" release; sources "redhat-build-of-kueue $main direct" "link ccccccccc direct" "watch ccccccccc direct"; continuous "released"
    state "$APP.spec.source |= (.path = \"$P/components/kueue/operator\" | .targetRevision = \"$old\")"; FIXTURE="$dir" "$tmp/bin/oc" poll
    sources "kueue ccccccccc direct" "link ccccccccc direct" "watch ccccccccc direct"; continuous "rolled back"; is "$APP.status.sync.status == \"Synced\""
}
moved() { # Later a component can move to another directory. Pin the ApplicationSet, publish, then return to main.
    local old new; old=$(printf 'c%.0s' {1..40}) new=$(printf 'e%.0s' {1..40})
    cp -R "$dir/repo" "$dir/moved"; mv "$dir/moved/$K" "$dir/moved/$P/components/kueue"
    commit "$old"; publish "$old"; expect 0 "$APPROVE"; cp "$dir/state.json" "$dir/before"
    mark; expect 2 "$DEPLOY --revision $new" "does not have commit"; unchanged
    expect 0 "$DEPLOY --revision $old" "Synced and Healthy at cccccccccccc"; is "$SET.spec.template.spec.source.targetRevision == \"$old\""
    rm -r "$dir/repo"; mv "$dir/moved" "$dir/repo"; edit "$ST/01-kueue/applications.yaml" redhat-build-of-kueue kueue; edit "$P/ARCHITECTURE.md" redhat-build-of-kueue/operator kueue/operator
    commit "$new"; publish "$new"; continuous "published"; is "$APP.status.sync.status == \"Synced\""
    expect 0 "$SHOW 01-kueue" "Would update Application platform-kueue"; expect 1 "$DEPLOY --revision $old" "differs from commit cccccccccccc"
    expect 0 "$DEPLOY" "Synced and Healthy at eeeeeeeeeeee" "!Approved"; continuous "moved"; is "$APP.spec.source.path == \"$P/components/kueue/operator\""
}
contract_misplaced() { # Applications written by hand, retired directories and directories without a descriptor.
    local at
    stages "01-both platform-kueue platform-maas-operators"
    for at in gitops/{applications,demos}/platform-kueue.yaml gitops/solutions/ai-ops/application.yaml deployment/set.yaml $P/argocd/application.yaml $ST/01-both/more.yaml "$K/application.yaml" "$K/operator/second.yaml" "$LINK/tests/application.yaml"; do
        mkdir -p "$dir/repo/${at%/*}"; application platform-kueue "$dir/repo/$at"
        if [[ $at == */tests/* ]]; then expect 0 "$CHECK"; else expect 1 "$CHECK" "$at registers an Application. Select the component in a stage"; fi
        rm "$dir/repo/$at"
    done
    # Every notation counts.
    application platform-kueue "$dir/one"; mkdir -p "$dir/repo/deployment/more"
    sed 's/^kind: .*/"kind": "Application"/' "$dir/one" >"$dir/repo/deployment/more/quoted.yaml"; cp "$dir/one" "$dir/repo/deployment/more/short.yml"
    echo '{"kind": "List", "items": [{"apiVersion": "argoproj.io/v1alpha1", "kind": "ApplicationSet"}]}' >"$dir/repo/deployment/more/nested.json"
    expect 1 "$CHECK" "more/quoted.yaml registers" "more/short.yml registers" "more/nested.json registers"; rm -r "$dir/repo/deployment/more"
    for at in "$P/infrastructure/compute/kueue" "$P/components/deeper/kueue/operator" gitops/solutions/ai-appdev/portal gitops/02-ai-development-platform gitops/bootstrap; do
        mkdir -p "$dir/repo/$at"; echo '# Notes' >"$dir/repo/$at/notes.md"; expect 1 "$CHECK" "$(if [[ $at == *deeper* ]]; then echo "No stage in argocd/overlays/ selects $P/components/deeper"; else echo "$at/notes.md is misplaced"; fi)"
        rm -rf "$dir/repo/$P/infrastructure" "$dir/repo/$P/components/deeper" "$dir/repo/gitops/solutions" "$dir/repo/gitops/02-ai-development-platform" "$dir/repo/gitops/bootstrap"
    done
    mkdir -p "$dir/repo/$P/components/mlflow"; echo '# Planned' >"$dir/repo/$P/components/mlflow/README.md"; expect 1 "$CHECK" "No stage in argocd/overlays/ selects $P/components/mlflow, so nothing deploys it"; rm -r "$dir/repo/$P/components/mlflow"
    expect 0 "$CHECK"
}
contract_sources() { # operator/ installs, instance/ configures and aggregate/ combines them. Nothing else is built.
    stages "01-both platform-kueue platform-maas-operators"
    mkdir -p "$dir/repo/$K/manifests"; cp "$dir/repo/$K/operator/"* "$dir/repo/$K/manifests/"; expect 1 "$CHECK" "$K/manifests is outside operator/, instance/, aggregate/" "No stage deploys $K/manifests"; rm -r "$dir/repo/$K/manifests"
    edit "$LINK/aggregate/kustomization.yaml" "  - ../instance
" ""; expect 1 "$CHECK" "$LINK/aggregate must combine ../operator and ../instance" "No stage deploys $LINK/instance"
    edit "$LINK/aggregate/kustomization.yaml" "  - ../operator" "  - ../operator
  - ../instance"; expect 0 "$CHECK"
    mv "$dir/repo/$LINK/operator/subscription.yaml" "$dir/repo/$LINK/instance/"; edit "$LINK/operator/kustomization.yaml" "subscription.yaml" "../instance/subscription.yaml"
    expect 1 "$CHECK" "$LINK/instance/subscription.yaml installs an Operator. It belongs in $LINK/operator"
}
contract_operator() { # operator/ installs: a Subscription with its namespace, and no configuration.
    stages "01-operators $FOUR"
    local file
    for file in subscription namespace operator-group; do
        cp "$dir/repo/$K/operator/$file.yaml" "$dir/kept"; rm "$dir/repo/$K/operator/$file.yaml"; edit "$K/operator/kustomization.yaml" "  - $file.yaml
" ""
        if [[ $file == subscription ]]; then expect 1 "$CHECK" "$K/operator installs no Operator, because it has no Subscription" "!must name the APIs"
        else expect 1 "$CHECK" "$K/operator needs the Namespace openshift-kueue-operator and an OperatorGroup in it"; fi
        expect 1 "$D 01-operators" "not valid"; unchanged
        mv "$dir/kept" "$dir/repo/$K/operator/$file.yaml"; edit "$K/operator/kustomization.yaml" "resources:" "resources:
  - $file.yaml"; expect 0 "$CHECK"
    done
    # One of three Subscriptions. Removing a file completely is an ordinary change.
    local obs=$P/components/observability-operators/operator
    edit "$obs/kustomization.yaml" "  - tempo-subscription.yaml
" ""; mv "$dir/repo/$obs/tempo-subscription.yaml" "$dir/kept"; expect 0 "$CHECK"
    mv "$dir/kept" "$dir/repo/$obs/tempo-subscription.yaml"; edit "$obs/kustomization.yaml" "resources:" "resources:
  - tempo-subscription.yaml"; expect 0 "$CHECK"
    mv "$dir/repo/$LINK/instance/kuadrant.yaml" "$dir/repo/$LINK/operator/"; edit "$LINK/instance/kustomization.yaml" "  - kuadrant.yaml
" ""; edit "$LINK/operator/kustomization.yaml" "resources:" "resources:
  - kuadrant.yaml"
    expect 1 "$CHECK" "$LINK/operator/kuadrant.yaml configures a product with Kuadrant. It belongs in $LINK/instance"
}
contract_orphans() { # A resource that nothing builds would be missing without anyone noticing.
    local at
    for at in manifests/extra.yaml manifests/deeper/extra.yml extra.yaml notes/extra.json instance/extra.yaml operator/old/extra.yaml; do
        mkdir -p "$(dirname "$dir/repo/$K/$at")"
        if [[ $at == *.json ]]; then echo '{"kind": "ConfigMap", "apiVersion": "v1", "metadata": {"name": "extra"}}' >"$dir/repo/$K/$at"; else printf '"kind": ConfigMap\napiVersion: v1\nmetadata: {name: extra}\n' >"$dir/repo/$K/$at"; fi
        expect 1 "$CHECK" "$K/$at holds a resource that no stage deploys"; expect 1 "$DEPLOY" "not valid"
        rm "$dir/repo/$K/$at"; expect 0 "$CHECK"
    done
    # Test data and settings that are no resources stay allowed.
    mkdir -p "$dir/repo/$K/tests" "$dir/repo/$K/benchmarks"; cp "$dir/repo/$K/operator/namespace.yaml" "$dir/repo/$K/tests/"; echo '{"name": "latency", "model": {"kind": "chat"}}' >"$dir/repo/$K/benchmarks/latency.json"; expect 0 "$CHECK"
}
contract_aggregate() { # aggregate/ combines the two sources and changes nothing. Features belong to a source.
    stages "01-link platform-maas-operators"
    local file=$LINK/aggregate/kustomization.yaml extra key
    cp "$dir/repo/$file" "$dir/kept"
    for extra in 'commonAnnotations: {example.com/changed: "true"}' 'labels: [{pairs: {a: b}}]' 'namePrefix: x-' 'namespace: other' 'patches: [{path: ../instance/kuadrant.yaml}]' 'images: [{name: a, newTag: b}]' 'components: [../instance/features/x]'; do
        { cat "$dir/kept"; echo "$extra"; } >"$dir/repo/$file"; key=${extra%%:*}; expect 1 "$CHECK" "$LINK/aggregate only combines the two sources. Move $key to operator/ or instance/"
    done
    sed 's/kind: Kustomization/kind: Component/' "$dir/kept" >"$dir/repo/$file"; expect 1 "$CHECK" "$LINK/aggregate only combines the two sources"
    cp "$dir/kept" "$dir/repo/$file"; expect 0 "$CHECK"
    # The same change is fine as a feature of its source.
    mkdir -p "$dir/repo/$LINK/instance/features/note"
    printf 'apiVersion: kustomize.config.k8s.io/v1alpha1\nkind: Component\npatches:\n  - path: kuadrant.yaml\n' >"$dir/repo/$LINK/instance/features/note/kustomization.yaml"
    printf 'apiVersion: kuadrant.io/v1beta1\nkind: Kuadrant\nmetadata:\n  name: kuadrant\n  namespace: kuadrant-system\nspec:\n  observability:\n    enable: true\n' >"$dir/repo/$LINK/instance/features/note/kuadrant.yaml"
    printf 'components:\n  - features/note\n' >>"$dir/repo/$LINK/instance/kustomization.yaml"; expect 0 "$CHECK"
    edit "$LINK/instance/kustomization.yaml" "resources:" "resources:
  - ../operator"; expect 1 "$CHECK" "$LINK/instance uses ../operator from another source"
}
contract_gates() { # Two gates of one product keep separate Applications, steps and readiness.
    stages "01-operators $FOUR" "02-core platform-rhoai-core"; expect 0 "$CHECK" "Checked 5 components"
    expect 0 "$D 01-operators --approve-install-plan $KUEUE --approve-install-plan $RHCL --approve-install-plan $RHOAI --approve-install-plan $COO --approve-install-plan $OTEL --approve-install-plan $TEMPO" "One default storage class" "The cluster serves the 2 API(s) of rhods-operator" "!dashboard"
}
contract_apis() { # The build alone cannot say which APIs the platform requires, so each Subscription names them.
    local file=$K/operator/subscription.yaml needs="Subscription openshift-kueue-operator/kueue-operator in platform-kueue must name the APIs that the platform requires" value
    stages "01-operators $FOUR"; expect 0 "$CHECK"; cp "$dir/repo/$file" "$dir/kept"
    for value in '""' 'Kueue' '"kueues.kueue.openshift.io; rm"'; do
        ruby -E UTF-8 -e 's = File.read(ARGV[0]); s.sub!(/required-apis: >-\n.*\n/) { "required-apis: #{ARGV[1]}\n" } or abort; File.write(ARGV[0], s)' "$dir/repo/$file" "$value"; expect 1 "$CHECK" "$needs"; cp "$dir/kept" "$dir/repo/$file"
    done
    edit "$file" "rhai-demo/required-apis" "example.com/other"; expect 1 "$CHECK" "$needs"; expect 1 "$D 01-operators" "not valid"; unchanged
}
contract_declarative() { # gitops/ holds manifests and guides. A step is an exception that lives under deployment/ and that the README explains.
    local at steps=deployment/lib/platform/extra.sh only="is a script. Declare what it does"
    stages "01-operators $FOUR"; find "$dir/repo/gitops" -name '*.sh' | grep -q . && errors="$errors
    gitops/ still has a script"
    for at in "$K/validate.sh" "$K/operator/hook.py" "$K/tests/functional.sh" "$P/argocd/render.rb" deployment/bootstrap/bootstrap.sh; do
        mkdir -p "$(dirname "$dir/repo/$at")"; echo true >"$dir/repo/$at"; expect 1 "$CHECK" "$at $only"; expect 1 "$D 01-operators" "not valid"; unchanged; rm "$dir/repo/$at"
    done
    chmod +x "$dir/repo/$K/operator/namespace.yaml"; expect 1 "$CHECK" "$K/operator/namespace.yaml $only"; chmod -x "$dir/repo/$K/operator/namespace.yaml"
    printf '#!/bin/sh\n' >"$dir/repo/$K/run"; expect 1 "$CHECK" "$K/run $only"; rm "$dir/repo/$K/run"; expect 0 "$CHECK"
    printf 'validate_platform_kueue() {\n    finish\n}\n' >"$dir/repo/$steps"; expect 1 "$CHECK" "$K/README.md does not explain validate_platform_kueue in $steps"
    printf '\nA [step](../../../../%s) checks something that no status reports.\n' "$steps" >>"$dir/repo/$K/README.md"; expect 0 "$CHECK"
    printf 'validate_platform_kueue() {\n    finish\n}\n' >>"$dir/repo/deployment/lib/platform/operators.sh"; expect 1 "$CHECK" "validate_platform_kueue is defined more than once"
}
declarative() { # A new component without any Bash: deployed, held back until its resource is ready and noticed when that changes.
    local at=$P/components/example new="$D 02-example" W='.resources["Widget/kuadrant-system/w"]' check="$RUN validate --component platform-example"
    stages "01-link platform-maas-operators"; expect 0 "$D 01-link --approve-install-plan $RHCL"
    mkdir -p "$dir/repo/$at/instance" "$dir/repo/$ST/02-example"; cp "$root/$K/README.md" "$dir/repo/$at/README.md"
    ruby -E UTF-8 -i -ne 'print unless $_.include?(".sh)")' "$dir/repo/$at/README.md"
    printf 'apiVersion: kuadrant.io/v1beta1\nkind: Widget\nmetadata:\n  name: w\n  namespace: kuadrant-system\n' >"$dir/repo/$at/instance/widget.yaml"
    printf 'resources:\n  - widget.yaml\n' >"$dir/repo/$at/instance/kustomization.yaml"
    sed 's/01-link/02-example/' "$dir/repo/$ST/01-link/kustomization.yaml" | sed 's|\.\./\.\./base|../01-link|' >"$dir/repo/$ST/02-example/kustomization.yaml"
    printf -- '- op: add\n  path: /spec/generators/0/list/elements/-\n  value:\n    name: platform-example\n    path: %s\n' "$at/instance" >"$dir/repo/$ST/02-example/applications.yaml"
    edit "$P/ARCHITECTURE.md" '| `platform-kueue` |' '| `platform-example` | `components/example/instance` | | |
| X | `platform-kueue` |'
    edit "deployment/bootstrap/instance/controller-role.yaml" "    resources: [kuadrants]" "    resources: [kuadrants, widgets]"
    expect 0 "$CHECK" "Checked 2 components"
    # Argo CD calls it healthy, because it has no rule for this kind.
    limit=15 expect 2 "$new" "Application platform-example is Synced and Healthy" "Widget w is not ready (no status that this check knows)" "Stopped at platform-example"
    state "$W.status = {conditions: [{type: \"Ready\", status: \"True\"}]}"; expect 0 "$new" "Every custom resource of platform-example reports that it is ready (1)"
    state "$W.status.conditions[0] |= (.status = \"False\" | .reason = \"Broken\")"; expect 2 "$check" "Widget w is not ready (Ready: Broken)" "oc describe Widget w -n kuadrant-system"; expect 2 "$check --deployed" "Broken"
}
status_shapes() { # The shared validation reads the main condition and the phase of any custom resource. Whatever it does not know is pending.
    local ready='{type: "Ready", status: "True"}' status want text
    stages "01-link platform-maas-operators"
    cat >"$dir/repo/probe.sh" <<'EOF'
source deployment/lib/gitops.sh
begin
echo '{"apiVersion": "example.com/v1", "kind": "'"$1"'", "metadata": {"name": "x"}}' | jq -c --slurpfile live "$FIXTURE/live.json" '{want: ., live: $live[0]}' >"$work/owned"
check_status platform-x "${2:-}"
finish
EOF
    probe() { jq -n "{metadata: {name: \"x\", generation: 2}, status: $1}" >"$dir/live.json"; }
    while IFS='|' read -r want status text; do probe "$status"; expect "$want" "probe.sh Thing" "$text"; done <<EOF
0|{observedGeneration: 2, conditions: [$ready]}|reports that it is ready
0|{conditions: [{type: "Available", status: "True"}, {type: "Degraded", status: "False"}, {type: "Progressing", status: "False"}]}|reports that it is ready
0|{phase: "Bound"}|reports that it is ready
0|{state: "ready"}|reports that it is ready
0|{phase: "Ready", conditions: [$ready, {type: "TrainerReady", status: "False", reason: "Removed"}, {type: "OptionalReady", status: "False", severity: "Info"}]}|reports that it is ready
0|{conditions: [{type: "Programmed", status: "True"}, {type: "LoadBalancerReady", status: "False", reason: "LoadBalancerPending"}]}|reports that it is ready
2|{}|no status that this check knows
2|{conditions: [{type: "Reconciled", status: "True"}]}|no status that this check knows
2|{observedGeneration: 1, conditions: [$ready]}|it has not processed the last change
2|{conditions: [{type: "Ready", status: "True", observedGeneration: 1}]}|it has not processed the last change
2|{conditions: [{type: "Ready", status: "Unknown"}, {type: "Available", status: "True"}]}|Ready: Unknown
2|{phase: "Progressing", conditions: [{type: "Available", status: "True"}]}|(Progressing)
2|{state: "notReady"}|(notReady)
2|{conditions: [{type: "Available", status: "True"}, {type: "Degraded", status: "True", reason: "Disk"}]}|Degraded: Disk
2|{phase: "Ready", conditions: [$ready, {type: "KserveReady", status: "False", reason: "Error"}]}|waiting for KserveReady
EOF
    # A model may wait for a GPU. That is no failure and holds up nothing else, but it is not ready either.
    probe '{conditions: [{type: "Ready", status: "False"}]}'
    expect 2 "probe.sh LLMInferenceService" "is not ready, because GPU capacity is paused"; expect 0 "probe.sh LLMInferenceService --deployed" "is deployed and not ready, because GPU capacity is paused"
    state '.resources["Node//gpu"] = {kind: "Node", metadata: {name: "gpu"}, status: {allocatable: {"nvidia.com/gpu": "1"}}}'
    expect 2 "probe.sh LLMInferenceService --deployed" "is not ready (Ready: False)"
    probe "{conditions: [$ready]}"; expect 0 "probe.sh LLMInferenceService" "reports that it is ready"
    jq '.metadata.annotations = {"serving.kserve.io/stop": "true"}' "$dir/live.json" >"$dir/live.new"; mv "$dir/live.new" "$dir/live.json"; expect 2 "probe.sh LLMInferenceService" "GPU capacity is paused"
}
gpu_offered() { # A GPU worker without a GPU is a finding, even if every Operator reports that it is ready.
    local at="$STEP validate platform-nvidia-gpu-operator"
    all_steps "$dir/repo"
    expect 0 "$at --deployed" "No GPU worker is running"; expect 2 "$at" "No GPU worker is running"
    state '.resources["Node//gpu"] = {kind: "Node", metadata: {name: "gpu", labels: {"cluster-api/accelerator": "x"}}, status: {allocatable: {}}}'; expect 2 "$at --deployed" "0 of 1 GPU worker(s) offer a GPU"
    state '.resources["Node//gpu"].status.allocatable["nvidia.com/gpu"] = "1"'; expect 0 "$at" "1 GPU(s) allocatable on 1 GPU worker(s)"
}
contract_scripts() { # A step belongs to one component of its module and follows the stages.
    local steps=deployment/lib/platform/extra.sh other=deployment/lib/ai-appdev/extra.sh
    stages "01-both platform-kueue platform-maas-operators"
    printf 'validate_platform_none() {\n    finish\n}\n' >"$dir/repo/$steps"; expect 1 "$CHECK" "$steps defines validate_platform_none, but no stage deploys that component, so it never runs"
    printf 'configure_platform_kueue() {\n    desired "%s/operator"\n}\n' "$K" >"$dir/repo/$steps"; expect 1 "$CHECK" "$steps renders a fixed directory"
    printf 'test_platform_kueue() {\n    finish\n}\n' >"$dir/repo/$steps"; expect 1 "$CHECK" "$steps is not the place for test_platform_kueue"; rm "$dir/repo/$steps"
    mkdir -p "$dir/repo/${other%/*}"; printf 'configure_platform_kueue() {\n    finish\n}\n' >"$dir/repo/$other"; expect 1 "$CHECK" "$other serves another module than platform-kueue"; rm -r "$dir/repo/${other%/*}"
    ln -s README.md "$dir/repo/$K/GUIDE.md"; expect 1 "$CHECK" "$K/GUIDE.md is a symbolic link"
}
contract_rendered() {
    application platform-kueue "$dir/repo/$K/operator/application.yaml"
    edit "$K/operator/kustomization.yaml" "  - namespace.yaml" "  - namespace.yaml
  - application.yaml"
    expect 1 "$CHECK" "$K/operator renders Application openshift-gitops/platform-kueue" "$K/operator/application.yaml registers an Application"
}
contract_unused() { cp "$dir/repo/$K/operator/namespace.yaml" "$dir/repo/$K/operator/extra.yaml"; expect 1 "$CHECK" "does not use extra.yaml"; }
# feature <name> <limit>: add a Kustomize feature that sets one resource limit of the Kueue Subscription.
feature() {
    local at="$dir/repo/$K/operator/features/$1"
    mkdir -p "$at"
    printf 'apiVersion: kustomize.config.k8s.io/v1alpha1\nkind: Component\npatches:\n  - path: limits.yaml\n' >"$at/kustomization.yaml"
    printf 'apiVersion: operators.coreos.com/v1alpha1\nkind: Subscription\nmetadata:\n  name: kueue-operator\n  namespace: openshift-kueue-operator\nspec:\n  config:\n    resources:\n      limits:\n        %s\n' "$2" >"$at/limits.yaml"
}
contract_features() {
    feature one "cpu: 1"; feature two "memory: 1Gi"
    expect 1 "$CHECK" "No stage deploys $K/operator/features/one" "No stage deploys $K/operator/features/two"
    printf 'components:\n  - features/one\n  - features/two\n' >>"$dir/repo/$K/operator/kustomization.yaml"; expect 0 "$CHECK" "Checked 1 components"
    cp "$dir/repo/$K/operator/namespace.yaml" "$dir/repo/$K/operator/features/two/extra.yaml"; expect 1 "$CHECK" "features/two does not use extra.yaml"
    rm "$dir/repo/$K/operator/features/two/extra.yaml"
    feature two "cpu: 2"; expect 1 "$CHECK" "$K/operator/features/one/limits.yaml and $K/operator/features/two/limits.yaml set spec.config.resources.limits.cpu of Subscription"
    printf 'patches:\n  - patch: "{}"\n' | cat <(sed '/^patches/,$d' "$dir/repo/$K/operator/features/one/kustomization.yaml") - >"$dir/one"
    mv "$dir/one" "$dir/repo/$K/operator/features/two/kustomization.yaml"; expect 1 "$CHECK" "features/two needs its patches in files"
}
contract_outside() { edit "$K/operator/kustomization.yaml" "  - namespace.yaml" "  - ../../redhat-connectivity-link/operator"; expect 1 "$CHECK" "is outside $K"; }
contract_owner() {
    stages "01-both platform-kueue platform-maas-operators"
    cp "$dir/repo/$K/operator/namespace.yaml" "$dir/repo/$LINK/operator/"
    edit "$LINK/operator/kustomization.yaml" "  - subscription.yaml" "  - subscription.yaml
  - namespace.yaml"
    expect 1 "$CHECK" "Namespace openshift-kueue-operator belongs to both"
}
# add <component directory> <source> <file name>: add the resource from standard input to that source.
add() {
    cat >"$dir/repo/$1/$2/$3"
    grep -q "^  - $3$" "$dir/repo/$1/$2/kustomization.yaml" || edit "$1/$2/kustomization.yaml" "resources:" "resources:
  - $3"
}
contract_owners() { # The same resource in another API version, another module or the bootstrap still has one owner.
    local class='apiVersion: gateway.networking.k8s.io/v1\nkind: GatewayClass\nmetadata:\n  name: %s\nspec:\n  controllerName: x\n' demo=demos/rag/gitops
    stages "01-both platform-kueue platform-maas-operators"
    printf 'apiVersion: gateway.networking.k8s.io/v1\nkind: Gateway\nmetadata: {name: extra, namespace: %s}\n' one | add "$LINK" instance one.yaml
    printf 'apiVersion: gateway.networking.k8s.io/v1\nkind: Gateway\nmetadata: {name: extra, namespace: %s}\n' two | add "$LINK" instance two.yaml; expect 0 "$CHECK" # Another namespace is another resource.
    rm "$dir/repo/$LINK/instance/"{one,two}.yaml; edit "$LINK/instance/kustomization.yaml" "  - two.yaml
  - one.yaml
" ""; expect 0 "$CHECK"
    printf 'apiVersion: rbac.authorization.k8s.io/v1\nkind: ClusterRole\nmetadata:\n  name: rhai-demo-gitops-controller\n' | add "$LINK" instance class.yaml; expect 1 "$CHECK" "ClusterRole rhai-demo-gitops-controller belongs to both the bootstrap and platform-maas-operators"
    printf "$class" shared | sed 's/^  name: shared/&\
  namespace: x/' | add "$LINK" instance class.yaml; expect 1 "$CHECK" "GatewayClass x/shared in platform-maas-operators is cluster-scoped, so it needs no namespace"
    # A demo overlaps with a reusable module, in an earlier version of the API.
    printf "$class" shared | add "$LINK" instance class.yaml; expect 0 "$CHECK"
    mkdir -p "$dir/repo/$demo/app/instance"; cp "$dir/repo/$K/README.md" "$dir/repo/$demo/app/"; cp -R "$dir/repo/$P/argocd" "$dir/repo/$demo/argocd"
    edit "$demo/argocd/base/applicationset.yaml" "name: enterprise-ai-platform" "name: rag"
    printf -- '- op: add\n  path: /spec/generators/0/list/elements/-\n  value:\n    name: demo-app\n    path: %s\n' "$demo/app/instance" >"$dir/repo/$demo/argocd/overlays/01-both/applications.yaml"
    printf "$class" shared | sed 's|/v1$|/v1beta1|' >"$dir/repo/$demo/app/instance/class.yaml"
    printf 'apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources:\n  - class.yaml\n' >"$dir/repo/$demo/app/instance/kustomization.yaml"
    expect 1 "$CHECK" "GatewayClass shared belongs to both"; edit "$demo/app/instance/class.yaml" "name: shared" "name: demo"; expect 0 "$CHECK" "Checked 3 components"
}
contract_complete() { # What a file says is what the cluster gets.
    stages "01-link platform-maas-operators"
    local base=$LINK/instance; cp -R "$dir/repo/$base" "$dir/kept"
    patch() { rm -r "$dir/repo/$base"; cp -R "$dir/kept" "$dir/repo/$base"; cat >"$dir/repo/$base/change.yaml"; printf 'patches:\n  - path: change.yaml\n' >>"$dir/repo/$base/kustomization.yaml"; }
    patch <<<'{apiVersion: kuadrant.io/v1beta1, kind: Kuadrant, metadata: {name: kuadrant, namespace: kuadrant-system}, $patch: delete}'; expect 1 "$CHECK" "Kuadrant kuadrant-system/kuadrant in $base/kuadrant.yaml does not reach the render"; expect 1 "$D 01-link" "not valid"; unchanged
    patch <<<'{apiVersion: kuadrant.io/v1beta1, kind: Kuadrant, metadata: {name: kuadrant, namespace: kuadrant-system, annotations: {argocd.argoproj.io/sync-options: Prune=false}}}'; expect 1 "$CHECK" "Kuadrant kuadrant-system/kuadrant loses SkipDryRunOnMissingResource=true, which $base/kuadrant.yaml sets to protect it"
    rm -r "$dir/repo/$base"; cp -R "$dir/kept" "$dir/repo/$base"; printf 'commonAnnotations:\n  argocd.argoproj.io/sync-wave: "7"\n' >>"$dir/repo/$base/kustomization.yaml"; expect 1 "$CHECK" "is rendered with another value than in $base/"
}
contract_shared() { # One component decides about the shared configuration. Nothing patches it from outside or hides a difference.
    local dsc='{apiVersion: datasciencecluster.opendatahub.io/v3, kind: DataScienceCluster, metadata: {name: %s}, spec: {components: {aigateway: {managementState: Managed}}}}' at old
    stages "01-both platform-kueue platform-maas-operators"
    printf "$dsc" default-dsc | add "$LINK" instance extra.yaml; expect 1 "$CHECK" "DataScienceCluster default-dsc is shared configuration of OpenShift AI, which only platform-rhoai-core owns"; expect 1 "$D 01-both" "not valid"; unchanged
    printf "$dsc" another | add "$LINK" instance extra.yaml; expect 1 "$CHECK" "DataScienceCluster another is shared configuration"
    printf '{apiVersion: services.platform.opendatahub.io/v1alpha1, kind: Auth, metadata: {name: auth}}' | add "$LINK" instance extra.yaml; expect 1 "$CHECK" "Auth auth is shared configuration"
    printf '{apiVersion: rbac.authorization.k8s.io/v1, kind: Role, metadata: {name: x, namespace: x}, rules: [{apiGroups: [%s], resources: ["*"], verbs: [%s]}]}' datasciencecluster.opendatahub.io patch | add "$LINK" instance extra.yaml; expect 1 "$CHECK" "Role x/x in platform-maas-operators may change shared configuration"
    printf '{apiVersion: rbac.authorization.k8s.io/v1, kind: Role, metadata: {name: x, namespace: x}, rules: [{apiGroups: [%s], resources: ["*"], verbs: [%s]}]}' datasciencecluster.opendatahub.io get | add "$LINK" instance extra.yaml; expect 0 "$CHECK"
    while read -r at; do
        printf '{apiVersion: v1, kind: ConfigMap, metadata: {name: x, namespace: x, annotations: {argocd.argoproj.io/%s}}}' "$at" | add "$LINK" instance extra.yaml; expect 1 "$CHECK" "ConfigMap x/x in platform-maas-operators sets argocd.argoproj.io/${at%%:*} to"
    done <<'EOF'
hook: PostSync
sync-options: ServerSideApply=true
sync-options: "Prune=false,Replace=true"
compare-options: IgnoreExtraneous
EOF
    printf '{apiVersion: v1, kind: ConfigMap, metadata: {name: x, namespace: x, annotations: {argocd.argoproj.io/sync-wave: "1"}}}' | add "$LINK" instance extra.yaml; expect 0 "$CHECK"
    cp "$dir/repo/deployment/bootstrap/instance/argocd.yaml" "$dir/kept"; printf '  resourceIgnoreDifferences: {}\n' >>"$dir/repo/deployment/bootstrap/instance/argocd.yaml"; expect 1 "$CHECK" "argocd.yaml ignores differences, which hides drift"; cp "$dir/kept" "$dir/repo/deployment/bootstrap/instance/argocd.yaml"
    old=deployment/lib/platform/operators.sh; cp "$dir/repo/$old" "$dir/kept"
    for at in "oc --request-timeout=5s patch datascienceclusters.datasciencecluster.opendatahub.io default-dsc|Declare the change in platform-rhoai-core" "oc patch odhdashboardconfigs.opendatahub.io x|Declare the change in platform-rhoai-core" \
        "oc annotate gateways.gateway.networking.k8s.io x|which platform-maas-operators delivers from Git"; do
        edit "$old" "preflight_platform_kueue() {" "preflight_platform_kueue() {
    ${at%|*}"; expect 1 "$CHECK" "$old changes" "${at#*|}"; cp "$dir/kept" "$dir/repo/$old"
    done
    edit "$old" "preflight_platform_kueue() {" "preflight_platform_kueue() {
    oc get gateways.gateway.networking.k8s.io x"; expect 0 "$CHECK"
}
contract_cluster_kind() { edit "$K/operator/namespace.yaml" "kind: Namespace" "kind: ClusterThing"; expect 1 "$CHECK" "ClusterThing openshift-kueue-operator in platform-kueue needs a namespace"; }
contract_permission() { stages "01-link platform-maas-operators"; edit "deployment/bootstrap/instance/controller-role.yaml" "    resources: [kuadrants]" "    resources: [others]"; expect 1 "$CHECK" "Argo CD may not write Kuadrant kuadrant-system/kuadrant for platform-maas-operators"; }
contract_version() { edit "$K/operator/subscription.yaml" "$KUEUE" kueue-operator.v1.6.0; expect 1 "$CHECK" "must use the target in versions.yaml"; expect 1 "$APPROVE" "not valid"; unchanged; }
contract_build_name() { # The build must belong to the package, even where the names differ.
    stages "01-observability platform-observability-operators"
    edit "$P/components/observability-operators/operator/tempo-subscription.yaml" "$TEMPO" tempo-product.v0.22.0-7; expect 1 "$CHECK" "The Subscription for tempo-product must use"
}
contract_automatic() { edit "$K/operator/subscription.yaml" "Manual" "Automatic"; expect 1 "$CHECK" "Manual approval"; }
contract_untargeted() { edit "$K/operator/subscription.yaml" "  name: kueue-operator
  source" "  name: web-terminal
  source"; expect 1 "$CHECK" "web-terminal in platform-kueue has no approved target"; }
contract_readme() { edit "$K/README.md" "## Limitations" "## Notes"; expect 1 "$CHECK" "has no section Limitations"; }
contract_script() { echo 'if' >>"$dir/repo/deployment/lib/platform/operators.sh"; expect 1 "$CHECK" "operators.sh has a syntax error"; }

all="rehearsal rehearsal_commands cleanup demo_users local_settings complete_platform solutions solution_early profile_tests contract_solutions contract_bootstrap walk walk_once walk_changed walk_gate walk_again names guarded walk_grown walk_unready shown sourcing adopted extended reported inherited mixed_revisions contract_overlay release profile_acceptance profile_crossing moved dependency settings_set contract_set contract_stages take_over compared_values take_over_refused registry_link registry_build contract_graph contract_scripts gateway gateway_authentication no_authorino database lost_credentials gpu_capacity gpu_machine gpu_changed contract_permission fresh rerun all_four no_istio foreign_class console_plugin console_forbidden console_missing contract_build_name observability one_approval dependency_fails interrupted pinned upgrade update_available bootstrap_failed bootstrap_pending
    no_cert_manager no_storage open_data_hub unpublished publication not_fetched no_github foreign_application foreign_namespace foreign_tracking installed_elsewhere
    wrong_server unreadable conflict sync_error old_revision operand approval_errors approval_errors_synced mixed_plan listed_plan csv_failed no_plan no_api required_apis required_apis_of_three arguments validate_absent validate_waiting
    plan_evidence settings_application set_errors tracking_identity tracking_missing plan_unrelated plan_shared plan_changed plan_tracking plan_synced_error controller_missing controller_stopped controller_updating one_controller_missing observability_updates partly_installed leftover_build dependency_stopped
    conditions subscription_drift missing_resource registered_again managed_set validate_restarting validate_drift validate_branch validate_degraded validate_behind validate_unreadable contract contract_demo
    contract_inventory generated_application contract_misplaced contract_sources contract_operator contract_orphans contract_aggregate contract_gates contract_apis contract_declarative declarative status_shapes gpu_offered contract_rendered contract_unused contract_features contract_outside contract_owner contract_owners contract_complete contract_shared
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
