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
# deploy.sh is the only command. The others are its parts.
# Help and the preflight run without a login, because the preflight reports a missing one itself.
LIVE = re.compile(
    r"(?:^|[\s;&|(`])(?:[^\s;&|]*/)?"
    r"(?:(?:oc|kubectl)\s+(?!kustomize\b|version\s+--client\b)"
    r"|deploy\.sh\b(?!\s+(?:help|preflight)\b)|(?:validate|bootstrap)\.sh\b"
    r"|commands/(?:apply|gpu|qualify|status|step|validate-bootstrap)\.sh\b)"
)
OVERRIDE = re.compile(r"(?:^|\s)(?:KUBECONFIG=|--(?:kubeconfig|context|cluster|user|server|token|as|as-group)(?:=|\s)|-s(?:=|\s))")

HEREDOC_BODY = re.compile(r"<<-?\s*(['\"]?)(\w+)\1[^\n]*\n.*?^\s*\2\s*$", re.M | re.S)
QUOTED_HEREDOC = re.compile(r"<<-?\s*['\"](\w+)['\"]\s*\n.*?^\s*\1\s*$", re.M | re.S)
COMMENT_LINE = re.compile(r"^\s*#.*$", re.M)  # An apostrophe there would look like an open quote.
# Options before the Git subcommand that take a separate value.
GIT_VALUE_OPTIONS = {"-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env"}


def git_invocations(text: str) -> Iterable[list[str]]:
    """The arguments of each direct Git call. A quoted text such as a commit message stays one word."""
    text = COMMENT_LINE.sub("", HEREDOC_BODY.sub("", text.replace("\\\n", "")))
    lexer = shlex.shlex(text, posix=True, punctuation_chars=";&|()\n")
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    words = []
    try:
        for word in lexer:
            if word.strip(";&|()\n"):
                words.append(word)
            else:
                yield words
                words = []
    except ValueError:
        pass  # An open quote. What came before it is complete.
    yield words


def git_guard(words: list[str]) -> None:
    calls = [i for i, word in enumerate(words) if word == "git" or word.endswith("/git")]
    if not calls:
        return
    args = words[calls[0] + 1:]
    while args and args[0].startswith("-"):
        args = args[2 if args[0] in GIT_VALUE_OPTIONS else 1:]
    if not args:
        return
    command, *params = args
    long = {word.partition("=")[0] for word in params if word.startswith("--")}
    # Short options can be combined. A value can follow -m, -F and the like in the same word.
    short = {letter for word in params if re.match(r"-[A-Za-z]", word) for letter in re.split(r"[mFCcuot]", word[1:])[0]}
    refs = [word for word in params if not word.startswith("-")]
    if command == "commit" and ("s" in short or "--signoff" in long):
        block("Leave sign-off to the human reviewer.")
    if "--no-verify" in long and command in {"commit", "push"} or command == "commit" and "n" in short:
        block("Do not bypass Git hooks.")
    if command == "push":
        if "f" in short or long & {"--force", "--force-with-lease", "--force-if-includes", "--mirror"} or any(ref.startswith("+") for ref in refs):
            block("Force-pushing any ref is prohibited.")
        if ("d" in short or long & {"--delete", "--prune", "--all", "--branches", "--tags", "--follow-tags"}
                or len(refs) != 2 or refs[1].startswith(":") or "*" in refs[1]):
            block("Name the remote and exactly one approved ref. Leave remote deletions to the owner.")
    if command == "tag" and (short & {"f", "d"} or long & {"--force", "--delete"}):
        block("Do not replace or delete tags.")
    if (command == "reset" and "--hard" in long
            or command == "clean" and not ("n" in short or long & {"--dry-run", "--help"})
            or command == "branch" and (short & {"D", "f"} or "--force" in long)):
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
    for words in git_invocations(text):
        git_guard(words)
    if not LIVE.search(QUOTED_HEREDOC.sub("", text)):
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
