#!/usr/bin/env bash
# Offline tests of deployment/deploy.sh with OpenShift GitOps: bootstrap, validate and test. A fake oc imitates OLM, the Operator and Argo CD.
# Usage: bash .agents/tools/check-harness.sh --targeted bootstrap [<scenario>...]
# Side effects: temporary files only, removed on exit. Never contacts a cluster or GitHub. Exit codes: 0 passed, 1 failed.
# The simulation encodes our reading of the products. Only a live run can confirm their real behavior.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." >/dev/null && pwd -P)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/rhai-bootstrap-test.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

# ---- Clients. These come first on PATH, so the real oc and git are never used. ----
# /bin follows, because a wrapped rm on the caller’s PATH needs the system one.

mkdir -p "$tmp/bin"
for tool in bash cat cut dirname grep jq mktemp rm sleep tee; do ln -s "$(type -P "$tool")" "$tmp/bin/$tool"; done
printf '#!/bin/bash\nexec %q --disable-gems "$@"\n' "$(type -P ruby)" >"$tmp/bin/ruby"
cat >"$tmp/bin/git" <<'GIT'
#!/bin/bash
[[ $1 != -C ]] || shift 2
case "$1" in
    ls-remote) [[ ! -e $FIXTURE/no-github ]] || exit 128; printf '%040d\trefs/heads/main\n' 7 ;;
    diff) [[ ! -e $FIXTURE/changed ]] || cat "$FIXTURE/changed" ;;
    ls-files) [[ ! -e $FIXTURE/untracked ]] || cat "$FIXTURE/untracked" ;;
    merge-base) [[ ! -e $FIXTURE/local-commit ]] ;;
    *) echo "git $*" >>"$FIXTURE/violations"; exit 99 ;;
esac
GIT
cat >"$tmp/oc.rb" <<'RUBY'
require "json"
require "yaml"
FIX = ENV.fetch("FIXTURE")
args = ARGV.reject { |a| a.start_with?("--request-timeout") }
File.open("#{FIX}/calls", "a") { |f| f.puts args.join(" ") }
S = JSON.parse(File.read("#{FIX}/state.json"))
R = S["resources"]
def fault?(name) S["faults"].include?(name) end
def save() File.write("#{FIX}/state.json", JSON.generate(S)) end
def die(text) warn text; exit 1 end
def key(kind, ns, name) "#{kind}/#{ns}/#{name}" end
def put(kind, ns, name, body = {})
  R[key(kind, ns, name)] = { "kind" => kind, "metadata" => { "namespace" => ns, "name" => name } }.merge(body)
end
def merge(a, b) a.merge(b) { |_, x, y| x.is_a?(Hash) && y.is_a?(Hash) ? merge(x, y) : y } end
def flag(args, name) (i = args.index(name)) && args[i + 1] end

