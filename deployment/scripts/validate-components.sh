#!/usr/bin/env bash
# Check the components in Git against the contract in ADR 0012. Offline and read-only. Needs oc for rendering and Ruby.
# Usage: ./deployment/scripts/validate-components.sh [<component ID>...]
# With IDs, prints them and everything they require in deployment order, as "<ID><tab><directory>".
# Exit codes: 0 valid, 1 not valid.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

ruby -E UTF-8 -ryaml -rjson -ropen3 - "$@" <<'RUBY'
MODULE = "gitops/01-enterprise-ai-platform"
SECTIONS = ["Architecture", "Dependencies", "Deploy", "Verify", "Operations", "Recovery and removal", "Product alignment", "Limitations"]
# Operator package => product in versions.yaml.
PRODUCTS = { "rhods-operator" => "openshift-ai", "rhcl-operator" => "connectivity-link", "kueue-operator" => "kueue",
             "cluster-observability-operator" => "cluster-observability", "opentelemetry-product" => "opentelemetry", "tempo-product" => "tempo" }
# Builds are named after the package, except these.
BUILDS = { "opentelemetry-product" => "opentelemetry-operator", "tempo-product" => "tempo-operator" }

$problems = []
def check(condition, message)
  $problems << message unless condition
  condition
end
def load_yaml(file)
  YAML.safe_load(File.read(file))
rescue StandardError => e
  check(false, "#{file} is not valid YAML: #{e.class}")
  nil
end

products = load_yaml("versions.yaml").fetch("products")
project = load_yaml("gitops/bootstrap/manifests/instance/app-project.yaml").fetch("spec")
cluster_kinds = project["clusterResourceWhitelist"].map { |k| k.values_at("group", "kind") }
architecture = File.read("#{MODULE}/ARCHITECTURE.md")

# ---- Descriptors ----
components = {}
Dir["gitops/{[0-9][0-9]-*,demos}/**/component.yaml"].sort.each do |file|
  meta = load_yaml(file)
  requires = meta["requires"] if meta.is_a?(Hash)
  next unless check(meta.is_a?(Hash) && meta.keys.sort == %w[name requires] && requires.is_a?(Array) && requires.all? { |r| r.is_a?(String) } &&
                    meta["name"].to_s.match?(/\A[a-z0-9]+(-[a-z0-9]+)+\z/), "#{file} needs exactly a name and a list of required IDs")
  next unless check(!components.key?(meta["name"]), "#{meta["name"]} is defined twice")
  components[meta["name"]] = { dir: File.dirname(file), requires: requires }
end

# ---- Graph ----
components.each do |id, c|
  c[:requires].each do |required|
    next unless check(components.key?(required), "#{id} requires #{required}, which does not exist")
    check(c[:dir].start_with?("gitops/demos/") || !components[required][:dir].start_with?("gitops/demos/"), "#{id} is reusable and must not require the demo component #{required}")
  end
end
order = []
visit = lambda do |id, path|
  next unless check(!path.include?(id), "Dependency cycle: #{(path + [id]).join(" -> ")}")
  next if order.include?(id) || !components.key?(id)
  components[id][:requires].each { |r| visit.call(r, path + [id]) }
  order << id unless order.include?(id)
end
selected = ARGV.empty? ? components.keys : ARGV
selected.each { |id| check(components.key?(id), "#{id} does not exist") }
selected.each { |id| visit.call(id, []) }

