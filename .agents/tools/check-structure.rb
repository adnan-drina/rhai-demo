# Check the repository layout, decision records, skills, version catalog, local links and tool wiring. Read-only and offline.
# Usage: ruby -E UTF-8 .agents/tools/check-structure.rb   Normally called by check-harness.sh.
require "json"
require "yaml"

$problems = []
def check(condition, message)
  $problems << message unless condition
  condition
end

files = IO.popen(%w[git ls-files -z --cached --others --exclude-standard], &:read).split("\0").uniq.select { |p| File.exist?(p) || File.symlink?(p) }
abort "Run this check inside the Git checkout" if files.empty?

# ---- Layout, ADR 0020. A new root entry needs the project owner’s approval. ----
ROOT_ENTRIES = %w[gitops deployment demos docs .agents .claude .codex .cursor
                  .gitignore .mcp.json AGENTS.md BACKLOG.md CONTRIBUTING.md PROJECT.md README.md env.example versions.yaml].freeze
(files.map { |p| p[%r{\A[^/]+}] }.uniq - ROOT_ENTRIES).each do |entry|
  check(false, "#{entry} is not an approved root entry. Place it under gitops/, deployment/, demos/ or docs/")
end
files.grep(%r{\Agitops/}).each do |path|
  check(path.match?(%r{\Agitops/(\d\d-[^/]+/|bootstrap/|README\.md\z|AGENTS\.md\z)}), "#{path} is outside bootstrap and the numbered modules. Everything that a component needs belongs in its own directory")
end
files.select { |p| File.file?(p) }.each do |path|
  old = File.read(path).scrub[%r{gitops/(applications|demos)\b}]
  check(!old, "#{path} still refers to #{old}/, which no longer exists. See ADR 0020")
end
files.grep(/\.sh\z/).each do |path|
  dir = File.dirname(path).delete_suffix("/tests")
  shared = path.start_with?("deployment/scripts/", "gitops/bootstrap/", ".agents/") || path.match?(%r{\Ademos/(?![^/]+/gitops/)})
  check(shared || File.file?("#{dir}/component.yaml"), "#{path} belongs in deployment/scripts/ or beside the component.yaml that it serves")
end
files.select { |p| File.basename(p) == ".gitkeep" }.each do |path|
  dir = File.dirname(path) + "/"
  check(files.none? { |p| p != path && p.start_with?(dir) }, "#{path} is obsolete, because the directory has other files")
end

