#!/usr/bin/env bash
# Render the stages and components in Git with Kustomize and check the rules of ADR 0012 that neither Kustomize nor Argo CD enforces. Read-only and
# without a cluster. check-harness.sh and every deployment run it.
# Exit codes: 0 valid, 1 not valid.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

ruby -E UTF-8 -ryaml -ropen3 - <<'RUBY'
# ADR 0013: the shared configuration of OpenShift AI has one owner. A new capability becomes a feature of that component.
SHARED_OWNER = "platform-rhoai-core"
SHARED = %w[DataScienceCluster DSCInitialization OdhDashboardConfig Monitoring].freeze
# ADR 0012: only this demonstration may keep a change that somebody made in the cluster, until the next synchronization. There an assistant corrects an application.
KEEPS_CHANGES = "demos/ai-ops/"

$problems = []
def check(condition, message)
  $problems << message unless condition
  condition
end
# The resources of each directory, as Kustomize renders them. Eight at a time.
def render(paths)
  paths.uniq.each_slice(8).flat_map { |some| some.map { |path| Thread.new { [path, *Open3.capture3("oc", "kustomize", path)] } }.map(&:value) }
       .map { |path, out, error, status| [path, check(status.success?, "#{path} does not render. #{error.lines.first}") ? YAML.load_stream(out).compact : []] }.to_h
end

# ---- Stages. Each one includes the earlier ones and adds or reconfigures a component. No ApplicationSet may delete anything. ----
stages = Dir["{gitops/platform,gitops/solutions/*,demos/*/gitops}/argocd/overlays/*"].sort
sets = render(stages)
paths = Hash.new { |all, id| all[id] = [] }
homes = {}
stages.group_by { |stage| File.dirname(stage) }.each do |home, module_stages|
  before = {}
  module_stages.each do |stage|
    set = sets[stage][0] or next
    spec = set["spec"]
    check(spec["syncPolicy"] == { "applicationsSync" => "create-update", "preserveResourcesOnDeletion" => true } &&
          spec.dig("template", "spec", "syncPolicy", "automated").then { |sync| sync["prune"] == false && (sync["selfHeal"] == true || stage.start_with?(KEEPS_CHANGES)) } &&
          spec.dig("template", "spec", "project") == "rhai-demo", "#{stage} must use the project rhai-demo, restore what Git says and never delete or prune")
    elements = spec["generators"].flat_map { |generator| generator["list"]["elements"] }
    names = elements.map { |element| element["name"] }
    selected = elements.map { |element| element.values_at("name", "path") }.to_h
    check((before.keys - names).empty? && names.uniq == names && selected != before, "#{stage} must keep every earlier component, name each once and add one or change the path of one")
    selected.each do |name, path|
      paths[name] |= [path]
      check((homes[name] ||= home) == home, "#{name} is a component of both #{homes[name]} and #{home}. Its Application and --component need one")
    end
    before = selected
  end
end

# ---- Components ----
rendered = render(paths.values.flatten + %w[deployment/bootstrap/operator deployment/bootstrap/instance])
owners = {}
{ "the bootstrap" => %w[deployment/bootstrap/operator deployment/bootstrap/instance] }.merge(paths).each do |id, directories|
  directories.flat_map { |path| rendered[path] }.each do |r|
    meta = r["metadata"]
    label = "#{r["kind"]} #{meta.values_at("namespace", "name").compact.join("/")}"
    owner = owners[[r["apiVersion"].split("/")[-2], r["kind"], meta["namespace"], meta["name"]]] ||= id
    check(owner == id, "#{label} belongs to both #{owner} and #{id}")
    next if id == "the bootstrap"

    check(id == SHARED_OWNER || !SHARED.include?(r["kind"]), "#{label} is shared configuration of OpenShift AI, which only #{SHARED_OWNER} owns")
    check(!r["apiVersion"].start_with?("argoproj.io/"), "#{id} renders #{label}. A stage registers Applications, a component never does")
    check(meta["annotations"].to_h.keys.none? { |key| key.match?(%r{\Aargocd\.argoproj\.io/(hook|compare-options|ignore)}) }, "#{label} uses a hook or hides differences")
    next unless r["kind"] == "Subscription" && r["apiVersion"].start_with?("operators.coreos.com/")

    spec = r["spec"]
    check(spec["installPlanApproval"] == "Manual" && !spec["channel"].to_s.empty? && spec["startingCSV"].to_s.match?(/\.v?\d+\.\d+\.\d+/),
          "The Subscription for #{spec["name"]} must name its channel, pin an exact build in startingCSV and use Manual approval")
  end
end
Dir["{gitops,demos/*/gitops,deployment/bootstrap}/**/*"].select { |file| File.file?(file) && (file.end_with?(".sh", ".py", ".rb") || File.executable?(file)) }.each do |file|
  check(false, "#{file} is a script. Declare what it does, or add a step under deployment/. See deployment/README.md")
end
abort $problems.uniq.join("\n") unless $problems.empty?
puts "Checked #{paths.size} components in #{stages.size} stages, bootstrap included: #{owners.size} resources with one owner each."
RUBY
