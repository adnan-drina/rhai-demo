#!/usr/bin/env bash
# Check the ApplicationSets, their stages and the components in Git against ADR 0012. Offline and read-only. Needs oc for rendering and Ruby.
# check-harness.sh and every deployment run it.
# Exit codes: 0 valid, 1 not valid.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

ruby -E UTF-8 -ryaml -rjson -ropen3 - <<'RUBY'
PLATFORM = "gitops/platform"
# Platform, each solution and the components of each demo are a module: one ApplicationSet with its own stages.
MODULES = "{gitops/platform,gitops/solutions/*,demos/*/gitops}"
def short(root) root.delete_prefix("gitops/solutions/").delete_prefix("gitops/").delete_prefix("demos/").delete_suffix("/gitops") end
SOURCES = %w[operator instance aggregate].freeze
# Where Argo CD may build a component: a source, or an overlay beside the sources that gives it another configuration in a later stage.
BUILDS_FROM = %r{(operator|instance|aggregate|overlays/[a-z0-9]+(-[a-z0-9]+)*)}
GROUPS = %w[components cluster-configs models].freeze
SECTIONS = ["Architecture", "Dependencies", "Deploy", "Verify", "Operations", "Recovery and removal", "Product alignment", "Limitations"]
# Operator package => product in versions.yaml.
PRODUCTS = { "rhods-operator" => "openshift-ai", "rhcl-operator" => "connectivity-link", "kueue-operator" => "kueue",
             "cluster-observability-operator" => "cluster-observability", "opentelemetry-product" => "opentelemetry", "tempo-product" => "tempo",
             "odf-operator" => "openshift-data-foundation", "nfd" => "node-feature-discovery", "gpu-operator-certified" => "nvidia-gpu-operator" }
# operator/ holds these kinds only, because it installs and does not configure.
INSTALLS = %w[v1/Namespace operators.coreos.com/v1/OperatorGroup operators.coreos.com/v1alpha1/Subscription].freeze
# ADR 0013: the shared configuration of OpenShift AI has one owner, whatever the resource is called. A new capability becomes a feature of that component.
SHARED_OWNER = "platform-rhoai-core"
SHARED = %r{\A(datasciencecluster\.opendatahub\.io|dscinitialization\.opendatahub\.io|services\.platform\.opendatahub\.io)/|/OdhDashboardConfig\z}
PROFILES = %w[openshift-ai-foundation models-as-a-service].freeze
# All that a resource may tell Argo CD. Hooks, partial ownership, replacement and ignored differences would let a second writer in or hide drift.
SYNC_OPTIONS = %w[Prune=false Delete=false SkipDryRunOnMissingResource=true].freeze
# Builds are named after the package, except these.
BUILDS = { "opentelemetry-product" => "opentelemetry-operator", "tempo-product" => "tempo-operator" }

$problems = []
def check(condition, message)
  $problems << message unless condition
  condition
end
# Every YAML document in a file.
def load_documents(file)
  YAML.parse_stream(File.read(file)).children.map { |document| YAML.safe_load(Psych::Nodes::Stream.new.tap { |one| one.children << document }.to_yaml) }
rescue StandardError => e
  check(false, "#{file} is not valid YAML: #{e.class}")
  []
end
def load_yaml(file)
  documents = load_documents(file)
  check(documents.size < 2, "#{file} must hold exactly one YAML document")
  documents[0]
end

# Render directories, eight at a time. Returns the resources of each one that renders.
def render_all(paths)
  paths.each_slice(8).flat_map { |some| some.map { |path| Thread.new { [path, *Open3.capture2e("oc", "kustomize", path)] } }.map(&:value) }
       .select { |path, _, status| check(status.success?, "#{path} does not render. Run: oc kustomize #{path}") }
       .map { |path, out, _| [path, YAML.load_stream(out).compact] }.to_h
end

