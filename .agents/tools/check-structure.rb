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
# Model inference is part of the Platform, so it is no solution of its own. A new solution needs the owner’s approval too, under ADR 0021.
SOLUTIONS = %w[ai-agents ai-appdev ai-data ai-ops].freeze
files.grep(%r{\Agitops/}).each do |path|
  check(path.match?(%r{\Agitops/(platform/|solutions/(#{SOLUTIONS.join("|")})/|README\.md\z)}), "#{path} is outside the Platform and the approved solutions. Use gitops/platform/ or gitops/solutions/<solution>/")
end
# Agent instructions, ADR 0010. The root AGENTS.md is the only file, and tool directories hold wiring. check-governance.py protects the same names.
WIRING = %w[AGENTS.md .claude/settings.json .claude/skills .codex/hooks.json .cursor/mcp.json].freeze
(files.grep(%r{(\A|/)((AGENTS|CLAUDE)(\.[^/]+)?\.md|\.cursorrules|\.(claude|codex|cursor)/.+)\z}i) - WIRING).each do |path|
  check(false, "#{path} would add agent instructions or tool settings. Use the root AGENTS.md, a README or a skill. Another file needs owner approval under ADR 0010")
end
files.select { |p| File.file?(p) }.each do |path|
  old = File.read(path).scrub[%r{gitops/(applications|demos)\b}]
  check(!old, "#{path} still refers to #{old}/, which no longer exists. See ADR 0020")
end
# Paths and files that ADR 0012 and 0020 retired. The regression tests recreate some of them, and the rehearsal runs before the move. The deployment guide names them only in its migration section.
RETIRED = %r{gitops/platform/(?:infrastructure|governance|observability|model-services|inference-services|model-lifecycle)\b|\b0[1-5]-(?:enterprise-ai-platform|ai-development-platform|enterprise-data|agentic-ai|ai-ops)\b|gitops/bootstrap\b|\bcomponent\.yaml|application-template\.yaml|deployment/(?:profiles|scripts|modules)\b}
files.select { |p| File.file?(p) && !p.start_with?("docs/decisions/retired/") && !p.match?(%r{\Adeployment/tests/(regression|rehearsal)/|/test-[^/]+\z|\A\.agents/hooks/}) }.each do |path|
  text = File.read(path).scrub
  text = text.sub(/^### Migrate from the earlier layout\n.*?(?=^\#{2,3} |\z)/m, "") if path == "deployment/README.md"
  old = text[RETIRED]
  old ||= text[%r{(?<!smoke-test/)\bapplication\.yaml|(?<![\w/])manifests/}] if path.end_with?(".md")
  check(!old || %w[structure.rb governance.py].any? { |name| path == ".agents/tools/check-#{name}" }, "#{path} still refers to #{old}, which ADR 0012 or 0020 retired")
end
# ---- Automation, ADR 0009 and 0020. gitops/ holds manifests and guides, and deployment/deploy.sh is the only command. ----
files.grep(/\.sh\z/).each do |path|
  home = path.match?(%r{\Adeployment/(deploy\.sh|lib/([^/]+/)?[^/]+|commands/[^/]+|tests/(functional|regression)/[^/]+)\z}) ||
         path.start_with?(".agents/") || path.match?(%r{\Ademos/(?![^/]+/gitops/)})
  check(home, "#{path} is not in a place for automation. Use lib/, commands/ or tests/ in deployment/. See deployment/README.md")
end
files.select { |p| p.start_with?("deployment/") && File.file?(p) && File.executable?(p) && p != "deployment/deploy.sh" }.each do |path|
  check(false, "#{path} is executable, but deployment/deploy.sh is the only command")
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
%w[README.md BACKLOG.md CONTRIBUTING.md AGENTS.md PROJECT.md .agents/README.md gitops/README.md deployment/README.md demos/README.md
   gitops/platform/ARCHITECTURE.md gitops/platform/README.md deployment/bootstrap/README.md].each { |path| check(File.file?(path), "Missing #{path}") }
SOLUTIONS.each { |name| check(File.file?("gitops/solutions/#{name}/README.md"), "Missing gitops/solutions/#{name}/README.md") }
# A move must not take the architecture out of its protection, ADR 0013.
files.grep(%r{/ARCHITECTURE\.md\z}).each { |path| check(File.read(".agents/tools/check-governance.py").include?("\"#{path}\""), "#{path} is not protected. Name it in .agents/tools/check-governance.py") }
# Tools load no README by themselves, so the root instructions must name the guide for each kind of work.
%w[PROJECT.md CONTRIBUTING.md gitops/README.md gitops/platform/ARCHITECTURE.md deployment/README.md demos/README.md].each do |guide|
  check(rules.match?(/\(#{Regexp.escape(guide)}[#)]/), "AGENTS.md does not say when to read #{guide}")
end
headings = Hash.new do |known, path|
  titles = File.read(path).gsub(/^```.*?^```/m, "").scan(/^#+ (.+)$/).flatten
  known[path] = titles.map { |t| t.gsub(/\[([^\]]*)\]\([^)]*\)/, '\1').downcase.gsub(/[^\p{L}\p{N} _-]/, "").strip.tr(" ", "-") }
end
files.grep(/\.md\z/).each do |path|
  File.read(path).scan(/\]\(([^)#\s]*)(?:#([^)\s]*))?\)/).each do |link, anchor|
    next if link.match?(%r{\Ahttps?://})
    target = link.empty? ? path : File.expand_path(link, File.dirname(path))
    next unless check(File.exist?(target), "#{path} has a broken link: #{link}")
    check(headings[target].include?(anchor), "#{path} links to a missing section: #{link}##{anchor}") if anchor && target.end_with?(".md")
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
