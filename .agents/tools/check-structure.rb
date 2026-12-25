# Check the approved layout, the index of decision records, skills, local links and the wiring of the command guard. Read-only.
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

# ---- Decision records, ADR 0007. PROJECT.md is the only index. People keep their form and numbering. ----
project = File.read("PROJECT.md")
records = files.grep(%r{\Adocs/decisions/.+\.md\z})
records.each { |path| check(project.include?("(#{path})"), "PROJECT.md does not list #{path}") }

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
  check(fields["name"] == name && !fields["description"].to_s.strip.empty?, "#{path} needs the name of its directory and a description, because tools find it by them")
  check(rules.include?("(#{path})"), "Register #{name} in AGENTS.md")
end

# ---- Local links, which also find a guide that is gone ----
# A move must not take the architecture out of its protection, ADR 0013.
files.grep(%r{/ARCHITECTURE\.md\z}).each { |path| check(File.read(".agents/tools/check-governance.py").include?("\"#{path}\""), "#{path} is not protected. Name it in .agents/tools/check-governance.py") }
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

abort $problems.join("\n") unless $problems.empty?
puts "Checked #{records.size} decision records, #{skills.size} skills, the layout, local links and the command guard."