# Follow a kustomization through its resources and features.
def inspect_kustomization(path, root, seen)
  return if seen.include?(path)
  seen << path
  kustomization = load_yaml("#{path}/kustomization.yaml") || {}
  patches = kustomization["patches"] || []
  sources = (kustomization["resources"] || []) + (kustomization["components"] || []) + patches.map { |p| p["path"] }.compact
  check(patches.all? { |p| p["path"] && !p.key?("patch") }, "#{path} needs its patches in files")
  sources.each do |source|
    full = File.expand_path(source, path).delete_prefix("#{Dir.pwd}/")
    next unless check(full.start_with?("#{root}/"), "#{path} uses #{source}, which is outside #{root}")
    own = path[%r{\A#{Regexp.escape(root)}/[^/]+}]
    check(["#{root}/aggregate", "#{root}/overlays"].include?(own) || full.start_with?("#{own}/"), "#{path} uses #{source} from another source. Only aggregate/ and overlays/ build on another source")
    inspect_kustomization(full, root, seen) if File.file?("#{full}/kustomization.yaml")
  end
  unused = Dir["#{path}/*.{yaml,yml,json}"].map { |f| File.basename(f) } - ["kustomization.yaml"] - sources
  check(unused.empty?, "#{path} does not use #{unused.join(", ")}")
end

def group(resource) resource["apiVersion"].include?("/") ? resource["apiVersion"].split("/")[0] : "" end
def label(resource) "#{resource["kind"]} #{resource["metadata"].values_at("namespace", "name").compact.join("/")}" end
# The plural that the API uses for a kind.
def plural(kind) kind.downcase.sub(/([^aeiou])y\z/, '\1ie').sub(/s\z/, "se") + "s" end
# Kustomize decides the result, and a person must be able to find out why. So every resource in a source file reaches the cluster, and every value arrives as
# written unless a patch file of this component sets the same field. What a transformer changes, or what gets lost without a patch, is a finding.
# Two patches of one source may not disagree, because then only their order decides. An overlay may change what its source sets.
def check_composition(built, rendered)
  find = lambda do |one|
    rendered.select { |r| group(r) == group(one) && r["kind"] == one["kind"] && r["metadata"]["name"] == one["metadata"]["name"] && [nil, r["metadata"]["namespace"]].include?(one["metadata"]["namespace"]) }
  end
  resources, patches = [], []
  built.each do |path|
    kustomization = load_yaml("#{path}/kustomization.yaml") || {}
    objects = ->(file) { File.file?("#{path}/#{file}") ? load_documents("#{path}/#{file}").select { |r| r.is_a?(Hash) && r["apiVersion"] && r["kind"] } : [] }
    kustomization["resources"].to_a.each { |file| objects.call(file).each { |r| resources << ["#{path}/#{file}", r] } }
    kustomization["patches"].to_a.each do |patch|
      file, target = patch.values_at("path", "target")
      next unless file
      objects.call(file).each do |r|
        next unless check(r["$patch"] != "delete", "#{path}/#{file} removes #{label(r)}. Removing a resource is a lifecycle operation of its own")
        find.call(r).each { |found| patches << ["#{path}/#{file}", found, leaves(r)] }
      end
      # A list of operations, as in JSON 6902.
      operations = load_documents("#{path}/#{file}").select { |r| r.is_a?(Array) }.flatten.select { |o| o.is_a?(Hash) && o["op"] != "test" }
      next if operations.empty? || !target
      rendered.select { |r| target["kind"].to_s == r["kind"] && [nil, r["metadata"]["name"]].include?(target["name"]) }.each do |found|
        patches << ["#{path}/#{file}", found, operations.map { |o| [o["path"].to_s.split("/").drop(1).map { |key| key.gsub("~1", "/").gsub("~0", "~") }, o["value"]] }]
      end
    end
  end
  within = ->(one, other) { one.first(other.size) == other || other.first(one.size) == one }
  resources.each do |file, source|
    found = find.call(source)
    next unless check(found.size == 1, "#{label(source)} in #{file} does not reach the render")
    lost = leaves(source).reject { |keys, value| found[0].dig(*keys) == value }
    silent = lost.reject { |keys, _| patches.any? { |_, r, set| r.equal?(found[0]) && set.any? { |changed, _| within.call(changed.map(&:to_s), keys.map(&:to_s)) } } }
    check(silent.empty?, "#{label(source)} is rendered with another value than in #{file}, and no patch sets it: #{silent.map { |keys, _| keys.join(".") }.join(", ")}")
    # What protects a resource from deletion stays, whatever a patch says.
    option = "argocd.argoproj.io/sync-options"
    dropped = [source, found[0]].map { |r| r["metadata"]["annotations"].to_h[option].to_s.split(",") }.reduce(:-)
    check(dropped.empty?, "#{label(source)} loses #{dropped.join(", ")}, which #{file} sets to protect it")
  end
  patches.each do |file, found, set|
    source = file[%r{\A.*?/(operator|instance|overlays/[^/]+)(?=/)}]
    set.reject { |keys, value| keys.any? { |key| key.to_s.start_with?("$") } || value.is_a?(Array) || (found.dig(*keys) == value rescue true) }.each do |keys, _|
      others = patches.select { |other, r, more| other != file && r.equal?(found) && more.any? { |changed, _| within.call(changed.map(&:to_s), keys.map(&:to_s)) } }.map(&:first)
      check(!others.empty?, "#{label(found)} is rendered with another value than in #{file}, and no patch sets it: #{keys.join(".")}")
      rivals = others.select { |other| other.start_with?("#{source}/") }
      check(rivals.empty?, "#{file} and #{rivals.join(", ")} set #{keys.join(".")} of #{label(found)} to different values. Keep one, or use an overlay")
    end
  end
end
# What a later configuration of a component does to a resource, for the person who reviews it.
def differences(before, after)
  old, new = [before, after].map { |r| leaves(r).to_h }
  (old.keys | new.keys).reject { |keys| old[keys] == new[keys] || (new[keys].nil? && new.keys.any? { |k| k.first(keys.size) == keys }) }
                       .map { |keys| "#{keys.join(".")} from #{old.key?(keys) ? old[keys].to_json : "unset"} to #{new.key?(keys) ? new[keys].to_json : "unset"}" }
end
def leaves(value, path = [])
  value.is_a?(Hash) && !value.empty? ? value.flat_map { |key, inner| leaves(inner, path + [key]) } : [[path, value]]
end

products = load_yaml("versions.yaml").fetch("products")
project = load_yaml("deployment/bootstrap/instance/app-project.yaml").fetch("spec")
cluster_kinds = project["clusterResourceWhitelist"].map { |k| k.values_at("group", "kind") }
architecture = File.read("#{PLATFORM}/ARCHITECTURE.md")
# What Argo CD may write: the role that its Operator grants, and our addition.
OPERATOR_ROLE = %w[operators.coreos.com operator.openshift.io user.openshift.io config.openshift.io console.openshift.io rbac.authorization.k8s.io
                   storage.k8s.io machine.openshift.io machineconfiguration.openshift.io]
CORE_ROLE = %w[namespaces persistentvolumeclaims persistentvolumes configmaps]
added = load_yaml("deployment/bootstrap/instance/controller-role.yaml")["rules"].flat_map { |r| r["apiGroups"].product(r["resources"]) }

# ---- ApplicationSets. Every module has one, with one base and cumulative stages. deployment/bootstrap/README.md explains the settings. ----
# What keeps deployed resources safe and every Application inside the project.
def check_application_set(dir, resources, repository)
  set, spec = resources[0], resources[0]["spec"].to_h
  template = spec["template"].to_h["spec"].to_h
  check(resources.size == 1 && set["kind"] == "ApplicationSet" && set["metadata"].slice("name", "namespace") == { "name" => { "platform" => "enterprise-ai-platform" }.fetch(short(dir.delete_suffix("/argocd/base")), short(dir.delete_suffix("/argocd/base"))), "namespace" => "openshift-gitops" },
        "#{dir} must hold one ApplicationSet with the name of its module, in openshift-gitops")
  check(spec["syncPolicy"] == { "applicationsSync" => "create-update", "preserveResourcesOnDeletion" => true } && set["metadata"]["finalizers"] == ["resources-finalizer.argocd.argoproj.io"],
        "#{dir} must never delete Applications or their resources. It needs create-update, preserveResourcesOnDeletion and the finalizer")
  check(template["syncPolicy"] == { "automated" => { "prune" => false, "selfHeal" => true } }, "#{dir} must synchronize and self-heal automatically, and never prune")
  check(template["project"] == "rhai-demo" && template["source"] == { "repoURL" => repository, "path" => "{{ .path }}", "targetRevision" => "refs/heads/main" } &&
        template["destination"] == { "server" => "https://kubernetes.default.svc" }, "#{dir} must use the project rhai-demo, main of this repository and this cluster")
  # Progressive syncs are a Technology Preview, and a generator other than the list would hide what a stage deploys.
  extra = (spec.keys - %w[goTemplate goTemplateOptions generators syncPolicy template]) + (template.keys - %w[project source destination syncPolicy])
  check(extra.empty? && spec["generators"] == [{ "list" => { "elements" => [] } }], "#{dir} uses more than an empty list generator and the approved settings#{": " + extra.join(", ") unless extra.empty?}")
end
modules = Dir["#{MODULES}/argocd"].sort.map { |dir| [File.dirname(dir), Dir["#{dir}/overlays/*"].sort] }.to_h
modules.keys.group_by { |root| short(root) }.each { |name, roots| check(roots.size == 1, "#{roots.join(" and ")} would share the ApplicationSet #{name}. The owner decides on another name") }
sets = render_all(modules.flat_map { |root, stages| ["#{root}/argocd/base"] + stages })
components = {}
modules.each do |root, stages|
  base = "#{root}/argocd/base"
  next unless sets[base] && check(!stages.empty?, "#{root}/argocd has no stage in overlays/")
  check_application_set(base, sets[base], project["sourceRepos"][0])
  allowed = { base => %w[applicationset.yaml kustomization.yaml] }.merge(stages.map { |stage| [stage, %w[applications.yaml kustomization.yaml]] }.to_h)
  (Dir["#{root}/argocd/**/*"].select { |f| File.file?(f) || File.symlink?(f) } - allowed.flat_map { |dir, files| files.map { |file| "#{dir}/#{file}" } }).each do |file|
    check(false, "#{file} is misplaced. argocd/ holds the ApplicationSet in base/ and an applications.yaml for each stage in overlays/")
  end
  before = []
  stages.each_with_index do |stage, position|
    next unless sets[stage]
    set = sets[stage][0]
    elements = set.dig("spec", "generators", 0, "list", "elements").to_a
    set["spec"]["generators"][0]["list"]["elements"] = [] if set.dig("spec", "generators", 0, "list")
    check(sets[stage].size == 1 && set == sets[base][0], "#{stage} changes more than the list of components")
    # A stage that left out a component of an earlier one would stop updating it. A changed name would be another Application.
    check(elements.first(before.size).map { |e| e["name"] } == before.map { |e| e["name"] }, "#{stage} does not keep every component of the earlier stages")
    check(elements != before, "#{stage} changes nothing")
    # It may give an earlier component another configuration: another directory of the same component.
    elements.first(before.size).zip(before).each do |element, old|
      id, path = element.values_at("name", "path")
      next if element == old || id != old["name"] || !components.key?(id)
      next unless check(element.keys.sort == %w[name path] && path.to_s.match?(%r{\A#{Regexp.escape(components[id][:dir])}/#{BUILDS_FROM}\z}),
                        "#{stage} moves #{id} to #{path}. A later stage may only use an overlay of the same component, in #{components[id][:dir]}/overlays/")
      components[id][:paths] << path
      components[id][:stages] << stage
    end
    elements.drop(before.size).each do |element|
      id, path = element.values_at("name", "path")
      next unless check(element.keys.sort == %w[name path] && id.to_s.match?(/\A[a-z0-9]+(-[a-z0-9]+)+\z/), "#{stage} needs exactly a name and a path for each component")
      next unless check(!components.key?(id), "#{id} is selected twice")
      place = root.start_with?("demos/") ? "" : "(#{GROUPS.join("|")})/"
      next unless check(path.to_s.match?(%r{\A#{Regexp.escape(root)}/#{place}[a-z0-9]+([.-][a-z0-9]+)*/#{BUILDS_FROM}\z}),
                        "#{id} in #{stage} must name #{SOURCES.join("/, ")}/ or an overlay of a component in its own module, not #{path}")
      components[id] = { dir: path[%r{\A(.*)/#{BUILDS_FROM}\z}, 1], paths: [path], stages: [stage], stage: [root, position] }
    end
    before = elements
  end
end
directories = components.values.group_by { |c| c[:dir] }

# ---- Placement. Every file of a module belongs to its guide, its ApplicationSet or one component that a stage selects. ----
orphans = []
Dir["{gitops,demos/*/gitops}/**/*"].select { |f| File.file?(f) || File.symlink?(f) }.sort.each do |file|
  next if file.match?(%r{\Agitops/(README\.md|platform/ARCHITECTURE\.md|(platform|solutions/[^/]+)/((#{GROUPS.join("|")})/)?README\.md)\z}) || modules.keys.any? { |root| file.start_with?("#{root}/argocd/") }
  component = file[%r{\A(gitops/(platform|solutions/[^/]+)/(#{GROUPS.join("|")})|demos/[^/]+/gitops)/[a-z0-9]+([.-][a-z0-9]+)*(?=/)}]
  if component.nil?
    check(false, "#{file} is misplaced. A component belongs in #{GROUPS.join("/, ")}/ of the Platform or a solution, or in demos/<scenario>/gitops/")
  elsif !directories.key?(component)
    orphans << component
  end
end
orphans.uniq.each { |component| check(false, "No stage in argocd/overlays/ selects #{component}, so nothing deploys it") }

# The kind of every resource in a file, as "<apiVersion>/<kind>", at any depth and in any YAML notation. Reads the syntax tree, so nothing in the file is loaded.
def kinds(file)
  YAML.parse_stream(File.read(file)).select { |node| node.is_a?(Psych::Nodes::Mapping) }.map do |node|
    values = node.children.each_slice(2).select { |pair| pair.all? { |n| n.is_a?(Psych::Nodes::Scalar) } }.to_h { |key, value| [key.value, value.value] }
    "#{values["apiVersion"]}/#{values["kind"]}" if values["apiVersion"] && values["kind"]
  end.compact
rescue Psych::SyntaxError
  check(false, "#{file} is not valid YAML")
  []
end
# Applications come from the ApplicationSets only. Tests, examples and fixtures have their own rules.
written = modules.keys.map { |root| "#{root}/argocd/base/applicationset.yaml" }
inside = Dir["{gitops,deployment,demos,docs}/**/*.{yaml,yml,json}"].reject { |f| f.match?(%r{/tests/|\Ademos/[^/]+/(examples|fixtures)/}) }.sort
(inside - written).each do |file|
  check(kinds(file).none? { |k| k.match?(%r{\Aargoproj\.io/[^/]+/Application(Set)?\z}) }, "#{file} registers an Application. Select the component in a stage of its module and remove the file")
end

# Ignored differences hide drift, wherever someone sets them.
Dir["{gitops,demos,deployment/bootstrap}/**/*.{yaml,yml}"].reject { |f| f.match?(%r{/tests/|\Ademos/[^/]+/(examples|fixtures)/}) }.sort.each do |file|
  check(!File.read(file).match?(/^[^#]*ignore\w*Differences/i), "#{file} ignores differences, which hides drift. Declare the value in the component that owns the resource")
end

# ---- Graph ----
# The protected architecture decides what a Platform component needs. Only solid arrows count. A component that no stage selects yet is planned.
inventory = architecture.scan(/^\| (\w+) \| `([a-z0-9-]+)` \| `/).to_h
graph = Hash.new { |hash, id| hash[id] = [] }
architecture[/^## Dependency graph\n.*?^```mermaid\n(.*?)^```/m, 1].to_s.lines.map(&:strip).grep(/--|==/).each do |line|
  from, to = line.match(/\A(\w+(?: & \w+)*) --> (\w+(?: & \w+)*)\z/)&.captures&.map { |side| side.split(" & ") }
  next unless check(from && (from + to).all? { |key| inventory.key?(key) }, "The graph in ARCHITECTURE.md has a line that this check cannot read: #{line}")
  from.product(to) { |required, id| graph[inventory[id]] << inventory[required] }
end
# A deployment checks every earlier stage before it starts a new one, so each requirement belongs in an earlier stage. That also rules out a cycle.
components.each do |id, c|
  next unless id.start_with?("platform-") || c[:dir].start_with?("#{PLATFORM}/")
  graph[id].uniq.each do |required|
    next unless check(components.key?(required), "#{id} needs #{required}, which no stage selects")
    check((components[required][:stage] <=> c[:stage]) == -1, "#{id} needs #{required}, which must be in an earlier stage. See the graph in ARCHITECTURE.md")
  end
end

# A profile is validated by the functional tests that the architecture names for it. Without one, a result would claim more than anyone tested.
PROFILES.each do |profile|
  required = architecture[/^\| `#{profile}` \|.*\| ([^|]*) \|$/, 1].to_s.scan(/`([a-z0-9-]+)`/).flatten
  check(!required.empty?, "ARCHITECTURE.md names no functional test for the profile #{profile}")
  last = modules[PLATFORM].to_a.index { |stage| stage.end_with?("-#{profile}") }
  required.each do |id|
    check(inventory.value?(id), "ARCHITECTURE.md requires a functional test of #{id} for #{profile}, but does not list that component")
    file = "deployment/tests/functional/#{id}.sh"
    check(!components.key?(id) || (File.file?(file) && File.read(file).include?("test_#{id.tr("-", "_")}() {")), "#{id} has no functional test in #{file}, and the profile #{profile} requires it")
    check(last.nil? || (components.key?(id) && components[id][:stage][1] <= last), "The profile #{profile} is complete without #{id}, although it requires the functional test of that component")
  end
end

# ---- Component directories ----
directories.each do |dir, members|
  readme = "#{dir}/README.md"
  headings = File.file?(readme) ? File.read(readme).lines.map(&:strip) : []
  missing = SECTIONS.reject { |s| headings.include?("## #{s}") }
  check(missing.empty?, "#{readme} has no section #{missing.join(", ")}")
  Dir["#{dir}/**/*"].select { |f| File.symlink?(f) }.each { |link| check(false, "#{link} is a symbolic link. Keep the file itself in the component") }

  # Everything that Kustomize could build belongs to a source. operator/ installs, instance/ configures and aggregate/ only combines the two.
  seen = []
  members.flat_map { |c| c[:paths] }.each { |path| inspect_kustomization(path, dir, seen) if File.file?("#{path}/kustomization.yaml") }
  Dir["#{dir}/**/kustomization.y{a,}ml"].map { |f| File.dirname(f) }.sort.each do |built|
    check((SOURCES + ["overlays"]).include?(built.delete_prefix("#{dir}/")[%r{\A[^/]+}]), "#{built} is outside #{SOURCES.join("/, ")}/ and overlays/ of its component")
    check(seen.include?(built), "No stage deploys #{built}")
  end
  # An overlay changes one source and leaves the rest of the component alone.
  Dir["#{dir}/overlays/*/kustomization.yaml"].sort.each do |file|
    bases = (load_yaml(file) || {})["resources"].to_a.select { |r| File.directory?(File.expand_path(r, File.dirname(file))) }
    check(bases.size == 1, "#{File.dirname(file)} must build on exactly one source or overlay of its component")
  end
  if File.file?("#{dir}/aggregate/kustomization.yaml")
    aggregate = load_yaml("#{dir}/aggregate/kustomization.yaml") || {}
    check(aggregate["resources"].to_a.sort == %w[../instance ../operator], "#{dir}/aggregate must combine ../operator and ../instance")
    changes = aggregate.keys - %w[apiVersion kind resources]
    check(changes.empty? && aggregate["kind"] == "Kustomization", "#{dir}/aggregate only combines the two sources. Move #{(changes.empty? ? ["kind"] : changes).join(", ")} to operator/ or instance/")
    check(Dir["#{dir}/aggregate/*"].size == 1, "#{dir}/aggregate holds more than its kustomization.yaml")
  end
  # A resource that no source builds never reaches the cluster, so nobody would miss it there. Test data and other files without a resource may stay.
  files = Dir["#{dir}/**/*.{yaml,yml,json}"] - Dir["#{dir}/**/kustomization.y{a,}ml"]
  files.reject { |f| f.start_with?("#{dir}/tests/") || seen.include?(File.dirname(f)) }.each do |file|
    check(kinds(file).empty?, "#{file} holds a resource that no stage deploys")
  end
  files.select { |f| f.start_with?("#{dir}/instance/", "#{dir}/overlays/") }.each do |file|
    check(kinds(file).none? { |k| k.start_with?("operators.coreos.com/") }, "#{file} installs an Operator. It belongs in #{dir}/operator")
  end
  # An Operator needs its Subscription and, outside the namespace that OpenShift prepares for Operators, its own Namespace and OperatorGroup.
  next unless File.directory?("#{dir}/operator")
  installed = files.select { |f| f.start_with?("#{dir}/operator/") }.flat_map do |file|
    foreign = kinds(file) - INSTALLS
    check(foreign.empty?, "#{file} configures a product with #{foreign.map { |k| k.split("/").last }.join(", ")}. It belongs in #{dir}/instance")
    load_documents(file).select { |r| r.is_a?(Hash) }
  end
  subscriptions = installed.select { |r| r["kind"] == "Subscription" && r.dig("spec", "startingCSV") }
  check(!subscriptions.empty?, "#{dir}/operator installs no Operator, because it has no Subscription")
  (subscriptions.map { |r| r.dig("metadata", "namespace") }.uniq - ["openshift-operators"]).each do |namespace|
    check(installed.any? { |r| r["kind"] == "Namespace" && r.dig("metadata", "name") == namespace } &&
          installed.any? { |r| r["kind"] == "OperatorGroup" && r.dig("metadata", "namespace") == namespace }, "#{dir}/operator needs the Namespace #{namespace} and an OperatorGroup in it")
  end
end

# ---- Rendered resources ----
rendered_components = render_all(components.values.flat_map { |c| c[:paths] }.select { |path| File.file?("#{path}/kustomization.yaml") })
owners = {}
changes = []
# Bootstrap owns its resources before any component exists.
render_all(%w[deployment/bootstrap/operator deployment/bootstrap/instance]).values.flatten.each do |resource|
  owners[[group(resource), resource["kind"], resource["metadata"]["namespace"], resource["metadata"]["name"]]] = "the bootstrap"
end
bootstrapped = owners.size
components.each do |id, c|
  dir, path = c[:dir], c[:paths][0]
  if id.start_with?("platform-") || dir.start_with?("#{PLATFORM}/")
    check(architecture.include?("| `#{id}` | `#{path.delete_prefix("#{PLATFORM}/")}` |"), "#{id} in #{path} does not match the inventory in ARCHITECTURE.md")
  end
  present = c[:paths].select { |at| check(File.file?("#{at}/kustomization.yaml"), "#{at}/kustomization.yaml is missing, and #{id} needs it") && rendered_components[at] }
  present.each do |at|
    built = []
    inspect_kustomization(at, dir, built)
    check_composition(built, rendered_components[at])
  end
  # A later configuration changes and adds. It never leaves out what an earlier stage deployed.
  c[:paths].zip(c[:stages]).each_cons(2) do |(earlier, _), (later, stage)|
    old, new = rendered_components.values_at(earlier, later)
    next unless old && new
    key = ->(r) { [group(r), r["kind"], r["metadata"]["namespace"], r["metadata"]["name"]] }
    after = new.map { |r| [key.call(r), r] }.to_h
    old.each do |r|
      next unless check(after.key?(key.call(r)), "#{stage} no longer delivers #{label(r)} of #{id}. Removing a resource is a lifecycle operation of its own")
      found = differences(r, after[key.call(r)])
      changes << "#{File.basename(stage)} changes #{label(r)} of #{id}: #{found.join(", ")}" unless found.empty?
    end
    additions = new.reject { |r| old.any? { |o| key.call(o) == key.call(r) } }
    changes << "#{File.basename(stage)} adds to #{id}: #{additions.map { |r| label(r) }.join(", ")}" unless additions.empty?
  end
  # Every configuration counts for the checks below, because each is deployed in its stage.
  rendered = present.flat_map { |at| rendered_components[at] }
  next if rendered.empty?

  # The build itself says which APIs it declares, so only this list notices an API that a later build no longer brings.
  rendered.each do |r|
    named = r["metadata"]["annotations"].to_h["rhai-demo/required-apis"]
    next unless named || r["kind"] == "Subscription"
    check(named.to_s.split.any? && named.to_s.split.all? { |api| api.match?(/\A[a-z0-9]+(\.[a-z0-9-]+)+\z/) }, "#{label(r)} in #{id} must name the APIs that the platform requires, as <plural>.<group>, in the annotation rhai-demo/required-apis")
  end
  rendered.each do |r|
    group = group(r)
    kind, name, namespace = r["kind"], r["metadata"]["name"], r["metadata"]["namespace"]
    label = label(r)
    check(group != "argoproj.io", "#{path} renders #{label}. A component never delivers Applications")
    owner = owners[[group, kind, namespace, name]] ||= id
    check(owner == id, "#{label} belongs to both #{owner} and #{id}")
    check(id == SHARED_OWNER || !"#{group}/#{kind}".match?(SHARED), "#{label} is shared configuration of OpenShift AI, which only #{SHARED_OWNER} owns. Add a feature there instead of delivering it with #{id}")
    r["metadata"]["annotations"].to_h.select { |key, _| key.start_with?("argocd.argoproj.io/") }.each do |key, value|
      check(key == "argocd.argoproj.io/sync-wave" || (key == "argocd.argoproj.io/sync-options" && (value.split(",") - SYNC_OPTIONS).empty?),
            "#{label} in #{id} sets #{key} to #{value}. Only sync waves and #{SYNC_OPTIONS.join(", ")} are allowed")
    end
    # A workload in the cluster could change the shared configuration as well.
    writes = kind.match?(/\A(Cluster)?Role\z/) && r["rules"].to_a.any? do |rule|
      (rule["verbs"].to_a - %w[get list watch]).any? && rule["apiGroups"].to_a.product(rule["resources"].to_a).any? { |g, type| g == "*" || "#{g}/".match?(SHARED) || (g == "opendatahub.io" && %w[* odhdashboardconfigs].include?(type)) }
    end
    check(!writes, "#{label} in #{id} may change shared configuration of OpenShift AI. Declare the change in #{SHARED_OWNER}")
    if namespace
      # With a namespace, the same cluster-scoped resource would look like two.
      check(!cluster_kinds.include?([group, kind]), "#{label} in #{id} is cluster-scoped, so it needs no namespace")
      check(!%w[openshift-gitops openshift-gitops-operator].include?(namespace), "#{id} must not manage #{label}")
    else
      check(cluster_kinds.include?([group, kind]), "#{label} in #{id} needs a namespace, or its kind in deployment/bootstrap/instance/app-project.yaml")
    end
    plural = plural(kind)
    check(OPERATOR_ROLE.include?(group) || (group == "" && CORE_ROLE.include?(plural)) || added.include?([group, plural]),
          "Argo CD may not write #{label} for #{id}. Add #{plural} to deployment/bootstrap/instance/controller-role.yaml")
    next unless kind == "Subscription" && group == "operators.coreos.com"
    spec = r["spec"]
    target = products[PRODUCTS[spec["name"]]]
    next unless check(target && target["version"] && target["channel"], "#{spec["name"]} in #{id} has no approved target in versions.yaml")
    check(spec["channel"] == target["channel"] && spec["installPlanApproval"] == "Manual" && name == spec["name"] &&
          spec["startingCSV"].to_s.match?(/\A#{Regexp.escape(BUILDS.fetch(spec["name"], spec["name"]))}\.v?#{Regexp.escape(target["version"])}\.\d/),
          "The Subscription for #{spec["name"]} must use the target in versions.yaml, Manual approval and a pinned build")
  end
end

# ---- Automation. A component is declarative, and the few steps that it needs beside its manifests live under deployment/. ----
Dir["{gitops,demos/*/gitops,deployment/bootstrap}/**/*"].select { |f| File.file?(f) && (f.end_with?(".sh", ".py", ".rb") || File.executable?(f) || File.read(f, 2) == "#!") }.sort.each do |file|
  check(false, "#{file} is a script. Declare what it does, or show that this is impossible and add a step under deployment/. See deployment/README.md")
end
STEP = /\A(preflight|configure|validate|test)_(\w+)\z/
names = components.keys.to_h { |id| [id.tr("-", "_"), id] }
types = owners.each_with_object(Hash.new { |hash, type| hash[type] = [] }) { |((api, kind, _, _), id), all| all["#{plural(kind)}.#{api}"] << id }
defined = Hash.new { |hash, step| hash[step] = [] }
Dir["deployment/{tests/functional,commands,lib}/**/*.sh"].sort.each do |file|
  check(system("bash", "-n", file, err: File::NULL), "#{file} has a syntax error")
  text = File.read(file)
  steps = file.match?(%r{\Adeployment/lib/[^/]+/})
  serves = steps || file.start_with?("deployment/tests/functional/")
  # The text of each function at the left margin, and of everything between them. A step belongs to the component in its name.
  text.split(/^(?=\w+\(\) \{)/).each do |part|
    step, kind, key = part[/\A(\w+)\(\) \{/, 1].to_s.match(STEP).to_a
    id = names[key]
    if serves && step && step != "test_bootstrap"
      defined[step] << file
      check(kind == "test" ? file == "deployment/tests/functional/#{id}.sh" : steps, "#{file} is not the place for #{step}")
      if check(id, "#{file} defines #{step}, but no stage deploys that component, so it never runs")
        dir = components[id][:dir]
        check(kind == "test" || file.start_with?("deployment/lib/#{short(components[id][:stage][0])}/"), "#{file} serves another module than #{id}")
        # Normally a component needs no step, so its guide explains each one.
        check(File.file?("#{dir}/README.md") && File.read("#{dir}/README.md").include?("/#{file})"), "#{dir}/README.md does not explain #{step} in #{file}. Say why native and shared checks or declarative settings are not enough, or remove it")
      end
    end
    check(!serves || !part.match?(/\b(render|desired)\b.*(gitops\/|manifests|\$root)/), "#{file} renders a fixed directory. Use desired <component ID>, which follows the stages")
    # What Git delivers is changed in Git, by the component that owns it. "oc patch <plural>.<group>": a core type such as service has no group, and its names are only known at run time.
    part.scan(/\boc\b[^\n|]*?\b(patch|annotate|label|scale|edit|replace|delete|set \w+)\s+([a-z]+)((?:\.[a-z0-9-]+)+)/) do |_, type, api|
      target = "#{type}#{api}"
      check(!"#{api.delete_prefix(".")}/".match?(SHARED) && target != "odhdashboardconfigs.opendatahub.io", "#{file} changes #{target} on the cluster. Declare the change in #{SHARED_OWNER}")
      next if id.nil? || kind == "test" || types[target].empty? || types[target].include?(id)
      check(false, "#{file} changes #{target} for #{id} on the cluster, which #{types[target].uniq.join(" and ")} delivers from Git. Declare the change there")
    end
  end
end
defined.each { |step, files| check(files.size == 1, "#{step} is defined more than once: #{files.join(", ")}") }
abort $problems.uniq.join("\n") unless $problems.empty?
puts "Checked #{components.size} components in #{modules.values.sum(&:size)} stages, and #{owners.size - bootstrapped} resources with one owner each."
puts changes
RUBY
