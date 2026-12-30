# Agent harness

The [project charter](../docs/README.md) sets decision rights. Start each task with [AGENTS.md](../AGENTS.md), the only instruction file. It names the guide and the skill for each kind of work. Keep this directory as the single source for repeatable procedures and checks.

| Path | Role |
| --- | --- |
| [skills/](skills/) | Shared task instructions, including architecture and lifecycle review |
| [hooks/](hooks/) | Shell command guard for supported agent clients |
| [tools/](tools/) | Light checks of the files in Git and the owner-reviewed governance baseline checker |

## Tool setup

Open this repository as a separate project. Review any hook or server trust prompts before enabling integrations. The [Codex](../.codex/hooks.json) and [Claude Code](../.claude/settings.json) configurations point to the same guard. Claude’s skills link points to the shared directory. Tools without discovery should use the root skill links.

The [project MCP configuration](../.mcp.json) and [Cursor configuration](../.cursor/mcp.json) point to the Red Hat documentation server. Authenticate interactively in the client. Never commit tokens. Use `redhat_docs_search` to locate material and `redhat_docs_fetch` to read the section at the selected version. If unavailable, open the official sources in [CONTRIBUTING.md](../CONTRIBUTING.md#platform-lifecycle) and identify any unverified details.

## Local checks and live access

[check-harness.sh](tools/check-harness.sh) runs all light checks in seconds and without a cluster: [the repository structure](tools/check-structure.rb) with its links, syntax, the [component check](../deployment/commands/check-components.sh), which renders every component, and governance. Products are validated by [deploying them](../CONTRIBUTING.md#validation). The [owner approval procedure](../docs/README.md#changing-a-decision) applies even when these checks pass.

Before live work, the operator configures this checkout’s ignored `.env` from [env.example](../env.example) and selects the intended login outside the agent. Set the complete API server URL in `OPENSHIFT_API_URL` and the exact username in `OPENSHIFT_ADMIN_USER`. Every clone needs its own file. A worktree gets none, because [live work](../CONTRIBUTING.md#work-in-parallel) runs in the primary checkout. Keep the existing login unchanged between checks and commands. From the root, run the following in the same shell as the intended operation.

```bash
source deployment/lib/guard.sh && load_env && check_oc_logged_in
```

Continue only on success. Use an explicit namespace. The tool hook checks recognized direct CLI commands and `deployment/deploy.sh` and rejects target overrides. It cannot inspect every wrapper or expansion. Scripts must perform their own checks. No login probe runs at session start. The [decision rights](../docs/README.md#who-decides) remain separate.
