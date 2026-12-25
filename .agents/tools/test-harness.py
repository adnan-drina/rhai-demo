"""Offline regression tests. Never use operator credentials, the actual index or its hook."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
GUARD = ".agents/hooks/guard-openshift-command.py"
CHECK = ".agents/tools/check-governance.py"
STRUCTURE = ".agents/tools/check-structure.rb"
HARNESS = ".agents/tools/check-harness.sh"
REVIEW = 3  # The governance checker’s code for an outstanding review.
ARCH = "gitops/platform/ARCHITECTURE.md"
RETIRED = [f"gitops/{name}/" for name in ("applications", "demos")]  # ADR 0020


class Harness(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.env = {"PATH": str(self.root) + os.pathsep + os.environ["PATH"],
                    "HOME": tmp.name, "GIT_CONFIG_NOSYSTEM": "1"}
        for path in (GUARD, CHECK, ARCH, "versions.yaml", "deployment/lib/guard.sh", "AGENTS.md", "PROJECT.md", ".gitignore"):
            (self.root / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / path, self.root / path)
        self.invoke("git", "init", "-q")
        self.invoke("git", "symbolic-ref", "HEAD", "refs/heads/main")
        oc = self.root / "oc"
        oc.write_text("#!/bin/sh\ncase \"$*\" in\n"
                      "*--show-server) echo https://api.demo.invalid:6443 ;;\n"
                      "*whoami) echo demo-user ;;\n*) exit 1 ;;\nesac\n")
        oc.chmod(0o755)

    def invoke(self, *args, data="", code=0):
        proc = subprocess.run(args, cwd=self.root, env=self.env, input=data,
                              capture_output=True, text=True, timeout=15)
        self.assertEqual(proc.returncode, code, (args, proc.stderr))
        return proc.stderr

    def guard(self, cmd, code=0):
        payload = json.dumps({"tool_input": {"command": cmd}})
        return self.invoke(sys.executable, GUARD, data=payload, code=code)

    def test_target(self):
        self.guard("oc kustomize gitops/platform/components/example/operator")
        self.guard("cat <<'DOC'\noc get pods\nDOC")
        self.guard("oc apply -f example.yaml", 2)
        for cmd in ("./deployment/deploy.sh status", "./deployment/deploy.sh", "bash deployment/commands/apply.sh x", "./deployment/scripts/deploy.sh"):
            self.guard(cmd, 2)
        for cmd in ("./deployment/deploy.sh help", "./deployment/deploy.sh preflight", "bash deployment/tests/regression/bootstrap.sh"):
            self.guard(cmd)
        self.guard("./deployment/deploy.sh preflight && ./deployment/deploy.sh apply x", 2)
        settings = "OPENSHIFT_API_URL=https://api.demo.invalid:6443\nOPENSHIFT_ADMIN_USER=demo-user\n"
        env = self.root / ".env"
        env.write_text(settings.replace("demo.invalid", "wrong.invalid"))
        self.guard("kubectl -n demo get pods", 2)
        env.write_text(settings.replace("demo-user", "another-user"))
        self.guard("oc get pods", 2)
        env.write_text(settings)
        self.guard("oc -n demo get pods")
        self.guard("oc apply --dry-run=server -f example.yaml")
        self.guard("kubectl --context other get pods", 2)
        self.guard("KUBECONFIG=/tmp/other oc get pods", 2)
        self.guard("./deployment/deploy.sh apply example")
        self.guard("./deployment/deploy.sh validate --component example")
        self.guard("./deployment/deploy.sh status --token x", 2)

    def test_guard_library_shells(self):
        settings = "OPENSHIFT_API_URL=https://api.demo.invalid:6443\nOPENSHIFT_ADMIN_USER=demo-user\n"
        env = self.root / ".env"
        other = self.root / "elsewhere"
        other.mkdir()
        check = "load_env && check_oc_logged_in"
        for shell in (["bash", "--norc"], ["zsh", "-f"]):
            with self.subTest(shell=shell[0]):
                if not shutil.which(shell[0]):
                    self.skipTest(f"{shell[0]} is not installed")
                env.unlink(missing_ok=True)
                self.assertIn("Missing project-local .env",
                              self.invoke(*shell, "-c", f"source deployment/lib/guard.sh && {check}", code=1))
                env.write_text(settings)
                self.invoke(*shell, "-c", f"set -u; source deployment/lib/guard.sh && {check}")
                self.invoke(*shell, "-c", f"cd elsewhere && source '{self.root}/deployment/lib/guard.sh' && {check}")
                self.invoke(*shell, "-c", f"chpwd() {{ echo noise; }}; source deployment/lib/guard.sh && {check}")
                # The names from before are not read, and a value from the caller’s environment does not count.
                env.write_text(settings.replace("OPENSHIFT_API_URL", "RHOAI_EXPECTED_API_SERVER"))
                self.assertIn("Set OPENSHIFT_API_URL",
                              self.invoke(*shell, "-c", f"export OPENSHIFT_API_URL=https://api.demo.invalid:6443; source deployment/lib/guard.sh && {check}", code=1))
                env.write_text(settings.replace("demo-user", "another-user"))
                self.assertIn("intended OpenShift identity",
                              self.invoke(*shell, "-c", f"source deployment/lib/guard.sh && {check}", code=1))
                env.write_text(settings.replace("demo.invalid", "wrong.invalid"))
                self.assertIn("intended OpenShift server",
                              self.invoke(*shell, "-c", f"source deployment/lib/guard.sh && {check}", code=1))

    def test_git(self):
        self.guard("git commit -sm test", 2)
        self.guard("git push --force origin main", 2)
        self.guard("git push origin +HEAD:main", 2)
        self.guard("git push origin feature")
        self.guard("git commit -m 'explain the -s option'")

    def test_git_option_values(self):
        for cmd in (
            'git commit -m"docs(project): update version notes"',
            'git commit -am"notes"', "git commit -Fnotes.txt", "git commit -m '-s'",
            'git tag -am"validated fix" release', "git commit --message=notes",
        ):
            with self.subTest(cmd=cmd):
                self.guard(cmd)
        for cmd in ('git commit -sm"notes"', 'git commit -nm"notes"',
                    'git commit -m"notes" --signoff', 'git tag -fam"notes" release'):
            with self.subTest(cmd=cmd):
                self.guard(cmd, 2)

    def test_git_push_requires_one_explicit_ref(self):
        for cmd in (
            "git push", "git push origin", "git push origin main feat/other",
            "git push -u origin main refs/tags/release", "git push origin -- main other",
            "git push --repo=origin main other", "git push origin tag release main",
            "git push origin 'refs/heads/*:refs/heads/*'", "git push -o trace origin",
        ):
            with self.subTest(cmd=cmd):
                self.guard(cmd, 2)
        for cmd in (
            "git push -u origin feat/x", "git push origin HEAD:main",
            "git push origin tag release", "git push --repo=origin main",
            "git push -o trace origin main", "git push -- origin refs/tags/release",
        ):
            with self.subTest(cmd=cmd):
                self.guard(cmd)

    def test_git_guard_blocks_destructive_commands(self):
        for cmd in (
            "git push --force-with-lease=refs/heads/feat/x:abc origin feat/x",
            "git -C . push -uf origin feat/x", "git push origin '+HEAD:refs/heads/feat/x'",
            "git status && /usr/bin/git push --mirror", "git push origin :main",
            "git push --delete origin refs/tags/release", "git push --tags",
            "git tag -fa release", "git tag --delete release",
            "git reset --hard HEAD~1", "git clean -fdx", "git branch -D feat/x",
            "git commit -nm test", "git push --no-verify origin main",
        ):
            with self.subTest(cmd=cmd):
                self.guard(cmd, 2)

    def test_git_guard_allows_routine_commands(self):
        for cmd in (
            "git status -sb && git diff --cached", "git branch -d feat/x",
            "git commit -m 'docs: explain git push --force'", "git clean -nd",
            "git push -n origin main", "git push origin refs/tags/release",
            "git tag -a release -m 'validated demo'", "git revert HEAD",
            "cat <<'DOC'\ngit reset --hard\nDOC",
        ):
            with self.subTest(cmd=cmd):
                self.guard(cmd)

    def test_platform_architecture(self):
        # Exercise the installed hook and the working-tree checker in the fixture.
        architecture = self.root / ARCH
        original = architecture.read_text()
        architecture.unlink()
        self.assertIn("Platform architecture", self.invoke(sys.executable, CHECK, "--accept-reviewed", code=1))
        architecture.write_text(original)
        self.invoke(sys.executable, CHECK, "--accept-reviewed")
        self.invoke("git", "add", ".")
        hook = ".git/hooks/pre-commit"
        (self.root / "gitops/platform/README.md").write_text("updated release evidence")
        self.invoke("git", "add", "gitops/platform/README.md")
        self.invoke(sys.executable, CHECK)
        self.invoke(hook)
        architecture.write_text(original.replace("OBS --> MAAS", "OBS --> READY"))
        self.assertIn(ARCH, self.invoke(sys.executable, CHECK, code=REVIEW))
        self.invoke(hook)  # The reviewed version is still staged.
        self.invoke("git", "add", ARCH)
        self.assertIn(ARCH, self.invoke(hook, code=REVIEW))
        architecture.unlink()
        self.invoke("git", "add", "-u", ARCH)
        self.assertIn(ARCH, self.invoke(hook, code=REVIEW))

    def test_relocated_cluster_guard(self):
        library = "deployment/lib/guard.sh"
        self.invoke(sys.executable, CHECK, "--accept-reviewed")
        self.invoke("git", "add", ".")
        (self.root / library).write_text("# changed guard")
        self.assertIn(library, self.invoke(sys.executable, CHECK, code=REVIEW))
        self.invoke("git", "add", library)
        self.assertIn(library, self.invoke(".git/hooks/pre-commit", code=REVIEW))

    def test_version_catalog(self):
        catalog = self.root / "versions.yaml"
        original = catalog.read_text()
        catalog.unlink()
        self.assertIn(catalog.name, self.invoke(sys.executable, CHECK, "--accept-reviewed", code=1))
        catalog.write_text(original)
        self.invoke(sys.executable, CHECK, "--accept-reviewed")
        self.invoke("git", "add", ".")
        hook = ".git/hooks/pre-commit"
        self.invoke(hook)
        catalog.write_text(original + '  example: {version: "test"}\n')
        self.assertIn(catalog.name, self.invoke(sys.executable, CHECK, code=REVIEW))
        self.invoke("git", "add", catalog.name)
        catalog.write_text(original)  # Only the staged copy differs.
        self.assertIn(catalog.name, self.invoke(hook, code=REVIEW))
        catalog.unlink()
        self.invoke("git", "add", "-u", catalog.name)
        self.assertIn(catalog.name, self.invoke(hook, code=REVIEW))

    def test_full_review(self):
        check = (sys.executable, CHECK)
        baseline = self.root / ".git/rhai-governance.json"
        report = self.invoke(*check, code=REVIEW)
        self.assertIn("Full owner review", report)
        self.assertIn(CHECK, report)
        self.assertFalse(baseline.exists())
        self.invoke(*check, "--accept-reviewed")
        (self.root / "PROJECT.md").write_text("founding change")
        report = self.invoke(*check, code=REVIEW)
        self.assertIn("full protected set", report)
        self.assertIn("Unchanged versions.yaml", report)
        for invalid in ("{", "[]", "{}", '{"PROJECT.md":"bad","AGENTS.md":"bad"}'):
            baseline.write_text(invalid)
            report = self.invoke(*check, code=REVIEW)
            self.assertIn("Full owner review", report)
            self.assertIn(ARCH, report)
            self.assertEqual(baseline.read_text(), invalid)

    def test_incremental_review(self):
        check = (sys.executable, CHECK)
        self.invoke(*check, "--accept-reviewed")
        self.invoke("git", "add", ".")
        self.invoke("git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                    "commit", "-qm", "test: founding files")
        baseline = self.root / ".git/rhai-governance.json"
        original = baseline.read_bytes()
        (self.root / "PROJECT.md").write_text("updated charter")
        (self.root / "gitops/platform/AGENTS.md").write_text("new instructions")
        (self.root / ".gitignore").unlink()
        report = self.invoke(*check, code=REVIEW)
        self.assertIn("Added     gitops/platform/AGENTS.md", report)
        self.assertIn("Modified  PROJECT.md", report)
        self.assertIn("Removed   .gitignore", report)
        self.assertNotIn("versions.yaml", report)
        self.assertIn("Unchanged versions.yaml", self.invoke(*check, "--full-review", code=REVIEW))
        self.assertEqual(baseline.read_bytes(), original)
        self.invoke(*check, "--staged")  # The index still matches the old baseline.
        self.invoke("git", "add", "-A")
        self.assertIn("Removed   .gitignore", self.invoke(".git/hooks/pre-commit", code=REVIEW))
        self.invoke(*check, "--accept-reviewed")
        self.invoke(*check)
        self.invoke(".git/hooks/pre-commit")
        self.assertIn("versions.yaml", json.loads(baseline.read_text()))

    def test_previous_architecture_location(self):
        check = (sys.executable, CHECK)
        self.invoke(*check, "--accept-reviewed")
        self.invoke("git", "add", ".")
        self.invoke("git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "commit", "-qm", "test: founding files")
        baseline = self.root / ".git/rhai-governance.json"
        accepted = json.loads(baseline.read_text())
        previous = "gitops/01-enterprise-ai-platform/ARCHITECTURE.md"

        def report(changes):
            files = {**accepted, **changes}
            baseline.write_text(json.dumps({name: digest for name, digest in files.items() if digest}))
            return self.invoke(*check, code=REVIEW)
        moved = report({ARCH: None, previous: accepted[ARCH]})
        self.assertIn("changes since last acceptance", moved)
        self.assertIn(f"Removed   {previous}", moved)
        self.assertIn(f"Added     {ARCH}", moved)
        self.assertNotIn("Unchanged", moved)
        # Any other location, or a baseline without the catalog, cannot be trusted for a partial review.
        for changes in ({ARCH: None}, {ARCH: None, "platform/ARCHITECTURE.md": accepted[ARCH]},
                        {ARCH: None, "gitops/other/ARCHITECTURE.md": accepted[ARCH]},
                        {ARCH: None, previous: accepted[ARCH], "versions.yaml": None}):
            with self.subTest(changes=changes):
                self.assertIn("full protected set", report(changes))
        for changes in ({ARCH: None, previous: "invalid"}, {ARCH: None, previous: accepted[ARCH], "AGENTS.md": None}):
            with self.subTest(changes=changes):
                self.assertIn("Full owner review", report(changes))

    def test_separate_checkouts(self):
        # Each clone has its own baseline and hook. Linked worktrees would share the hook, so acceptance is refused there.
        accept = f"'{sys.executable}' {CHECK} --accept-reviewed"
        self.invoke(sys.executable, CHECK, "--accept-reviewed")
        self.invoke("git", "add", ".")
        self.invoke("git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "commit", "-qm", "test: founding files")
        kept = [(self.root / ".git" / name).read_bytes() for name in ("rhai-governance.json", "hooks/pre-commit")]
        with tempfile.TemporaryDirectory() as tmp:
            self.invoke("git", "clone", "-q", ".", f"{tmp}/clone")
            self.assertIn("Full owner review", self.invoke("sh", "-c", f"cd '{tmp}/clone' && '{sys.executable}' {CHECK}", code=REVIEW))
            Path(tmp, "clone/PROJECT.md").write_text("reviewed in the clone only")
            self.invoke("sh", "-c", f"cd '{tmp}/clone' && {accept} && '{sys.executable}' {CHECK}")
            self.invoke("git", "worktree", "add", "-q", f"{tmp}/linked")
            self.assertIn("shared hook directory", self.invoke("sh", "-c", f"cd '{tmp}/linked' && {accept}", code=1))
        self.assertEqual(kept, [(self.root / ".git" / name).read_bytes() for name in ("rhai-governance.json", "hooks/pre-commit")])
        self.invoke(sys.executable, CHECK)

    def test_governance(self):
        # Install only in this throwaway repo with its own index and baseline.
        (self.root / ".claude").mkdir()
        (self.root / ".claude/skills").symlink_to("../.agents/skills")
        self.invoke(sys.executable, CHECK, "--accept-reviewed")
        self.invoke("git", "add", ".")
        hook = ".git/hooks/pre-commit"
        self.invoke(hook)
        (self.root / "README.md").write_text("ordinary change")
        self.invoke("git", "add", "README.md")
        self.invoke(hook)
        for name in (".codex/hooks.json", ".cursor/mcp.json", "docs/decisions/9999-test.md",
                     ".claude/settings.json", "gitops/AGENTS.md", ".mcp.json", "AGENTS.override.md", "demos/claude.md",
                     ".claude/commands/x.md", "gitops/.cursor/rules/x.mdc", ".cursorrules"):
            file = self.root / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text("test")
            self.invoke("git", "add", "-f", name)  # Git ignores personal tool settings, so only a forced add could publish them.
            self.assertIn(name, self.invoke(sys.executable, CHECK, code=REVIEW))
        self.invoke("git", "add", ".")
        report = self.invoke(hook, code=REVIEW)
        for name in (".codex/hooks.json", "Added     gitops/AGENTS.md", "Added     AGENTS.override.md"):
            self.assertIn(name, report)

    def test_retired_records_are_protected(self):
        record = self.root / "docs/decisions/retired/0001-example.md"
        record.parent.mkdir(parents=True)
        record.write_text("retired")
        self.invoke(sys.executable, CHECK, "--accept-reviewed")
        self.invoke("git", "add", ".")
        record.write_text("rewritten")
        self.assertIn("retired/0001-example.md", self.invoke(sys.executable, CHECK, code=REVIEW))
        self.invoke("git", "add", ".")
        self.assertIn("retired/0001-example.md", self.invoke(".git/hooks/pre-commit", code=REVIEW))


class Checkout(unittest.TestCase):
    """The repository checks against a disposable copy of this checkout."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name) / "repo"
        self.bin = Path(tmp.name) / "bin"
        self.bin.mkdir()
        self.env = {"PATH": str(self.bin) + os.pathsep + os.environ["PATH"],
                    "HOME": tmp.name, "GIT_CONFIG_NOSYSTEM": "1", "TMPDIR": tmp.name}
        names = subprocess.check_output(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=ROOT)
        for name in set(names.decode().split("\0")) - {""}:
            source, target = ROOT / name, self.root / name
            if source.is_symlink() or source.is_file():
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(source, target, follow_symlinks=False)
        self.run_in("git", "init", "-q")

    def run_in(self, *args, code=0):
        # Generous, because the full level runs every suite at the same time.
        proc = subprocess.run(args, cwd=self.root, env=self.env, capture_output=True, text=True, timeout=180)
        self.assertEqual(proc.returncode, code, (args, proc.stdout, proc.stderr))
        return proc.stdout + proc.stderr

    def structure(self, code=0):
        return self.run_in("ruby", "-E", "UTF-8", STRUCTURE, code=code)

    def finds(self, message):
        self.assertIn(message, self.structure(code=1))

    def write(self, name, text="x\n"):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def edit(self, name, old, new):
        path = self.root / name
        text = path.read_text(encoding="utf-8")
        self.assertIn(old, text)
        path.write_text(text.replace(old, new, 1), encoding="utf-8")

    def test_layout(self):
        self.structure()
        self.write(".env")  # Ignored by Git, so not part of the layout.
        for home in ("gitops/solutions/ai-ops/components/example", "demos/ai-ops/gitops/example"):
            self.write(f"{home}/README.md")
            self.write(f"{home}/operator/kustomization.yaml")
        self.write("demos/ai-ops/examples/run.sh")
        for name in ("deploy.sh", "lib/example.sh", "commands/example.sh", "lib/ai-ops/example.sh", "tests/functional/example.sh", "tests/regression/example.sh"):
            self.write(f"deployment/{name}")
        (self.root / "deployment/deploy.sh").chmod(0o755)
        self.structure()
        for name, message in (
            ("deploy.sh", "deploy.sh is not an approved root entry"),
            ("scripts/deploy.sh", "scripts is not an approved root entry"),
            (".example/config", ".example is not an approved root entry"),
            ("gitops/solutions/ai-ops/helper.sh", "gitops/solutions/ai-ops/helper.sh is not in a place for automation"),
            ("gitops/solutions/ai-ops/components/example/validate.sh", "components/example/validate.sh is not in a place for automation"),
            ("deployment/bootstrap/tests/functional.sh", "bootstrap/tests/functional.sh is not in a place for automation"),
            ("deployment/helper.sh", "deployment/helper.sh is not in a place for automation"),
            ("deployment/modules/kueue.sh", "deployment/modules/kueue.sh is not in a place for automation"),
            ("demos/ai-ops/gitops/other/helper.sh", "demos/ai-ops/gitops/other/helper.sh is not in a place for automation"),
            ("demos/ai-ops/.gitkeep", "demos/ai-ops/.gitkeep is obsolete"),
            (RETIRED[0] + "platform-example.yaml", "platform-example.yaml is outside the Platform and the approved solutions"),
            (RETIRED[1] + "README.md", "README.md is outside the Platform and the approved solutions"),
            ("gitops/02-ai-development-platform/README.md", "README.md is outside the Platform and the approved solutions"),
            ("gitops/bootstrap/operator/namespace.yaml", "namespace.yaml is outside the Platform and the approved solutions"),
            ("gitops/solutions/model-inference/README.md", "README.md is outside the Platform and the approved solutions"),
            ("gitops/solutions/ai-ops/ARCHITECTURE.md", "gitops/solutions/ai-ops/ARCHITECTURE.md is not protected"),
        ):
            with self.subTest(name=name):
                path = self.write(name)
                self.finds(message)
                path.unlink()
        other = self.write("deployment/commands/other.sh")
        other.chmod(0o755)
        self.finds("deployment/commands/other.sh is executable, but deployment/deploy.sh is the only command")
        other.unlink()
        for old in RETIRED:
            with self.subTest(reference=old):
                path = self.write("docs/note.md", f"Register it in `{old}`.\n")
                self.finds(f"docs/note.md still refers to {old}, which no longer exists")
                path.unlink()
        # Earlier layouts, which only the migration section of the deployment guide may still name.
        for name, text, old in (
            ("docs/note.md", "See gitops/platform/infrastructure/compute/kueue.", "gitops/platform/infrastructure"),
            ("docs/note.md", "See gitops/01-enterprise-ai-platform/README.md.", "01-enterprise-ai-platform"),
            ("demos/ai-ops/NOTES.md", "Reuse 05-ai-ops.", "05-ai-ops"),
            ("docs/note.md", "See deployment/modules/kueue.sh.", "deployment/modules"),
            ("deployment/commands/example.sh", "# gitops/platform/model-services/mlflow", "gitops/platform/model-services"),
            ("docs/note.md", "Write an `application.yaml`.", "application.yaml"),
            ("gitops/solutions/ai-ops/components/example/NOTES.md", "Resources live in `manifests/`.", "manifests/"),
            ("docs/note.md", "Describe it in `component.yaml`.", "component.yaml"),
            ("docs/note.md", "See deployment/profiles/README.md.", "deployment/profiles"),
            ("docs/note.md", "Run deployment/scripts/deploy.sh.", "deployment/scripts"),
            ("docs/note.md", "Run gitops/bootstrap/bootstrap.sh.", "gitops/bootstrap"),
        ):
            with self.subTest(reference=old):
                path = self.write(name, text + "\n")
                self.finds(f"{name} still refers to {old}, which ADR 0012 or 0020 retired")
                path.unlink()
        self.structure()

    def test_instructions(self):
        """The root AGENTS.md is the only instruction file, and it leads to every guide."""
        for name in ("gitops/AGENTS.md", "deployment/AGENTS.md", "docs/agents.override.md", "demos/ai-ops/CLAUDE.md",
                     ".claude/agents/x.md", ".claude/CLAUDE.md", ".cursor/rules/x.mdc", "deployment/.codex/config.toml"):
            with self.subTest(name=name):
                path = self.write(name)
                self.run_in("git", "add", "-f", name)  # Git ignores some of them, so only a forced add could publish them.
                self.finds(f"{name} would add agent instructions or tool settings")
                path.unlink()
        rules = self.root / "AGENTS.md"
        text = rules.read_text(encoding="utf-8")
        for guide in ("gitops/README.md", "deployment/README.md", "demos/README.md", "CONTRIBUTING.md"):
            with self.subTest(guide=guide):
                rules.write_text(text.replace(f"({guide}", "(README.md"), encoding="utf-8")
                self.finds(f"AGENTS.md does not say when to read {guide}")
        rules.write_text(text, encoding="utf-8")
        self.edit("gitops/README.md", "## Place a component\n", "## Another title\n")
        self.finds("AGENTS.md links to a missing section: gitops/README.md#place-a-component")
        self.edit("gitops/README.md", "## Another title\n", "## Place a component\n")
        self.structure()
        rules.unlink()
        self.structure(code=1)

    def next_number(self):
        return re.search(r"next available number is (\d{4})", (self.root / "PROJECT.md").read_text(encoding="utf-8")).group(1)

    def advance(self):
        number = self.next_number()
        following = f"{int(number) + 1:04}"
        self.edit("PROJECT.md", f"number is {number}", f"number is {following}")
        return number, following

    def add_record(self):
        number = self.next_number()
        name = f"docs/decisions/{number}-example.md"
        self.write(name, f"# {number} · Example\n\n**Status** — Accepted by the project owner.\n\n"
                   "## Context\n\n## Decision\n\n## Consequences\n")
        self.edit("PROJECT.md", "\n**Retired records**", f"- [{number} · Example]({name})\n\n**Retired records**")
        return number

    def test_decision_records(self):
        self.decision_records()

    def test_decision_records_after_new_ones(self):
        for _ in range(2):  # The checks and these tests must survive every later decision.
            self.add_record()
            self.finds(f"must name {int(self.next_number()) + 1:04} as the next available number")
            self.advance()
            self.structure()
        self.decision_records()

    def decision_records(self):
        decisions, project = self.root / "docs/decisions", "PROJECT.md"
        # Withdraw the next number too, so that one withdrawn number is the highest and the existing ones are not.
        section = (self.root / project).read_text(encoding="utf-8").split("**Retired records**")[1].split("\n## ")[0]
        withdrawn = re.findall(r"^- (\d{4})\b", section, re.M)[-1]
        last = re.findall(r"^- .+$", section, re.M)[-1]
        highest, _ = self.advance()
        self.edit(project, last, f"{last}\n- {highest}, withdrawn")
        self.structure()
        active, retired = sorted(decisions.glob("*.md"))[0], sorted((decisions / "retired").glob("*.md"))[0]
        index = (self.root / project).read_text(encoding="utf-8")
        line = next(row for row in index.splitlines() if f"(docs/decisions/{active.name})" in row)
        old = next(row for row in index.splitlines() if f"/retired/{retired.name})" in row)

        def case(name, change, *messages):
            with self.subTest(name):
                files = {p: p.read_text(encoding="utf-8") for p in decisions.rglob("*.md")}
                change()
                for message in messages:
                    self.finds(message)
                for path in decisions.rglob("*.md"):
                    path.unlink()
                for path, text in files.items():
                    path.write_text(text, encoding="utf-8")
                (self.root / project).write_text(index, encoding="utf-8")
                self.structure()

        case("active record not listed", lambda: self.edit(project, line + "\n", ""), "appears 0 times under Current decisions")
        case("active record listed twice", lambda: self.edit(project, line, line + "\n" + line), "appears 2 times under Current decisions")
        case("active record with another title", lambda: self.edit(project, line, line.replace(" · ", " · Other ")), "has another title")
        case("active record marked retired", lambda: self.edit(f"docs/decisions/{active.name}", "**Status** — Accepted", "**Status** — Retired"),
             f"{active.name} needs the status Accepted")
        case("retired record not listed", lambda: self.edit(project, old + "\n", ""), "appears 0 times under Retired records")
        case("retired record marked accepted", lambda: self.edit(f"docs/decisions/retired/{retired.name}", "**Status** — Retired", "**Status** — Accepted"),
             f"{retired.name} needs the status Retired")
        case("retired record among the active ones", lambda: retired.rename(decisions / retired.name),
             "appears 0 times under Current decisions", f"lists docs/decisions/retired/{retired.name}")
        case("copy in both places", lambda: shutil.copy(active, decisions / "retired"), f"number {active.name[:4]} is used 2 times")
        case("record in another directory", lambda: self.write("docs/decisions/old/0001-example.md"), "outside the active and retired records")
        for number in (withdrawn, highest):
            case(f"withdrawn number {number} reused", lambda: self.write(f"docs/decisions/{number}-reused.md", f"# {number} · Reused\n"),
                 f"number {number} is used 2 times")
        case("withdrawn number dropped", lambda: self.edit(project, f"- {withdrawn}, ", "- "), f"number {withdrawn} is missing")
        case("highest withdrawn number dropped", lambda: self.edit(project, f"- {highest}, ", "- "), "a reserved number is missing")
        case("retired record deleted", lambda: (retired.unlink(), self.edit(project, old + "\n", "")), f"number {retired.name[:4]} is missing")
        case("broken reference", lambda: self.edit(f"docs/decisions/retired/{retired.name}", "## Context", "[Missing](missing.md)\n\n## Context"),
             "has a broken link")

    def test_scenario_selection(self):
        # Every requested name must run, and a helper function or an unknown name must fail, alone or beside a valid one.
        preflight, components, bootstrap = (
            f"deployment/tests/regression/{name}.sh" for name in ("preflight", "components", "bootstrap"))
        special = ("rerun", "no-env", "no-tool", "unknown-environment", "bad-catalog", "bad-subscription",
                   "gate-proceeds", "gate-blocked", "gate-review")
        output = self.run_in("bash", preflight, "fresh", *special, "unknown-scenario", code=1)
        for name in ("fresh", *special):
            self.assertIn(f"ok   {name}\n", output)
        self.assertIn(f"{len(special) + 1} scenarios", output)
        self.assertEqual(re.findall(r"No scenario name starts with: (.*)", output), ["unknown-scenario"])
        self.assertIn("3 scenarios", self.run_in("bash", preflight, "gate-"))
        self.assertIn("ok   contract\n", self.run_in("bash", components, "contract"))
        self.assertIn("ok   arguments\n", self.run_in("bash", bootstrap, "arguments"))
        for suite, valid in ((components, "contract"), (bootstrap, "arguments")):
            for names in (("mark",), (valid, "mark"), (valid, "unknown_scenario"), ("",)):
                with self.subTest(suite=suite, names=names):
                    self.assertIn(f"No scenario is named {names[-1]}", self.run_in("bash", suite, *names, code=1))
        tests = ".agents/tools/test-harness.py"
        self.assertIn("Ran 1 test", self.run_in(sys.executable, tests, "test_git"))
        for name in ("setUp", "structure", "test_unknown"):
            self.assertIn(f"No test is named {name}", self.run_in(sys.executable, tests, "test_git", name, code=1))

    def test_levels(self):
        # Stand-ins record which suites run. The checks of the quick level stay real, except those that need oc.
        oc = self.bin / "oc"
        oc.write_text("#!/bin/sh\nexit 0\n")
        oc.chmod(0o755)
        calls, busy = self.root.parent / "calls", self.root.parent / "busy"  # A suite fails if another one still runs.
        suites = {name: f"deployment/tests/regression/{name}.sh" for name in ("components", "bootstrap", "preflight")}
        suites["harness"] = ".agents/tools/test-harness.py"
        for name, path in suites.items():
            if name == "harness":
                self.write(path, f"import os, sys, time\nos.mkdir({str(busy)!r})\ntime.sleep(0.1)\nos.rmdir({str(busy)!r})\nopen({str(calls)!r}, 'a').write(' '.join(['harness', *sys.argv[1:]]) + '\\n')\n")
            else:
                self.write(path, f"mkdir '{busy}' || exit 1\nsleep 0.1\nrmdir '{busy}'\necho '{name}' \"$@\" >>'{calls}'\necho 'ok   first'\necho '1 scenarios'\n")
        self.write("deployment/commands/check-components.sh", "exit 0\n")

        def level(*args, code=0):
            calls.write_text("")
            output = self.run_in("bash", HARNESS, *args, code=code)
            return output, sorted(calls.read_text().splitlines())

        self.assertIn("PENDING: the owner reviews", level(code=2)[0])  # No baseline yet.
        self.run_in(sys.executable, CHECK, "--accept-reviewed")
        self.assertEqual(level()[1], [])
        self.assertEqual(level("--quick")[1], [])
        self.assertEqual(level("--targeted", "components")[1], ["components"])
        self.assertEqual(level("--targeted", "preflight", "gpu", "fresh", "bootstrap")[1], ["bootstrap", "preflight gpu fresh"])
        output, ran = level("--full")
        self.assertEqual(ran, sorted(suites))
        self.assertIn("Passed: components · 1 scenarios", output)
        self.assertNotIn("ok   first", output)
        for args in (("--targeted",), ("--targeted", "unknown"), ("--fast",), ("--full", "components")):
            with self.subTest(args=args):
                output, ran = level(*args, code=1)
                self.assertIn("Usage:", output)
                self.assertEqual(ran, [])
        self.write(suites["components"], "echo 'ok   first'\necho 'FAIL second'\nexit 1\n")
        output, _ = level("--full", code=1)
        self.assertIn("FAIL second", output)
        self.assertIn("FAILED: components regression tests", output)
        self.assertNotIn("ok   first", output)
        self.assertEqual(level("--quick")[1], [])
        for name, text, message in (("docs/note.md", "text \n", "Whitespace"), ("demos/broken.sh", "if\n", "Bash syntax"),
                                    ("README.sh", "", "Repository structure")):
            with self.subTest(name=name):
                path = self.write(name, text)
                self.assertIn(f"FAILED: {message}", level(code=1)[0])
                path.unlink()

        # Only a genuine review is pending. A checker that cannot run is a failure, whatever its exit code.
        charter, checker = self.root / "PROJECT.md", self.root / CHECK
        accepted, original = charter.read_text(encoding="utf-8"), checker.read_text(encoding="utf-8")
        charter.write_text(accepted + "\nReviewed later.\n", encoding="utf-8")
        output, _ = level(code=2)
        self.assertIn("Modified  PROJECT.md", output)
        self.assertIn("PENDING: the owner reviews", output)
        charter.write_text(accepted, encoding="utf-8")
        for name, broken in (("exception", "raise RuntimeError('unexpected')\n"), ("wrong usage", "import sys\nsys.exit(2)\n"), ("missing", None)):
            with self.subTest(checker=name):
                checker.unlink() if broken is None else checker.write_text(broken)
                output, _ = level(code=1)
                self.assertIn("FAILED: Governance check", output)
                self.assertNotIn("PENDING", output)
        checker.write_text(original, encoding="utf-8")
        self.assertEqual(level()[1], [])
        git = self.bin / "git"
        git.write_text(f"#!/bin/sh\n[ \"$1\" != grep ] || exit 128\nexec '{shutil.which('git')}' \"$@\"\n")
        git.chmod(0o755)
        self.assertIn("FAILED: Whitespace", level(code=1)[0])


if __name__ == "__main__":
    # Accept the plain names of tests, as the other suites do. Methods that are not tests do not count.
    tests = {name: f"{case.__name__}.{name}" for case in (Harness, Checkout)
             for name in unittest.defaultTestLoader.getTestCaseNames(case)}
    unknown = [name for name in sys.argv[1:] if name not in tests]
    if unknown:
        sys.exit("No test is named " + ", ".join(unknown))
    unittest.main(argv=[sys.argv[0], *(tests[name] for name in sys.argv[1:])])
