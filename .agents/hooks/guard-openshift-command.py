#!/usr/bin/env python3
"""Check common agent shell commands. Live scripts also enforce their own guard."""

import json
import re
import shlex
import subprocess
import sys
from pathlib import Path
from typing import Any, Iterable

ROOT = Path(__file__).resolve().parents[2]
COMMAND_KEYS = {"cmd", "command", "shellCommand", "shell_command"}
# deploy.sh is the only command. The others are its parts, and the names of the checkout before the restructuring.
# Help and the preflight run without a login, because the preflight reports a missing one itself.
LIVE = re.compile(
    r"(?:^|[\s;&|(`])(?!(?:\S*/)?deployment/tests/regression/[\w-]+\.sh\b)(?:[^\s;&|]*/)?"
    r"(?:(?:oc|kubectl)\s+(?!kustomize\b|version\s+--client\b)"
    r"|deploy\.sh\b(?!\s+(?:help|preflight)\b)|(?:validate|bootstrap)\.sh\b"
    r"|commands/(?:apply|apply-stages|gpu|status|step|validate-bootstrap)\.sh\b)"
)
OVERRIDE = re.compile(r"(?:^|\s)(?:KUBECONFIG=|--(?:kubeconfig|context|cluster|user|server|token|as|as-group)(?:=|\s)|-s(?:=|\s))")

HEREDOC_BODY = re.compile(r"<<-?\s*['\"](\w+)['\"]\s*\n.*?^\s*\1\s*$", re.M | re.S)
HEREDOC = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\1")
# Options before the Git subcommand that take a separate value.
GIT_VALUE_OPTIONS = {"-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env"}


def git_invocations(text: str) -> Iterable[list[str]]:
    """Recognize direct Git calls, including quoted arguments and shell lists."""
    delimiter = ""
    for line in text.replace("\\\n", "").splitlines():
        if delimiter:
            if line.strip() == delimiter:
                delimiter = ""
            continue
        heredoc = HEREDOC.search(line)
        if heredoc:
            delimiter = heredoc.group(2)
        if "git" not in line:
            continue
        lexer = shlex.shlex(line, posix=True, punctuation_chars=";&|()")
        lexer.whitespace_split = True
        words = []
        try:
            for word in lexer:
                if re.fullmatch(r"[;&|()]+", word):
                    yield from git_args(words)
                    words = []
                else:
                    words.append(word)
        except ValueError:
            pass  # Keep complete tokens before a multiline quote.
        yield from git_args(words)


def git_args(words: list[str]) -> Iterable[list[str]]:
    for i, word in enumerate(words):
        if word == "git" or word.endswith("/git"):
            args = words[i + 1:]
            while args and args[0].startswith("-"):
                args = args[2 if args[0] in GIT_VALUE_OPTIONS else 1:]
            if args:
                yield args
            return


def git_options(command: str, params: list[str]):
    # Short options such as -m consume the rest of the token or the next
    # argument. In -sm"notes", only -s and -m are flags.
    short_values = {"commit": "mFcCt", "tag": "mFu", "push": "o"}.get(command, "")
    long_values = {
        "commit": {"--message", "--file", "--reuse-message", "--reedit-message", "--template"},
        "tag": {"--message", "--file", "--local-user"},
        "push": {"--push-option", "--receive-pack", "--exec", "--recurse-submodules"},
    }
    options = set()
    positional = []
    remaining = iter(params)
    for arg in remaining:
        if arg == "--":
            positional.extend(remaining)
            break
        if arg.startswith("--"):
            name, equals, value = arg.partition("=")
            options.add(name)
            if command == "push" and name == "--repo":
                positional.insert(0, value if equals else next(remaining, ""))
            elif not equals and name in long_values.get(command, ()):
                next(remaining, None)
        elif arg.startswith("-") and arg != "-":
            for i, letter in enumerate(arg[1:], 1):
                options.add("-" + letter)
                if letter in short_values:
                    if i == len(arg) - 1:
                        next(remaining, None)
                    break
        else:
            positional.append(arg)
    return options, positional


def git_guard(args: list[str]) -> None:
    command, *params = args
    options, positional = git_options(command, params)
    if command == "commit" and options & {"-s", "--signoff"}:
        block("Leave sign-off to the human reviewer.")
    if (command == "commit" and options & {"-n", "--no-verify"}
            or command == "push" and "--no-verify" in options):
        block("Do not bypass Git hooks.")
    if command == "push":
        # Git also accepts "tag <name>" as one refspec.
        refs = positional[2:] if positional[1:2] == ["tag"] else positional[1:]
        if (options & {"-f", "--force", "--force-with-lease", "--force-if-includes", "--mirror"}
                or any(ref.startswith("+") for ref in refs)):
            block("Force-pushing any ref is prohibited.")
        if (options & {"-d", "--delete", "--prune", "--all", "--branches", "--tags", "--follow-tags"}
                or not positional or not positional[0] or len(refs) != 1 or not refs[0]
                or refs[0].startswith(":") or "*" in refs[0]):
            block("Name the remote and exactly one approved ref. Leave remote deletions to the owner.")
    if command == "tag" and options & {"-f", "--force", "-d", "--delete"}:
        block("Do not replace or delete tags.")
    if (command == "reset" and "--hard" in options
            or command == "clean" and not options & {"-n", "--dry-run", "-h", "--help"}
            or command == "branch" and options & {"-D", "--force", "-f"}):
        block("Preserve local work. Review changes and use non-destructive Git commands.")


def command_values(value: Any) -> Iterable[str]:
    if isinstance(value, dict):
        for key, item in value.items():
            if key in COMMAND_KEYS and isinstance(item, str):
                yield item
            else:
                yield from command_values(item)
    elif isinstance(value, list):
        for item in value:
            yield from command_values(item)


def block(reason):
    print(reason, file=sys.stderr)
    sys.exit(2)


def main():
    try:
        text = "\n".join(command_values(json.load(sys.stdin)))
    except ValueError:
        block("Invalid agent hook input.")
    if not text or text.lstrip().startswith("*** Begin Patch"):
        return
    for args in git_invocations(text):
        git_guard(args)
    if not LIVE.search(HEREDOC_BODY.sub("", text)):
        return
    if OVERRIDE.search(text):
        block("Use the verified OpenShift context without inline target or identity overrides.")
    try:
        subprocess.run(["bash", "-c", "source deployment/lib/guard.sh && load_env && check_oc_logged_in"],
                       cwd=ROOT, timeout=20, check=True, stdout=subprocess.DEVNULL)
    except (OSError, subprocess.SubprocessError):
        block("OpenShift command blocked. Check this checkout’s .env and active login.")


if __name__ == "__main__":
    main()
