#!/usr/bin/env bash
# Read-only offline checks, including the preflight, bootstrap and component regression suites. The tests use disposable Git repositories and a fake oc.
# Usage: bash .agents/tools/check-harness.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

failed=
# run <name> <command>...: name a failed check and continue with the independent ones.
run() {
    local name=$1
    shift
    "$@" || { echo "FAILED: $name" >&2; failed=true; }
}

for file in deploy.sh validate.sh deployment/scripts/*.sh gitops/bootstrap/*.sh gitops/bootstrap/tests/*.sh .agents/tools/*.sh; do
    run "Bash syntax in $file" bash -n "$file"
done
run "Shared skills link" test "$(readlink .claude/skills)" = ../.agents/skills
# Read project files as UTF-8 whatever the caller's locale is.
run "Project structure, links and wiring" ruby -E UTF-8 -ryaml -rjson <<'RUBY'
def check(condition, message)
  abort message unless condition
end

rules = File.read("AGENTS.md")
project = File.read("PROJECT.md")
catalog = YAML.safe_load(File.read("versions.yaml"))
products = catalog["products"] if catalog.is_a?(Hash)
check(products.is_a?(Hash) && !products.empty?, "Missing products in versions.yaml")
products.each do |name, entry|
  check(entry.is_a?(Hash) && entry.key?("version") && (entry.keys - %w[version channel]).empty?,
        "Check version and optional channel for #{name} in versions.yaml")
  entry.each do |key, value|
    check(value.nil? || (value.is_a?(String) && !value.strip.empty?),
          "Use a quoted string or null for #{name}.#{key} in versions.yaml")
  end
end

skills = Dir[".agents/skills/*/"]
check(!skills.empty?, "No shared skills")
skills.each do |dir|
  name = File.basename(dir)
  path = dir + "SKILL.md"
  text = File.read(path)
  header = text[/\A---\n(.*?)\n---\n/m, 1]
  check(header, "Missing frontmatter in #{path}")
  fields = YAML.safe_load(header)
  check(name.match?(/\A[a-z0-9]+(-[a-z0-9]+)*\z/) && name.size <= 64 && fields["name"] == name, "Bad name in #{path}")
  check(fields["description"].to_s.strip.size.between?(1, 300), "Check description in #{path}")
  check(text.lines.size <= 150, "Review length of #{path}")
  check(rules.include?("(#{path})"), "Register #{name} in AGENTS.md")
end

records = Dir["docs/decisions/*.md"]
ids = records.map { |p| File.basename(p)[/\A\d{4}(?=-)/] }
check(!ids.include?(nil) && ids.uniq.size == ids.size, "Invalid or duplicate decision numbers")
linked = project.scan(%r{\((docs/decisions/[^)]+\.md)\)}).flatten
check(!linked.empty? && (linked - records).empty?, "Missing decision")
records.each do |path|
  body = File.read(path)
  %w[Context Decision Consequences].each do |section|
    check(body.lines.map(&:strip).include?("## #{section}"), "#{path} missing #{section}")
  end
  check(body.include?("**Status**"), "#{path} missing status")
end
%w[README.md BACKLOG.md CONTRIBUTING.md AGENTS.md .agents/README.md gitops/AGENTS.md deployment/scripts/AGENTS.md
   gitops/01-enterprise-ai-platform/ARCHITECTURE.md].each do |path|
  check(File.file?(path), "Missing #{path}")
end
Dir["gitops/[0-9][0-9]-*/"].each do |dir|
  check(File.file?(dir + "README.md"), "Missing #{dir}README.md")
end
files = Dir["*.md", "{gitops,deployment,demos,docs}/**/*.md", ".agents/README.md", ".agents/skills/*/SKILL.md"]
files.each do |path|
  File.read(path).scan(/\]\(([^)#\s]+)(?:#[^)]*)?\)/).flatten.each do |link|
    next if link.match?(%r{\Ahttps?://})
    check(File.exist?(File.expand_path(link, File.dirname(path))), "#{path} missing link #{link}")
  end
end

guard = ".agents/hooks/guard-openshift-command.py"
check(File.file?(guard), "Missing shared command guard")
%w[.codex/hooks.json .claude/settings.json].each do |file|
  groups = JSON.parse(File.read(file)).fetch("hooks").fetch("PreToolUse")
  wired = groups.any? do |g|
    g["matcher"] == "Bash" && g.fetch("hooks").any? { |h| h["type"] == "command" && h["command"].to_s.include?(guard) }
  end
  check(wired, "Missing guard in #{file}")
end
servers = %w[.mcp.json .cursor/mcp.json].map do |file|
  JSON.parse(File.read(file)).fetch("mcpServers").fetch("red-hat-documentation").fetch("url")
end
check(servers.uniq == ["https://docs-mcp.api.redhat.com/mcp"], "Check Red Hat documentation server wiring")
puts "Checked #{skills.size} skills, #{records.size} decision records, #{products.size} product targets, local links and shared wiring."
RUBY

# Also checks the Bash syntax of each component’s own scripts.
run "Component contract" ./deployment/scripts/validate-components.sh
run "Cluster guard and governance tests" python3 -B .agents/tools/test-harness.py
# These suites are independent, so they run at the same time.
bash deployment/scripts/test-preflight.sh &
preflight=$!
bash gitops/bootstrap/tests/test-bootstrap.sh &
bootstrap=$!
bash deployment/scripts/test-components.sh &
components=$!
run "Preflight regression tests" wait "$preflight"
run "Bootstrap regression tests" wait "$bootstrap"
run "Component regression tests" wait "$components"
[[ -z $failed ]]