# ---- Decision records, ADR 0007. PROJECT.md is the only index. ----
project = File.read("PROJECT.md")
section = project[/^## Current decisions\n(.*?)(?=^## |\z)/m, 1].to_s
current, retired = section.split(/^\*\*Retired records\*\*/, 2).map(&:to_s)
check(retired, "PROJECT.md has no list of retired records")
entry = %r{\[([^\]]+)\]\((docs/decisions/[^)#]+)\)}
withdrawn = retired.to_s.scan(/^- (\d{4})\b/).flatten
numbers = withdrawn.dup
[["Current decisions", current, "docs/decisions", "Accepted"],
 ["Retired records", retired.to_s, "docs/decisions/retired", "Retired"]].each do |title, text, dir, status|
  index = text.scan(entry)
  records = files.select { |p| File.dirname(p) == dir }
  records.each do |path|
    listed = index.select { |_, target| target == path }
    check(listed.size == 1, "#{path} appears #{listed.size} times under #{title} in PROJECT.md, expected once")
    number = File.basename(path)[/\A(\d{4})-[a-z0-9-]+\.md\z/, 1]
    next unless check(number, "#{path} needs a name such as 0001-short-title.md")
    numbers << number
    body = File.read(path)
    heading = body[/\A# (.+)$/, 1]
    check(heading.to_s.start_with?("#{number} · "), "#{path} has a heading with another number")
    check(listed.all? { |label, _| label == heading }, "#{path} has another title in PROJECT.md")
    check(body[/^\*\*Status\*\* — (\w+)/, 1] == status, "#{path} needs the status #{status} in this directory")
    %w[Context Decision Consequences].each { |name| check(body.match?(/^## #{name}$/), "#{path} has no #{name} section") }
  end
  (index.map(&:last).uniq - records).each { |path| check(false, "PROJECT.md lists #{path} under #{title}, but it is not there") }
end
files.select { |p| p.start_with?("docs/decisions/") && !%w[docs/decisions docs/decisions/retired].include?(File.dirname(p)) }
     .each { |path| check(false, "#{path} is outside the active and retired records") }
numbers.group_by(&:itself).each { |number, uses| check(uses.size == 1, "Decision number #{number} is used #{uses.size} times") }
following = numbers.max.to_s.succ
check(retired.to_s[/next available number is (\d{4})/, 1] == following, "PROJECT.md must name #{following} as the next available number, or a reserved number is missing")
("0001"..numbers.max.to_s).each { |number| check(numbers.include?(number), "Decision number #{number} is missing. Retired and withdrawn numbers stay in PROJECT.md") }

# ---- Version catalog ----
catalog = YAML.safe_load(File.read("versions.yaml"))
products = catalog.is_a?(Hash) && catalog["products"].is_a?(Hash) ? catalog["products"] : {}
check(!products.empty?, "Missing products in versions.yaml")
products.each do |name, product|
  next unless check(product.is_a?(Hash) && product.key?("version") && (product.keys - %w[version channel]).empty?,
                    "Check version and optional channel for #{name} in versions.yaml")
  product.each do |key, value|
    check(value.nil? || (value.is_a?(String) && !value.strip.empty?), "Use a quoted string or null for #{name}.#{key} in versions.yaml")
  end
end

# ---- Skills ----
rules = File.read("AGENTS.md")
skills = Dir[".agents/skills/*/"].sort
check(!skills.empty?, "No shared skills")
skills.each do |dir|
  name = File.basename(dir)
  path = dir + "SKILL.md"
  next unless check(File.file?(path), "Missing #{path}")
  text = File.read(path)
  header = text[/\A---\n(.*?)\n---\n/m, 1]
  next unless check(header, "Missing frontmatter in #{path}")
  fields = YAML.safe_load(header)
  check(name.match?(/\A[a-z0-9]+(-[a-z0-9]+)*\z/) && name.size <= 64 && fields["name"] == name, "Bad name in #{path}")
  check(fields["description"].to_s.strip.size.between?(1, 300), "Check description in #{path}")
  check(text.lines.size <= 150, "Review length of #{path}")
  check(rules.include?("(#{path})"), "Register #{name} in AGENTS.md")
end

# ---- Required guides and local links ----
%w[README.md BACKLOG.md CONTRIBUTING.md AGENTS.md .agents/README.md gitops/AGENTS.md deployment/scripts/AGENTS.md
   gitops/01-enterprise-ai-platform/ARCHITECTURE.md].each { |path| check(File.file?(path), "Missing #{path}") }
Dir["gitops/[0-9][0-9]-*/"].sort.each { |dir| check(File.file?(dir + "README.md"), "Missing #{dir}README.md") }
files.grep(/\.md\z/).each do |path|
  File.read(path).scan(/\]\(([^)#\s]+)(?:#[^)]*)?\)/).flatten.each do |link|
    next if link.match?(%r{\Ahttps?://})
    check(File.exist?(File.expand_path(link, File.dirname(path))), "#{path} has a broken link: #{link}")
  end
end

# ---- Tool wiring ----
guard = ".agents/hooks/guard-openshift-command.py"
check(File.file?(guard), "Missing shared command guard")
check(File.symlink?(".claude/skills") && File.readlink(".claude/skills") == "../.agents/skills", "Check the shared skills link .claude/skills")
%w[.codex/hooks.json .claude/settings.json].each do |file|
  next unless check(File.file?(file), "Missing #{file}")
  groups = JSON.parse(File.read(file)).fetch("hooks").fetch("PreToolUse")
  wired = groups.any? do |g|
    g["matcher"] == "Bash" && g.fetch("hooks").any? { |h| h["type"] == "command" && h["command"].to_s.include?(guard) }
  end
  check(wired, "Missing guard in #{file}")
end
%w[.mcp.json .cursor/mcp.json].each do |file|
  next unless check(File.file?(file), "Missing #{file}")
  url = JSON.parse(File.read(file)).dig("mcpServers", "red-hat-documentation", "url")
  check(url == "https://docs-mcp.api.redhat.com/mcp", "Check the Red Hat documentation server in #{file}")
end

abort $problems.join("\n") unless $problems.empty?
puts "Checked #{numbers.size - withdrawn.size} decision records, #{skills.size} skills, #{products.size} product targets, the layout, local links and wiring."
