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
             "cluster-observability-operator" => "cluster-observability", "opentelemetry-product" => "opentelemetry", "tempo-product" => "tempo",
             "odf-operator" => "openshift-data-foundation", "nfd" => "node-feature-discovery", "gpu-operator-certified" => "nvidia-gpu-operator" }
# Builds are named after the package, except these.
BUILDS = { "opentelemetry-product" => "opentelemetry-operator", "tempo-product" => "tempo-operator" }

$problems = []
def check(condition, message)
  $problems << message unless condition
  condition
end
def load_yaml(file)
  check(YAML.parse_stream(File.read(file)).children.size == 1, "#{file} must hold exactly one YAML document")
  YAML.safe_load(File.read(file))
rescue StandardError => e
  check(false, "#{file} is not valid YAML: #{e.class}")
  nil
end

# Leaf fields that a partial resource sets, as "spec.a.b". A list counts as one value.
def fields(value, path = [])
  return [path.join(".")] unless value.is_a?(Hash) && !value.empty?
  value.flat_map { |key, inner| fields(inner, path + [key]) }
end
# Follow a kustomization through its resources and features. Features add to the base and never overwrite each other, so their order has no effect.
def inspect_kustomization(path, root, seen, set)
  return if seen.include?(path)
  seen << path
  kustomization = load_yaml("#{path}/kustomization.yaml") || {}
  feature = kustomization["kind"] == "Component"
  patches = kustomization["patches"] || []
  sources = (kustomization["resources"] || []) + (kustomization["components"] || []) + patches.map { |p| p["path"] }.compact
  check(patches.all? { |p| p["path"] && !p.key?("patch") }, "#{path} needs its patches in files")
  sources.each do |source|
    full = File.expand_path(source, path).delete_prefix("#{Dir.pwd}/")
    next unless check(full.start_with?("#{root}/"), "#{path} uses #{source}, which is outside #{root}")
    inspect_kustomization(full, root, seen, set) if File.file?("#{full}/kustomization.yaml")
  end
  unused = Dir["#{path}/*.{yaml,yml,json}"].map { |f| File.basename(f) } - ["kustomization.yaml"] - sources
  check(unused.empty?, "#{path} does not use #{unused.join(", ")}")
  return unless feature
  patches.map { |p| p["path"] }.compact.each do |file|
    patch = load_yaml("#{path}/#{file}")
    next unless check(patch.is_a?(Hash) && patch["kind"], "#{path}/#{file} must be a partial resource")
    fields(patch.reject { |key, _| %w[apiVersion kind metadata].include?(key) }).each do |field|
      other = set[[patch["kind"], patch.dig("metadata", "name"), field]] ||= path
      check(other == path, "#{field} of #{patch["kind"]} is set by both #{other} and #{path}")
    end
  end
end

products = load_yaml("versions.yaml").fetch("products")
project = load_yaml("gitops/bootstrap/manifests/instance/app-project.yaml").fetch("spec")
cluster_kinds = project["clusterResourceWhitelist"].map { |k| k.values_at("group", "kind") }
architecture = File.read("#{MODULE}/ARCHITECTURE.md")
# What Argo CD may write: the role that its Operator grants, and our addition.
OPERATOR_ROLE = %w[operators.coreos.com operator.openshift.io user.openshift.io config.openshift.io console.openshift.io rbac.authorization.k8s.io
                   storage.k8s.io machine.openshift.io machineconfiguration.openshift.io]
CORE_ROLE = %w[namespaces persistentvolumeclaims persistentvolumes configmaps]
added = load_yaml("gitops/bootstrap/manifests/instance/controller-role.yaml")["rules"].flat_map { |r| r["apiGroups"].product(r["resources"]) }

# ---- Descriptors ----
components = {}
Dir["{gitops/[0-9][0-9]-*,demos/*/gitops}/**/component.yaml"].sort.each do |file|
  meta = load_yaml(file)
  requires = meta["requires"] if meta.is_a?(Hash)
  next unless check(meta.is_a?(Hash) && meta.keys.sort == %w[name requires] && requires.is_a?(Array) && requires.all? { |r| r.is_a?(String) } &&
                    meta["name"].to_s.match?(/\A[a-z0-9]+(-[a-z0-9]+)+\z/), "#{file} needs exactly a name and a list of required IDs")
  next unless check(!components.key?(meta["name"]), "#{meta["name"]} is defined twice")
  components[meta["name"]] = { dir: File.dirname(file), requires: requires }
end