GITOPS = "openshift-gitops"
OPERATOR = "openshift-gitops-operator"
READY = { "spec" => { "replicas" => 1 }, "status" => { "readyReplicas" => 1, "availableReplicas" => 1, "updatedReplicas" => 1 } }
# What the controllers would do after each write.
def reconcile
  sub = R[key("Subscription", OPERATOR, OPERATOR)]
  if sub
    sub["metadata"]["uid"] ||= "uid-subscription"
    pin = sub["spec"]["startingCSV"]
    installed = sub.dig("status", "installedCSV")
    plan = "install-#{pin.split(".").last}"
    if installed != pin && !R[key("InstallPlan", OPERATOR, plan)] && !fault?("no-plan")
      put("InstallPlan", OPERATOR, plan, "spec" => { "approval" => "Manual", "approved" => false,
        "clusterServiceVersionNames" => [pin] + (fault?("mixed-plan") ? ["other-operator.v1"] : []) }, "status" => { "phase" => "RequiresApproval" })
      R[key("InstallPlan", OPERATOR, plan)]["metadata"].merge!("uid" => "uid-#{plan}", "resourceVersion" => "1",
        "ownerReferences" => [{ "kind" => "Subscription", "name" => OPERATOR, "uid" => "uid-subscription" }])
      sub["status"] = (sub["status"] || {}).merge("installPlanRef" => { "name" => plan, "namespace" => OPERATOR, "uid" => "uid-#{plan}" })
    end
    if R.dig(key("InstallPlan", OPERATOR, plan), "spec", "approved") && installed != pin
      put("ClusterServiceVersion", OPERATOR, pin, "spec" => { "install" => { "spec" => { "deployments" => [{ "name" => "operator" }] } } },
          "status" => { "phase" => fault?("csv-failed") ? "Failed" : "Succeeded" })
      put("Deployment", OPERATOR, "operator", READY)["metadata"]["labels"] = { "olm.owner" => pin }
      sub["status"]["installedCSV"] = pin
      S["crds"] = true
      put("ConsolePlugin", nil, "gitops-plugin")
      unless R[key("ArgoCD", GITOPS, GITOPS)]
        put("ArgoCD", GITOPS, GITOPS, "spec" => { "server" => {} }, "status" => { "phase" => "Available" })
        %w[server repo-server redis applicationset-controller dex-server].each { |name| put("Deployment", GITOPS, "openshift-gitops-#{name}", READY) }
        put("StatefulSet", GITOPS, "openshift-gitops-application-controller", READY)
        put("ClusterRoleBinding", nil, "gitops", "roleRef" => { "name" => "openshift-gitops-openshift-gitops-argocd-application-controller" },
            "subjects" => [{ "kind" => "ServiceAccount", "namespace" => GITOPS, "name" => "openshift-gitops-argocd-application-controller" }])
      end
    end
  end
  argo = R[key("ArgoCD", GITOPS, GITOPS)]
  if argo
    put("ConfigMap", GITOPS, "argocd-cm", "data" => { "application.resourceTrackingMethod" => argo["spec"]["resourceTrackingMethod"] || "annotation",
                                                      "installationID" => argo["spec"]["installationID"] }.compact)
  end
  test = "bootstrap-smoke-test"
  app = R[key("Application", GITOPS, test)]
  return unless app
  if fault?("unpublished")
    app["status"] = { "sync" => { "status" => "Unknown" }, "conditions" => [{ "type" => "ComparisonError", "message" => "https://api.demo.invalid:6443" }] }
    return
  end
  source = app["spec"]["source"]
  # main holds what this checkout holds. An earlier commit still has the earlier directory.
  if source["targetRevision"] == "refs/heads/main" && !Dir.exist?("#{FIX}/repo/#{source["path"]}")
    app["status"] = { "sync" => { "status" => "Unknown" }, "conditions" => [{ "type" => "ComparisonError" }] }
    return
  end
  revision = source["targetRevision"]
  revision = format("%040d", fault?("old-revision") ? 6 : 7) if revision == "refs/heads/main"
  app["status"] = { "sync" => { "status" => "Synced", "revision" => revision }, "health" => { "status" => "Healthy" } }
  put("Namespace", nil, test) unless R[key("Namespace", nil, test)]
  current = R[key("ConfigMap", test, test)]
  return if current && fault?("no-self-heal")
  put("ConfigMap", test, test, "data" => { "message" => "Reconciled from Git" })["metadata"]["annotations"] = {
    "argocd.argoproj.io/tracking-id" => "#{test}:/ConfigMap:#{test}/#{test}",
    "argocd.argoproj.io/installation-id" => fault?("copied-tracking") ? "other" : "rhai-demo" }
end

case args.first
when "whoami"
  puts(args[1] == "--show-server" ? S["server"] : "demo-operator")
when "kustomize"
  k = YAML.safe_load(File.read("#{args[1]}/kustomization.yaml"))
  labels = (k["labels"] || []).map { |l| l["pairs"] }.reduce({}, :merge)
  k["resources"].each do |file|
    r = YAML.safe_load(File.read("#{args[1]}/#{file}"))
    (r["metadata"]["labels"] ||= {}).merge!(labels) unless labels.empty?
    puts YAML.dump(r)
  end
when "get"
  die "Error from server (Forbidden): denied at https://api.demo.invalid:6443" if fault?("forbidden")
  kinds = args[1].split(",").map { |k| k.split(".").first }
  die "error: the server doesn't have a resource type \"#{kinds[0]}\"" if args[1].end_with?("argoproj.io") && !S["crds"]
  ns = flag(args, "-n")
  if args[2] && !args[2].start_with?("-")
    found = R[key(kinds[0], ns, args[2])]
    puts JSON.generate(found) if found
  else
    puts JSON.generate("items" => R.values.select { |r| kinds.include?(r["kind"]) && (ns.nil? || r["metadata"]["namespace"] == ns) })
  end
when "apply"
  File.write("#{FIX}/violations", "apply #{args}\n", mode: "a") unless args.include?("--server-side") && !args.join.include?("force")
  die "Apply failed with 1 conflict: at https://api.demo.invalid:6443" if fault?("conflict")
  STDIN.read.each_line do |line|
    want = JSON.parse(line)
    id = key(want["kind"], want["metadata"]["namespace"], want["metadata"]["name"])
    R[id] = merge(R[id] || {}, want)
  end
  reconcile
  save