# ---- Files, Applications and rendered resources ----
owners = {}
components.each do |id, c|
  dir = c[:dir]
  if id.start_with?("platform-")
    check(architecture.include?("| `#{id}` | `#{dir.delete_prefix("#{MODULE}/")}` |"), "#{id} in #{dir} does not match the inventory in ARCHITECTURE.md")
  end
  readme = "#{dir}/README.md"
  headings = File.file?(readme) ? File.read(readme).lines.map(&:strip) : []
  missing = SECTIONS.reject { |s| headings.include?("## #{s}") }
  check(missing.empty?, "#{readme} has no section #{missing.join(", ")}")
  check(File.executable?("#{dir}/validate.sh"), "#{dir}/validate.sh is missing or not executable")
  # deploy.sh skips a script that is not executable.
  %w[preflight.sh configure.sh].each { |name| check(!File.exist?("#{dir}/#{name}") || File.executable?("#{dir}/#{name}"), "#{dir}/#{name} is not executable") }
  Dir["#{dir}/{*,tests/*}.sh"].each { |script| check(system("bash", "-n", script, err: File::NULL), "#{script} has a syntax error") }

  file = "gitops/applications/#{id}.yaml"
  app = File.file?(file) ? load_yaml(file) : nil
  path = (app.dig("spec", "source", "path") if app.is_a?(Hash)).to_s
  want = { "apiVersion" => "argoproj.io/v1alpha1", "kind" => "Application",
           "metadata" => { "name" => id, "namespace" => "openshift-gitops", "labels" => { "app.kubernetes.io/managed-by" => "rhai-demo" } },
           "spec" => { "project" => "rhai-demo",
                       "source" => { "repoURL" => project["sourceRepos"][0], "path" => path, "targetRevision" => "refs/heads/main" },
                       "destination" => { "server" => "https://kubernetes.default.svc" },
                       "syncPolicy" => { "automated" => { "prune" => false, "selfHeal" => true } } } }
  check(app == want, "#{file} is missing or differs from the rules in gitops/bootstrap/README.md")
  next unless check((path == "#{dir}/manifests" || path.start_with?("#{dir}/manifests/")) && File.file?("#{path}/kustomization.yaml"), "#{file} must point to #{dir}/manifests")

  kustomization = load_yaml("#{path}/kustomization.yaml") || {}
  used = (kustomization["resources"] || []) + (kustomization["patches"] || []).map { |p| p["path"] }
  unused = Dir["#{path}/*.yaml"].map { |f| File.basename(f) } - ["kustomization.yaml"] - used
  check(unused.empty?, "#{path} does not use #{unused.join(", ")}")
  out, _, status = Open3.capture3("oc", "kustomize", path)
  next unless check(status.success?, "#{path} does not render. Run: oc kustomize #{path}")

  YAML.load_stream(out).compact.each do |r|
    group = r["apiVersion"].include?("/") ? r["apiVersion"].split("/")[0] : ""
    kind, name, namespace = r["kind"], r["metadata"]["name"], r["metadata"]["namespace"]
    label = "#{kind} #{[namespace, name].compact.join("/")}"
    owner = owners[[group, kind, namespace, name]] ||= id
    check(owner == id, "#{label} belongs to both #{owner} and #{id}")
    if namespace
      check(!%w[openshift-gitops openshift-gitops-operator].include?(namespace), "#{id} must not manage #{label}")
    else
      check(cluster_kinds.include?([group, kind]), "#{label} in #{id} needs a namespace, or its kind in gitops/bootstrap/manifests/instance/app-project.yaml")
    end
    next unless kind == "Subscription" && group == "operators.coreos.com"
    spec = r["spec"]
    target = products[PRODUCTS[spec["name"]]]
    next unless check(target && target["version"] && target["channel"], "#{spec["name"]} in #{id} has no approved target in versions.yaml")
    check(spec["channel"] == target["channel"] && spec["installPlanApproval"] == "Manual" && name == spec["name"] &&
          spec["startingCSV"].to_s.match?(/\A#{Regexp.escape(BUILDS.fetch(spec["name"], spec["name"]))}\.v?#{Regexp.escape(target["version"])}\.\d/),
          "The Subscription for #{spec["name"]} must use the target in versions.yaml, Manual approval and a pinned build")
  end
end
(Dir["gitops/applications/*.yaml"].map { |f| File.basename(f, ".yaml") } - components.keys).each { |id| check(false, "gitops/applications/#{id}.yaml has no component") }

abort $problems.uniq.join("\n") unless $problems.empty?
if ARGV.empty?
  puts "Checked #{components.size} components and #{owners.size} resources."
else
  order.each { |id| puts "#{id}\t#{components[id][:dir]}" }
end
RUBY