# ---- Registration: one Application beside each component.yaml and nowhere else. Bootstrap, tests, examples and fixtures have their own rules. ----
# Whether a file holds an Argo CD Application at any depth, in any YAML notation. Reads the syntax tree, so nothing in the file is loaded.
def application?(file)
  YAML.parse_stream(File.read(file)).any? do |node|
    next unless node.is_a?(Psych::Nodes::Mapping)
    values = node.children.each_slice(2).select { |pair| pair.all? { |n| n.is_a?(Psych::Nodes::Scalar) } }.to_h { |key, value| [key.value, value.value] }
    values["kind"].to_s.match?(/\AApplication(Set)?\z/) && values["apiVersion"].to_s.start_with?("argoproj.io/")
  end
rescue Psych::SyntaxError
  check(false, "#{file} is not valid YAML")
  false
end
inside = Dir["{gitops,deployment,demos,docs}/**/*.{yaml,yml,json}"].reject { |f| f.start_with?("gitops/bootstrap/") || f.match?(%r{/tests/|\Ademos/[^/]+/(examples|fixtures)/}) }.sort
directories = components.values.map { |c| c[:dir] }
inside.each do |file|
  dir = File.dirname(file)
  case File.basename(file)
  when "component.yaml" then check(file.match?(%r{\A(gitops/\d\d-[^/]+|demos/[^/]+/gitops)/}), "#{file} belongs in a numbered module or in demos/<scenario>/gitops/")
  when /\Akustomization\.ya?ml\z/ then check(File.basename(dir) != "manifests" || File.file?("#{File.dirname(dir)}/component.yaml"), "#{dir} has no component.yaml beside it")
  end
  next unless application?(file)
  check(File.basename(file) == "application.yaml" && directories.include?(dir), "#{file} registers an Application outside its component. Use application.yaml beside component.yaml")
end