when "patch"
  if args[1] == "consoles.operator.openshift.io"
    die "Forbidden: https://api.demo.invalid:6443" if fault?("console-forbidden")
    op = JSON.parse(flag(args, "-p"))
    File.write("#{FIX}/violations", "console patch #{op}\n", mode: "a") unless op.map { |o| o.values_at("op", "path") } == [["add", "/spec/plugins/-"]]
    R["Console//cluster"]["spec"]["plugins"] << op[0]["value"]
    save
    exit
  end
  kind = { "installplan" => "InstallPlan", "configmap" => "ConfigMap" }.fetch(args[1])
  id = key(kind, flag(args, "-n"), args[2])
  R[id] = merge(R.fetch(id), JSON.parse(flag(args, "-p")))
  reconcile
  save
when "delete"
  R.delete(key("Application", GITOPS, "bootstrap-smoke-test"))
  R.delete_if { |_, r| r["metadata"].values_at("name", "namespace").include?("bootstrap-smoke-test") } unless fault?("stuck")
  save
else
  File.write("#{FIX}/violations", "unexpected: #{args}\n", mode: "a")
  exit 99
end
RUBY
printf '#!/bin/bash\nexec %q --disable-gems %q "$@"\n' "$(type -P ruby)" "$tmp/oc.rb" >"$tmp/bin/oc"
chmod +x "$tmp"/bin/{ruby,git,oc}

# ---- Runner ----

pin=$(ruby -ryaml -e 'puts YAML.load_file(ARGV[0])["spec"]["startingCSV"]' "$root/deployment/bootstrap/operator/subscription.yaml")
BOOT="bootstrap"
APPROVE="$BOOT --approve-install-plan $pin"

# scenario <name> <function>: run one flow in its own checkout and cluster. Eight at a time.
names=""
scenario() {
    names="$names $1"
    { ( dir="$tmp/$1" errors=""; mkdir -p "$dir/repo/deployment/environments/test-env" "$dir/private"
        cp "$root/versions.yaml" "$dir/repo/"
        cp -R "$root"/deployment/{deploy.sh,bootstrap,lib,commands,tests} "$dir/repo/deployment/"
        printf 'OPENSHIFT_API_URL=https://api.demo.invalid:6443\nOPENSHIFT_ADMIN_USER=demo-operator\n' >"$dir/repo/.env"
        printf '#!/bin/bash\necho "preflight $*" >>"$FIXTURE/calls"\nexit "$(cat "$FIXTURE/preflight")"\n' >"$dir/repo/deployment/commands/preflight.sh"
        echo 0 >"$dir/preflight"
        echo '{"server": "https://api.demo.invalid:6443", "crds": false, "faults": [], "resources": {"Console//cluster": {"kind": "Console", "metadata": {"name": "cluster"}, "spec": {"plugins": ["monitoring-plugin"]}}}}' >"$dir/state.json"
        : >"$dir/calls"
        "$2"
        if grep -q 'demo\.invalid' "$dir"/out*; then errors="$errors
    printed a private value"; fi
        if [[ -s $dir/violations ]]; then errors="$errors
    $(cat "$dir/violations")"; fi
        if [[ -n $(ls -A "$dir/private") ]]; then errors="$errors
    left temporary files"; fi
        if [[ -n $errors ]]; then { echo "FAIL $1$errors"; sed 's/^/    | /' "$dir/out"; } >"$dir/result"; else echo "ok   $1" >"$dir/result"; fi
    ) || echo "FAIL $1 stopped" >"$tmp/$1/result"; } &
    while (($(jobs -rp | grep -c .) >= 8)); do sleep 0.1; done
}

