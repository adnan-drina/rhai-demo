"""Offline regression tests. Never use operator credentials, the actual index or its hook."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
GUARD = ".agents/hooks/guard-openshift-command.py"
CHECK = ".agents/tools/check-governance.py"
ARCH = "gitops/01-enterprise-ai-platform/ARCHITECTURE.md"


class Harness(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.env = {"PATH": str(self.root) + os.pathsep + os.environ["PATH"],
                    "HOME": tmp.name, "GIT_CONFIG_NOSYSTEM": "1"}
        for path in (GUARD, CHECK, ARCH, "versions.yaml", "deployment/scripts/lib.sh", "AGENTS.md", "PROJECT.md", ".gitignore"):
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
        self.guard("oc kustomize gitops/01-enterprise-ai-platform/infrastructure/compute/example/manifests")
        self.guard("cat <<'DOC'\noc get pods\nDOC")
        self.guard("oc apply -f example.yaml", 2)
        self.guard("./deploy.sh", 2)
        settings = "RHOAI_EXPECTED_API_SERVER=https://api.demo.invalid:6443\nRHOAI_EXPECTED_USER=demo-user\n"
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
        self.guard("./deploy.sh")

    def test_guard_library_shells(self):
        settings = "RHOAI_EXPECTED_API_SERVER=https://api.demo.invalid:6443\nRHOAI_EXPECTED_USER=demo-user\n"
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
                              self.invoke(*shell, "-c", f"source deployment/scripts/lib.sh && {check}", code=1))
                env.write_text(settings)
                self.invoke(*shell, "-c", f"set -u; source deployment/scripts/lib.sh && {check}")
                self.invoke(*shell, "-c", f"cd elsewhere && source '{self.root}/deployment/scripts/lib.sh' && {check}")
                self.invoke(*shell, "-c", f"chpwd() {{ echo noise; }}; source deployment/scripts/lib.sh && {check}")
                env.write_text(settings.replace("demo-user", "another-user"))
                self.assertIn("intended OpenShift identity",
                              self.invoke(*shell, "-c", f"source deployment/scripts/lib.sh && {check}", code=1))
                env.write_text(settings.replace("demo.invalid", "wrong.invalid"))
                self.assertIn("intended OpenShift server",
                              self.invoke(*shell, "-c", f"source deployment/scripts/lib.sh && {check}", code=1))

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
        (self.root / "gitops/01-enterprise-ai-platform/README.md").write_text("updated release evidence")
        self.invoke("git", "add", "gitops/01-enterprise-ai-platform/README.md")
        self.invoke(sys.executable, CHECK)
        self.invoke(hook)
        architecture.write_text(original.replace("OBS --> MAAS", "OBS --> READY"))
        self.assertIn(ARCH, self.invoke(sys.executable, CHECK, code=1))
        self.invoke(hook)  # The reviewed version is still staged.
        self.invoke("git", "add", ARCH)
        self.assertIn(ARCH, self.invoke(hook, code=1))
        architecture.unlink()
        self.invoke("git", "add", "-u", ARCH)
        self.assertIn(ARCH, self.invoke(hook, code=1))

    def test_relocated_cluster_guard(self):
        library = "deployment/scripts/lib.sh"
        self.invoke(sys.executable, CHECK, "--accept-reviewed")
        self.invoke("git", "add", ".")
        (self.root / library).write_text("# changed guard")
        self.assertIn(library, self.invoke(sys.executable, CHECK, code=1))
        self.invoke("git", "add", library)
        self.assertIn(library, self.invoke(".git/hooks/pre-commit", code=1))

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
        self.assertIn(catalog.name, self.invoke(sys.executable, CHECK, code=1))
        self.invoke("git", "add", catalog.name)
        catalog.write_text(original)  # Only the staged copy differs.
        self.assertIn(catalog.name, self.invoke(hook, code=1))
        catalog.unlink()
        self.invoke("git", "add", "-u", catalog.name)
        self.assertIn(catalog.name, self.invoke(hook, code=1))

    def test_full_review(self):
        check = (sys.executable, CHECK)
        baseline = self.root / ".git/rhai-governance.json"
        report = self.invoke(*check, code=1)
        self.assertIn("Full owner review", report)
        self.assertIn(CHECK, report)
        self.assertFalse(baseline.exists())
        self.invoke(*check, "--accept-reviewed")
        (self.root / "PROJECT.md").write_text("founding change")
        report = self.invoke(*check, code=1)
        self.assertIn("full protected set", report)
        self.assertIn("Unchanged versions.yaml", report)
        for invalid in ("{", "[]", "{}", '{"PROJECT.md":"bad","AGENTS.md":"bad"}'):
            baseline.write_text(invalid)
            report = self.invoke(*check, code=1)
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
        (self.root / "gitops/01-enterprise-ai-platform/AGENTS.md").write_text("new instructions")
        (self.root / ".gitignore").unlink()
        report = self.invoke(*check, code=1)
        self.assertIn("Added     gitops/01-enterprise-ai-platform/AGENTS.md", report)
        self.assertIn("Modified  PROJECT.md", report)
        self.assertIn("Removed   .gitignore", report)
        self.assertNotIn("versions.yaml", report)
        self.assertIn("Unchanged versions.yaml", self.invoke(*check, "--full-review", code=1))
        self.assertEqual(baseline.read_bytes(), original)
        self.invoke(*check, "--staged")  # The index still matches the old baseline.
        self.invoke("git", "add", "-A")
        self.assertIn("Removed   .gitignore", self.invoke(".git/hooks/pre-commit", code=1))
        self.invoke(*check, "--accept-reviewed")
        self.invoke(*check)
        self.invoke(".git/hooks/pre-commit")
        self.assertIn("versions.yaml", json.loads(baseline.read_text()))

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
                     ".claude/settings.json", "gitops/AGENTS.md", ".mcp.json"):
            file = self.root / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text("test")
            self.assertIn(name, self.invoke(sys.executable, CHECK, code=1))
        self.invoke("git", "add", ".")
        self.assertIn(".codex/hooks.json", self.invoke(hook, code=1))


if __name__ == "__main__":
    unittest.main()