# ---- Graph ----
# The protected architecture decides what a Platform component requires. Only solid arrows count. A component without a directory entry yet is planned.
inventory = architecture.scan(/^\| (\w+) \| `([a-z0-9-]+)` \| `/).to_h
graph = Hash.new { |hash, id| hash[id] = [] }
architecture[/^## Dependency graph\n.*?^```mermaid\n(.*?)^```/m, 1].to_s.lines.map(&:strip).grep(/--|==/).each do |line|
  from, to = line.match(/\A(\w+(?: & \w+)*) --> (\w+(?: & \w+)*)\z/)&.captures&.map { |side| side.split(" & ") }
  next unless check(from && (from + to).all? { |key| inventory.key?(key) }, "The graph in ARCHITECTURE.md has a line that this check cannot read: #{line}")
  from.product(to) { |required, id| graph[inventory[id]] << inventory[required] }
end
components.each do |id, c|
  next unless id.start_with?("platform-") || c[:dir].start_with?("#{MODULE}/")
  (c[:requires] - graph[id]).each { |other| check(false, "#{id} requires #{other}, but the graph in ARCHITECTURE.md does not show it") }
  (graph[id] - c[:requires]).each { |other| check(false, "#{id} does not require #{other}, but the graph in ARCHITECTURE.md shows it") }
end
components.each do |id, c|
  c[:requires].each do |required|
    next unless check(components.key?(required), "#{id} requires #{required}, which does not exist")
    check(c[:dir].start_with?("demos/") || !components[required][:dir].start_with?("demos/"), "#{id} is reusable and must not require the demo component #{required}")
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
  if id.start_with?("platform-") || dir.start_with?("#{MODULE}/")
    check(architecture.include?("| `#{id}` | `#{dir.delete_prefix("#{MODULE}/")}` |"), "#{id} in #{dir} does not match the inventory in ARCHITECTURE.md")
  end
  readme = "#{dir}/README.md"
  headings = File.file?(readme) ? File.read(readme).lines.map(&:strip) : []
  missing = SECTIONS.reject { |s| headings.include?("## #{s}") }
  check(missing.empty?, "#{readme} has no section #{missing.join(", ")}")
  check(File.executable?("#{dir}/validate.sh"), "#{dir}/validate.sh is missing or not executable")
  # deploy.sh skips a script that is not executable.
  %w[preflight.sh configure.sh].each { |name| check(!File.exist?("#{dir}/#{name}") || File.executable?("#{dir}/#{name}"), "#{dir}/#{name} is not executable") }
  Dir["#{dir}/{*,tests/*}.sh"].each do |script|
    check(system("bash", "-n", script, err: File::NULL), "#{script} has a syntax error")
    text = File.read(script)
    # A function that a second owner needs belongs in deployment/scripts/, ADR 0009.
    foreign = text.scan(/^\s*(?:source|\.) .*/).select { |line| line.include?("..") && !line.match?(%r{(\.\./)+deployment/scripts/[a-z-]+\.sh"\s*\z}) }
    check(foreign.empty?, "#{script} uses a script of another component: #{foreign.map(&:strip).join(", ")}")
    check(!text.match?(/\brender\b.*gitops|\brender\b.*manifests/), "#{script} renders a fixed directory. Use desired <component directory>, which follows the Application")
  end
  Dir["#{dir}/**/*"].select { |f| File.symlink?(f) }.each { |link| check(false, "#{link} is a symbolic link. Keep the file itself in the component") }

  file = "#{dir}/application.yaml"
  next unless check(File.file?(file), "#{file} is missing. Each component registers one Application")
  app = load_yaml(file)
  path = (app.dig("spec", "source", "path") if app.is_a?(Hash)).to_s
  registered = (app.dig("metadata", "name") if app.is_a?(Hash))
  next unless check(registered == id, "#{file} registers #{registered || "nothing"}, but the component is #{id}")
  want = { "apiVersion" => "argoproj.io/v1alpha1", "kind" => "Application",
           "metadata" => { "name" => id, "namespace" => "openshift-gitops", "labels" => { "app.kubernetes.io/managed-by" => "rhai-demo" } },
           "spec" => { "project" => "rhai-demo",
                       "source" => { "repoURL" => project["sourceRepos"][0], "path" => path, "targetRevision" => "refs/heads/main" },
                       "destination" => { "server" => "https://kubernetes.default.svc" },
                       "syncPolicy" => { "automated" => { "prune" => false, "selfHeal" => true } } } }
  check(app == want, "#{file} differs from the rules in gitops/bootstrap/README.md")
  # The path must be written in its shortest form, so that ../ cannot leave the component.
  canonical = File.expand_path(path) == "#{Dir.pwd}/#{path}"
  next unless check(canonical && "#{path}/".start_with?("#{dir}/manifests/") && File.file?("#{path}/kustomization.yaml"), "#{file} must point to #{dir}/manifests or a directory inside it, without ../")

  inspect_kustomization(path, "#{dir}/manifests", seen = [], {})
  (Dir["#{dir}/manifests/features/*/"].map { |d| d.chomp("/") } - seen).each { |feature| check(false, "#{path} does not use the feature #{File.basename(feature)}") }
  out, _, status = Open3.capture3("oc", "kustomize", path)
  next unless check(status.success?, "#{path} does not render. Run: oc kustomize #{path}")

  YAML.load_stream(out).compact.each do |r|
    group = r["apiVersion"].include?("/") ? r["apiVersion"].split("/")[0] : ""
    kind, name, namespace = r["kind"], r["metadata"]["name"], r["metadata"]["namespace"]
    label = "#{kind} #{[namespace, name].compact.join("/")}"
    check(group != "argoproj.io", "#{path} renders #{label}. Keep Applications outside manifests/")
    owner = owners[[group, kind, namespace, name]] ||= id
    check(owner == id, "#{label} belongs to both #{owner} and #{id}")
    if namespace
      check(!%w[openshift-gitops openshift-gitops-operator].include?(namespace), "#{id} must not manage #{label}")
    else
      check(cluster_kinds.include?([group, kind]), "#{label} in #{id} needs a namespace, or its kind in gitops/bootstrap/manifests/instance/app-project.yaml")
    end
    plural = kind.downcase.sub(/([^aeiou])y\z/, '\1ie').sub(/s\z/, "se") + "s"
    check(OPERATOR_ROLE.include?(group) || (group == "" && CORE_ROLE.include?(plural)) || added.include?([group, plural]),
          "Argo CD may not write #{label} for #{id}. Add #{plural} to gitops/bootstrap/manifests/instance/controller-role.yaml")
    next unless kind == "Subscription" && group == "operators.coreos.com"
    spec = r["spec"]
    target = products[PRODUCTS[spec["name"]]]
    next unless check(target && target["version"] && target["channel"], "#{spec["name"]} in #{id} has no approved target in versions.yaml")
    check(spec["channel"] == target["channel"] && spec["installPlanApproval"] == "Manual" && name == spec["name"] &&
          spec["startingCSV"].to_s.match?(/\A#{Regexp.escape(BUILDS.fetch(spec["name"], spec["name"]))}\.v?#{Regexp.escape(target["version"])}\.\d/),
          "The Subscription for #{spec["name"]} must use the target in versions.yaml, Manual approval and a pinned build")
  end
end
abort $problems.uniq.join("\n") unless $problems.empty?
if ARGV.empty?
  puts "Checked #{components.size} components and #{owners.size} resources."
else
  order.each { |id| puts "#{id}\t#{components[id][:dir]}" }
end
RUBY