# expect <exit code> "<command> <arguments>" <text>... A leading ! means the text must be absent.
expect() {
    local want=$1 command=$2 code=0 text
    shift 2
    # shellcheck disable=SC2086
    env -i PATH="$tmp/bin:/bin" TMPDIR="$dir/private" FIXTURE="$dir" BOOTSTRAP_POLL_SECONDS=0.1 BOOTSTRAP_WAIT_SECONDS="${limit:-60}" \
        bash "$dir/repo/deployment/deploy.sh" $command >"$dir/out" 2>&1 || code=$?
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
# writes: no command since the last mark changed the cluster.
mark() { : >"$dir/calls"; }
unchanged() { if grep -qE '^(apply|patch|delete)' "$dir/calls"; then errors="$errors
    wrote to the cluster: $(grep -E '^(apply|patch|delete)' "$dir/calls" | head -1)"; fi; }
repin() { ruby -e 's = File.read(ARGV[0]); File.write(ARGV[0], s.sub(/startingCSV: .*/, "startingCSV: " + ARGV[1]))' \
    "$dir/repo/deployment/bootstrap/operator/subscription.yaml" "$1"; }
plugins() { jq -e --argjson want "$1" '.resources["Console//cluster"].spec.plugins == $want' "$dir/state.json" >/dev/null || errors="$errors
    wrong console plugins"; }
SUBSCRIPTION='.resources["Subscription/openshift-gitops-operator/openshift-gitops-operator"]'
ARGOCD='.resources["ArgoCD/openshift-gitops/openshift-gitops"]'
CONTROLLER='.resources["StatefulSet/openshift-gitops/openshift-gitops-application-controller"]'
MANAGER='.resources["Deployment/openshift-gitops-operator/operator"]'
save() { cp "$dir/state.json" "$dir/saved"; }
restore() { cp "$dir/saved" "$dir/state.json"; }
PROJECT='.resources["AppProject/openshift-gitops/rhai-demo"]'

# ---- Bootstrap ----

fresh() {
    expect 0 "plan bootstrap" "Would create Subscription openshift-gitops-operator" "Would configure ArgoCD openshift-gitops after" "Would create AppProject rhai-demo" "Would enable the console plugin gitops-plugin" "needs approval"; unchanged
    expect 2 "$BOOT" "PENDING  InstallPlan install-1 waits for approval to install $pin" "--approve-install-plan $pin" "!Approved"
    if grep -q '^patch' "$dir/calls"; then errors="$errors
    approved without permission"; fi
    expect 0 "$APPROVE" "Approved InstallPlan install-1" "$pin is installed" "tracks resources by annotation" "cluster-scoped without cluster-admin" "console plugin gitops-plugin is enabled"
    plugins '["monitoring-plugin","gitops-plugin"]'
}
rerun() {
    expect 0 "$APPROVE"
    cp "$dir/state.json" "$dir/first"; expect 0 "$BOOT" "!Approved" "!PENDING"
    cmp -s "$dir/first" "$dir/state.json" || errors="$errors
    a rerun changed the cluster"
    plugins '["monitoring-plugin","gitops-plugin"]'
    expect 0 "plan bootstrap" "Unchanged: Subscription" "Unchanged: AppProject" "!Would"
}
interrupted_operator() { # Only the namespace was created.
    expect 0 "plan bootstrap"; state '.resources["Namespace//openshift-gitops-operator"] = {kind: "Namespace", metadata: {name: "openshift-gitops-operator", labels: {"openshift.io/cluster-monitoring": "true", "app.kubernetes.io/managed-by": "rhai-demo-bootstrap"}}}'
    expect 0 "$APPROVE" "$pin is installed"
}
interrupted_instance() { # The Operator created its instance, but bootstrap had not configured it.
    expect 0 "$APPROVE"; state "del($ARGOCD.metadata.labels, $ARGOCD.spec.installationID, $ARGOCD.spec.resourceTrackingMethod, $PROJECT)"
    expect 0 "plan bootstrap" "Would configure ArgoCD openshift-gitops, which the Operator created"
    expect 0 "$BOOT" "ArgoCD openshift-gitops matches Git" "AppProject rhai-demo matches Git" "ClusterRole rhai-demo-gitops-controller matches Git" "ClusterRoleBinding rhai-demo-gitops-controller matches Git"
}
upgrade() {
    expect 0 "$APPROVE"; repin "${pin%.*}.9"
    expect 1 "$APPROVE" "Git pins ${pin%.*}.9, not the build you approved"
    expect 1 "validate bootstrap" "OLM reports $pin"
    expect 2 "$BOOT" "InstallPlan install-9 waits for approval"
    expect 0 "$BOOT --approve-install-plan ${pin%.*}.9" "Approved InstallPlan install-9" "${pin%.*}.9 is installed"
}
skipped_build() { # OLM may offer a later build than the pin.
    expect 0 "$APPROVE"; repin "${pin%.*}.8"; fault no-plan
    state '.resources["InstallPlan/openshift-gitops-operator/later"] = {kind: "InstallPlan", metadata: {namespace: "openshift-gitops-operator", name: "later", uid: "uid-later"}, spec: {approved: false, clusterServiceVersionNames: ["later.v9"]}}
        | '"$SUBSCRIPTION"'.status.installPlanRef = {name: "later", namespace: "openshift-gitops-operator", uid: "uid-later"}'
    limit=1 expect 1 "$BOOT --approve-install-plan ${pin%.*}.8" "OLM offers: later.v9" "!Approved"
}
update_available() {
    expect 0 "$APPROVE"
    state '.resources["InstallPlan/openshift-gitops-operator/later"] = {kind: "InstallPlan", metadata: {namespace: "openshift-gitops-operator", name: "later"}, spec: {approved: false, clusterServiceVersionNames: ["later.v2"]}}'
    expect 0 "$BOOT" "Update available and not approved: later.v2" "!Approved"
}
drift() {
    expect 0 "$APPROVE"; state "$PROJECT.spec.sourceRepos = [\"*\"]"
    expect 1 "validate bootstrap" "AppProject rhai-demo differs from Git"
    expect 0 "$BOOT" "AppProject rhai-demo matches Git"
    state "$PROJECT.spec.syncWindows = [{kind: \"deny\", schedule: \"* * * * *\", duration: \"24h\"}]"
    expect 1 "validate bootstrap" "AppProject rhai-demo differs from Git"
}
plugin_disabled() { # Someone turned it off, and another plugin was added.
    expect 0 "$APPROVE"; state '.resources["Console//cluster"].spec.plugins = ["monitoring-plugin", "other-plugin"]'
    expect 1 "validate bootstrap" "The console plugin gitops-plugin is disabled"
    expect 0 "$BOOT" "The console plugin gitops-plugin is enabled"; plugins '["monitoring-plugin","other-plugin","gitops-plugin"]'
}
plugin_missing() { expect 0 "$APPROVE"; state 'del(.resources["ConsolePlugin//gitops-plugin"])'; expect 2 "validate bootstrap" "does not provide the console plugin"; limit=1 expect 1 "$BOOT" "did not provide the console plugin"; }
plugin_forbidden() { fault console-forbidden; expect 1 "$APPROVE" "gitops-plugin could not be enabled"; plugins '["monitoring-plugin"]'; }
preflight_blocked() { echo 1 >"$dir/preflight"; expect 1 "$BOOT" "Preflight blocks GitOps bootstrap"; unchanged; }
preflight_open() { echo 2 >"$dir/preflight"; expect 2 "$BOOT" "Preflight has open findings"; unchanged; }
foreign_subscription() {
    expect 0 "$APPROVE"; state "del($SUBSCRIPTION.metadata.labels)"; mark
    expect 1 "$BOOT" "Subscription openshift-gitops-operator exists, but this bootstrap did not create it"; unchanged
}
foreign_instance() {
    expect 0 "$APPROVE"; state "del($ARGOCD.metadata.labels) | $ARGOCD.spec.installationID = \"other\""; mark
    expect 1 "$BOOT" "ArgoCD openshift-gitops exists, but this bootstrap did not create it"; unchanged
}
foreign_namespace() {
    state '.resources["Namespace//openshift-gitops-operator"] = {kind: "Namespace", metadata: {name: "openshift-gitops-operator"}}'
    expect 1 "$BOOT" "Namespace openshift-gitops-operator exists"; unchanged
}
foreign_project() { expect 0 "$APPROVE"; state "del($PROJECT.metadata.labels)"; mark; expect 1 "$BOOT" "AppProject rhai-demo exists"; unchanged; }
wrong_server() { state '.server = "https://other.invalid:6443"'; expect 1 "$BOOT" "guard did not pass" "!other.invalid"; unchanged; }
unreadable() { fault forbidden; expect 1 "$BOOT" "Existing GitOps resources could not be read"; unchanged; }
conflict() { fault conflict; expect 1 "$BOOT" "Another manager owns a field"; }
mixed_plan() { fault mixed-plan; expect 1 "$APPROVE" "also changes other Operators" "!Approved"; }
csv_failed() { fault csv-failed; expect 1 "$APPROVE" "$pin failed to install"; }
no_plan() { fault no-plan; limit=1 expect 1 "$APPROVE" "The Operator was not ready in time (installed build: none"; }
no_instance() { expect 0 "$APPROVE"; state "del($ARGOCD)"; limit=1 expect 1 "$BOOT" "The default Argo CD instance is absent"; }
wrong_pin() { repin openshift-gitops-operator.v9.9.9; expect 1 "$BOOT" "does not match versions.yaml"; unchanged; }
arguments() {
    local text="do not fit together" two="$dir/repo/deployment/environments/other"
    expect 1 "bootstrap --environment" "$text"; expect 1 "$APPROVE --plan" "$text"; expect 1 "$BOOT --force" "$text"; expect 1 "apply bootstrap" "Use the command bootstrap."
    expect 1 "test bootstrap --revision main" "$text"; expect 1 "validate bootstrap now" "Name one target."; expect 1 "validate bootstrap --deployed" "$text"; unchanged
    mkdir "$two"; expect 1 "$BOOT" "Name the environment with --environment."; expect 1 "plan bootstrap" "Name the environment"; expect 0 "$BOOT --environment test-env --plan" "bootstrap · test-env · plan only"; unchanged
}

# ---- Validation ----

validate_absent() { expect 1 "validate bootstrap" "OpenShift GitOps is not installed" "!missing"; unchanged; }
validate_partial() { expect 2 "$BOOT"; expect 1 "validate bootstrap" "AppProject rhai-demo is missing" "OLM reports nothing"; }
validate_restarting() {
    expect 0 "$APPROVE"; state "$ARGOCD.status.phase = \"Pending\" | $CONTROLLER.status = {}"; mark
    expect 2 "validate bootstrap" "The Argo CD instance is Pending" "not available: openshift-gitops-application-controller" "!FAIL"; unchanged
}
validate_controller() { # Missing or stopped is a failure. Starting is not.
    expect 0 "$APPROVE"; save
    state "del($CONTROLLER)"; mark; expect 1 "validate bootstrap" "Argo CD has no openshift-gitops-application-controller"; unchanged
    restore; state "$CONTROLLER.spec.replicas = 0 | $CONTROLLER.status = {}"; expect 1 "validate bootstrap" "is scaled to zero: openshift-gitops-application-controller"
    restore; state 'del(.resources["Deployment/openshift-gitops/openshift-gitops-repo-server"])'; expect 1 "validate bootstrap" "Argo CD has no openshift-gitops-repo-server"
    restore; state 'del(.resources["Deployment/openshift-gitops/openshift-gitops-dex-server"])'; expect 0 "validate bootstrap" # Sign-in only.
    restore; state '.resources["Deployment/openshift-gitops/openshift-gitops-dex-server"].status = {}'; expect 2 "validate bootstrap" "not available: openshift-gitops-dex-server" "!FAIL"
    restore; state "del($CONTROLLER) | $ARGOCD.status.phase = \"Pending\""; expect 2 "validate bootstrap" "Argo CD is still creating openshift-gitops-application-controller" "!FAIL"
    restore; expect 0 "validate bootstrap"
}
controller_policy() { # The controller’s own settings win over the ApplicationSets, which promise to keep every Application and its resources.
    local text="has settings that override the policies in Git:" set='.resources["Deployment/openshift-gitops/openshift-gitops-applicationset-controller"]' params='.resources["ConfigMap/openshift-gitops/argocd-cmd-params-cm"]' change name
    expect 0 "$APPROVE"; expect 0 "validate bootstrap" "No setting of the ApplicationSet controller overrides the policies in Git"; save
    while IFS='|' read -r name change; do
        restore; state "$change"; mark; expect 1 "validate bootstrap" "$text $name"; unchanged
    done <<EOF
applicationsetcontroller.policy|$params = {kind: "ConfigMap", metadata: {name: "argocd-cmd-params-cm"}, data: {"applicationsetcontroller.policy": "sync"}}
applicationsetcontroller.dryrun|$params = {kind: "ConfigMap", metadata: {name: "argocd-cmd-params-cm"}, data: {"applicationsetcontroller.dryrun": "true"}}
--policy=sync|$set.spec.template.spec.containers = [{name: "x", args: ["--policy=sync"]}]
--policy|$set.spec.template.spec.containers = [{name: "x", command: ["controller", "--policy", "sync"]}]
ARGOCD_APPLICATIONSET_CONTROLLER_POLICY|$set.spec.template.spec.containers = [{name: "x", env: [{name: "ARGOCD_APPLICATIONSET_CONTROLLER_POLICY", value: "create-delete"}]}]
EOF
    # The Operator refers to optional keys, and other settings are not ours to judge.
    restore; state "$params = {kind: \"ConfigMap\", metadata: {name: \"argocd-cmd-params-cm\"}, data: {\"server.insecure\": \"true\", \"applicationsetcontroller.policy\": \"\"}} | $set.spec.template.spec.containers = [{name: \"x\", args: [\"--loglevel\", \"info\"], env: [{name: \"ARGOCD_APPLICATIONSET_CONTROLLER_POLICY\", valueFrom: {}}]}]"
    expect 0 "validate bootstrap" "No setting of the ApplicationSet controller"
}
uncommitted() { # Bootstrap applies its files itself, so they need a commit to return to. It may be local, because Applications need new permissions before their commit arrives.
    echo deployment/bootstrap/instance/controller-role.yaml >"$dir/changed"; expect 1 "$APPROVE" "is not committed: deployment/bootstrap/instance/controller-role.yaml"; unchanged; rm "$dir/changed"
    echo deployment/bootstrap/instance/extra.yaml >"$dir/untracked"; expect 1 "$BOOT" "is not committed: deployment/bootstrap/instance/extra.yaml"; unchanged; mark; expect 0 "$BOOT --plan" "is not committed as shown here"; unchanged; rm "$dir/untracked"
    touch "$dir/local-commit"; expect 0 "$APPROVE" "This commit was not found on the published main"; rm "$dir/local-commit"; expect 0 "$BOOT" "!not found on the published main"
    touch "$dir/no-github"; expect 0 "$BOOT" "This commit was not found on the published main"
}
validate_operator() {
    expect 0 "$APPROVE"; save
    state "del($MANAGER)"; expect 1 "validate bootstrap" "$pin has no operator"
    restore; state "$MANAGER.spec.replicas = 0 | $MANAGER.status = {}"; expect 1 "validate bootstrap" "$pin is scaled to zero: operator"
    restore; state "$MANAGER.status = {}"; expect 2 "validate bootstrap" "$pin is installed, but not available: operator" "!FAIL"
    restore; expect 0 "validate bootstrap" "$pin is installed and available"
}
validate_automatic() { expect 0 "$APPROVE"; state "$SUBSCRIPTION.spec.installPlanApproval = \"Automatic\""; expect 1 "validate bootstrap" "Subscription openshift-gitops-operator differs from Git"; expect 0 "$BOOT"; }
validate_tracked() { # An Application that also manages bootstrap would fight with it.
    expect 0 "$APPROVE"; state "$PROJECT.metadata.annotations = {\"argocd.argoproj.io/tracking-id\": \"other:argoproj.io/AppProject:openshift-gitops/rhai-demo\"}"; mark
    expect 1 "validate bootstrap" "AppProject rhai-demo is not managed by this bootstrap"; expect 1 "$BOOT" "AppProject rhai-demo exists"; unchanged
}
unrelated_plan() { # Another Subscription waits for the same build, and its plan comes first in the list.
    expect 2 "$BOOT"
    state '.resources = {"InstallPlan/openshift-gitops-operator/a-other": {kind: "InstallPlan", metadata: {namespace: "openshift-gitops-operator", name: "a-other", uid: "uid-other", ownerReferences: [{kind: "Subscription", uid: "uid-x"}]},
        spec: {approval: "Manual", approved: false, clusterServiceVersionNames: ["'"$pin"'"]}, status: {phase: "RequiresApproval"}}} + .resources'
    expect 0 "$APPROVE" "Approved InstallPlan install-1" "!InstallPlan a-other"
    jq -e '.resources["InstallPlan/openshift-gitops-operator/a-other"].spec.approved == false' "$dir/state.json" >/dev/null || errors="$errors
    approved an unrelated InstallPlan"
}
no_reference() { expect 2 "$BOOT"; state "del($SUBSCRIPTION.status.installPlanRef)"; mark; limit=1 expect 1 "$APPROVE" "has not named an InstallPlan" "!Approved"; }
validate_admin() {
    expect 0 "$APPROVE"; state '.resources["ClusterRoleBinding//gitops"].roleRef.name = "cluster-admin"'
    expect 1 "validate bootstrap" "The Argo CD controller has cluster-admin"
}
validate_group_admin() {
    expect 0 "$APPROVE"; state '.resources["ClusterRoleBinding//all"] = {kind: "ClusterRoleBinding", metadata: {name: "all"}, roleRef: {name: "cluster-admin"}, subjects: [{kind: "Group", name: "system:serviceaccounts:openshift-gitops"}]}'
    expect 1 "validate bootstrap" "The Argo CD controller has cluster-admin"
}
validate_second_instance() {
    expect 0 "$APPROVE"; state '.resources["ArgoCD/team/team"] = {kind: "ArgoCD", metadata: {namespace: "team", name: "team"}}'
    expect 1 "validate bootstrap" "Expected one Argo CD instance on the cluster, found 2"
}
validate_other_project() {
    expect 0 "$APPROVE"; state '.resources["Application/openshift-gitops/x"] = {kind: "Application", metadata: {namespace: "openshift-gitops", name: "x"}, spec: {project: "default"}}'
    expect 2 "validate bootstrap" "Applications outside the rhai-demo project: x"
}
validate_unreadable() { expect 0 "$APPROVE"; fault forbidden; expect 2 "validate bootstrap" "could not be read"; }

# ---- Reconciliation from Git ----

functional() {
    expect 0 "$APPROVE"
    expect 0 "test bootstrap" "Synced and Healthy at 000000000000" "tracked by annotation and installation ID" "reverted a manual change"
    expect 0 "validate bootstrap" "1 Applications registered"
    expect 0 "test bootstrap" "reverted a manual change"
    expect 0 "test bootstrap --remove" "are gone"; expect 0 "test bootstrap --remove" "are gone"
    jq -e '[.resources | keys[] | select(contains("smoke"))] == []' "$dir/state.json" >/dev/null || errors="$errors
    left test resources"
}
functional_pinned() { expect 0 "$APPROVE"; expect 0 "test bootstrap --revision $(printf 'a%.0s' {1..40})" "Healthy at aaaaaaaaaaaa"; }
functional_moved() { # The test Application of the earlier layout moves to its new directory and to main. It and its resources stay.
    expect 0 "$APPROVE"; expect 0 "test bootstrap --revision $(printf 'c%.0s' {1..40})"
    state '.resources["Application/openshift-gitops/bootstrap-smoke-test"] |= (.metadata.uid = "kept" | .spec.source.path = "gitops/bootstrap/tests/smoke-test/manifests")'; : >"$dir/calls"
    expect 0 "test bootstrap" "Synced and Healthy at 000000000000" "reverted a manual change"
    jq -e '.resources["Application/openshift-gitops/bootstrap-smoke-test"] | .metadata.uid == "kept" and .spec.source.path == "deployment/tests/functional/bootstrap-smoke-test/manifests" and .spec.source.targetRevision == "refs/heads/main"' "$dir/state.json" >/dev/null && ! grep -q "delete" "$dir/calls" || errors="$errors
    the test Application was not moved in place"
}
functional_unpublished() { expect 0 "$APPROVE"; fault unpublished; limit=1 expect 1 "test bootstrap" "did not reach the expected revision: Unknown Unknown none ComparisonError" "is published at that revision"; }
functional_old_revision() { expect 0 "$APPROVE"; fault old-revision; limit=1 expect 1 "test bootstrap" "did not reach the expected revision"; }
functional_no_heal() { expect 0 "$APPROVE"; fault no-self-heal; limit=1 expect 1 "test bootstrap" "did not revert a manual change"; }
functional_tracking() { expect 0 "$APPROVE"; fault copied-tracking; expect 1 "test bootstrap" "Unexpected resource tracking"; }
functional_no_github() { expect 0 "$APPROVE"; touch "$dir/no-github"; mark; expect 2 "test bootstrap" "published revision of main could not be read"; unchanged; }
functional_foreign() {
    expect 0 "$APPROVE"; state '.resources["Application/openshift-gitops/bootstrap-smoke-test"] = {kind: "Application", metadata: {namespace: "openshift-gitops", name: "bootstrap-smoke-test"}}'; mark
    expect 1 "test bootstrap" "Another Application named"; expect 1 "test bootstrap --remove" "Another Application named"; unchanged
}
functional_foreign_namespace() {
    expect 0 "$APPROVE"; state '.resources["Namespace//bootstrap-smoke-test"] = {kind: "Namespace", metadata: {name: "bootstrap-smoke-test"}}'; mark
    expect 1 "test bootstrap" "exists without the test Application"; unchanged
}

all="controller_policy uncommitted validate_controller validate_operator validate_automatic validate_tracked unrelated_plan no_reference fresh rerun interrupted_operator interrupted_instance upgrade skipped_build update_available drift plugin_disabled plugin_missing plugin_forbidden preflight_blocked preflight_open \
    foreign_subscription foreign_instance foreign_namespace foreign_project wrong_server unreadable conflict mixed_plan csv_failed no_plan \
    no_instance wrong_pin arguments validate_absent validate_partial validate_restarting validate_admin validate_group_admin validate_second_instance \
    validate_other_project validate_unreadable functional functional_pinned functional_moved functional_unpublished functional_old_revision functional_no_heal \
    functional_tracking functional_no_github functional_foreign functional_foreign_namespace"
# Helpers are functions too, so only the names above count as scenarios.
# shellcheck disable=SC2086
known=" $(echo $all) "
for flow; do [[ $known == *" $flow "* ]] || { echo "No scenario is named $flow"; exit 1; }; done
if (($#)); then all=$*; fi
for flow in $all; do declare -F "$flow" >/dev/null || { echo "Scenario $flow is not defined"; exit 1; }; done
for flow in $all; do scenario "$flow" "$flow"; done
wait

status=0 count=0
for name in $names; do
    count=$((count + 1))
    cat "$tmp/$name/result" || status=1
    grep -q '^ok ' "$tmp/$name/result" || status=1
done
echo "$count scenarios"
exit "$status"
