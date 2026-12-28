#!/usr/bin/env python3
"""Check protected files against the reviewed baseline of this repository.

Follow PROJECT.md for full and incremental reviews. Only the owner may
record the complete working copy, in the primary checkout, after reviewing the applicable files:

    python3 .agents/tools/check-governance.py --accept-reviewed

This records the working files locally and installs a pre-commit check from
this script. Linked worktrees share both. Stage the reviewed governance files together. A local check can detect
drift but cannot authenticate the reviewer or enforce remote merge policy.
"""
import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import subprocess
import sys


# Exit code when the owner’s review is outstanding. Errors exit 1, and Python itself uses 2.
REVIEW = 3


def require_review(message):
    print(message, file=sys.stderr)
    sys.exit(REVIEW)


def git(*args):
    return subprocess.check_output(["git", *args])


PLATFORM_ARCH = "gitops/platform/ARCHITECTURE.md"


def snapshot(staged):
    # AGENTS.md is the only instruction file (ADR 0010). The patterns also catch any other
    # file that a supported tool would load, so that none can appear without owner review.
    paths = ["versions.yaml", "PROJECT.md", PLATFORM_ARCH, "AGENTS.md",
             *(f":(glob,icase)**/{name}" for name in ("AGENTS.md", "AGENTS.*.md", "CLAUDE.md", "CLAUDE.*.md",
                                                      ".cursorrules", ".claude/**", ".codex/**", ".cursor/**")),
             "docs/decisions/", ".agents/", "CONTRIBUTING.md", ".gitignore",
             "deployment/lib/guard.sh", "env.example", ".mcp.json"]
    options = ["--cached"] if staged else ["--cached", "--others", "--exclude-standard"]
    names = git("ls-files", "-z", *options, "--", *paths).decode().split("\0")
    result = {}
    for name in sorted(set(names) - {""}):
        path = Path(name)
        if name == ".claude/skills":
            if staged:
                if not git("ls-files", "-s", "--", name).startswith(b"120000 "):
                    sys.exit("Claude skills must link to the shared skills directory.")
                target = git("show", ":" + name).decode()
            elif path.is_symlink():
                target = os.readlink(path)
            else:
                sys.exit("Missing Claude skills link.")
            if target != "../.agents/skills":
                sys.exit("Unexpected Claude skills link.")
            data = target.encode()
        elif staged:
            data = git("show", ":" + name)
        elif path.is_symlink():
            sys.exit(f"Review required for symbolic link {name}")
        elif path.is_file():
            data = path.read_bytes()
        else:
            continue
        result[name] = hashlib.sha256(data).hexdigest()
    return result


def review(current, baseline, full):
    """Report review scope without changing the local baseline or hook."""
    try:
        approved = json.loads(baseline.read_text())
        if (not isinstance(approved, dict) or not {"PROJECT.md", "AGENTS.md"} <= approved.keys()
                or any(not isinstance(d, str) or not re.fullmatch(r"[0-9a-f]{64}", d)
                       for d in approved.values())):
            raise ValueError
    except (FileNotFoundError, ValueError):
        require_review("Missing or invalid local governance baseline. Full owner review required.\n"
                       + "\n".join(sorted(current)))

    # A baseline without these files gets a full review.
    full = full or not {"versions.yaml", PLATFORM_ARCH} <= approved.keys()
    if current == approved and not full:
        print(f"Governance check passed for {len(current)} protected files.")
        return

    # A partial baseline can exist while the founding files are being prepared.
    full = full or subprocess.run(["git", "rev-parse", "--verify", "--quiet", "HEAD"],
                                  stdout=subprocess.DEVNULL).returncode != 0
    lines = []
    for path in sorted(current.keys() | approved.keys()):
        if path not in approved:
            lines.append(f"Added     {path}")
        elif path not in current:
            lines.append(f"Removed   {path}")
        elif current[path] != approved[path]:
            lines.append(f"Modified  {path}")
        elif full:
            lines.append(f"Unchanged {path}")
    scope = "full protected set" if full else "changes since last acceptance"
    require_review(f"Project owner review required for {scope}\n" + "\n".join(lines))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--staged", action="store_true")
    mode.add_argument("--full-review", action="store_true", help="Request review of all protected files")
    mode.add_argument("--accept-reviewed", action="store_true", help="Project owner only")
    args = parser.parse_args()
    if Path(__file__).name == "pre-commit":
        args.staged = True
    if git("rev-parse", "--show-prefix").strip():
        sys.exit("Run from the root of rhai-demo.")
    # Every linked worktree reads the one baseline of the repository. Only the primary checkout can change it.
    shared = git("rev-parse", "--git-common-dir").decode().strip()
    baseline = Path(shared, "rhai-governance.json")
    current = snapshot(args.staged)
    if args.accept_reviewed and not args.staged:
        if git("rev-parse", "--git-dir").decode().strip() != shared:
            sys.exit("Only the owner accepts the baseline, and only in the primary checkout.")
        if "versions.yaml" not in current:
            sys.exit("Missing versions.yaml release catalog.")
        if not {"AGENTS.md", "PROJECT.md", PLATFORM_ARCH} <= current.keys():
            sys.exit("Missing project charter, Platform architecture or agent instructions.")
        hook = Path(git("rev-parse", "--git-path", "hooks/pre-commit").decode().strip())
        body = Path(__file__).read_text()
        if git("rev-parse", "--git-path", "hooks").decode().strip() != ".git/hooks":
            sys.exit("Custom or shared hook directory. Review integration first.")
        if hook.is_symlink() or (hook.exists() and not hook.read_text().startswith(
                "#!/usr/bin/env python3\n\"\"\"Check protected files against th")):
            sys.exit("Existing pre-commit hook found. Review hook integration first.")
        hook.parent.mkdir(parents=True, exist_ok=True)
        hook.write_text(body)
        hook.chmod(0o755)
        baseline.write_text(json.dumps(current, indent=2) + "\n")
        print(f"Recorded {len(current)} reviewed files locally.")
        return
    review(current, baseline, args.full_review)


if __name__ == "__main__":
    main()
