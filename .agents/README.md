# Agent harness

[PROJECT.md](../PROJECT.md) sets decision rights. Start each task with [AGENTS.md](../AGENTS.md), the only instruction file. It names the guide and the skill for each kind of work. Keep this directory as the single source for repeatable procedures and checks.

| Path | Role |
| --- | --- |
| [skills/](skills/) | Shared task instructions, including architecture and lifecycle review |
| [hooks/](hooks/) | Shell command guard for supported agent clients |
| [tools/](tools/) | Offline harness checks and the owner-reviewed governance baseline checker |

## Tool setup

Open this repository as a separate project. Review any hook or server trust prompts before enabling integrations. The [Codex](../.codex/hooks.json) and [Claude Code](../.claude/settings.json) configurations point to the same guard. Claude’s skills link points to the shared directory. Tools without discovery should use the root skill links.

The [project MCP configuration](../.mcp.json) and [Cursor configuration](../.cursor/mcp.json) point to the Red Hat documentation server. Authenticate interactively in the client. Never commit tokens. Use `redhat_docs_search` to locate material and `redhat_docs_fetch` to read the section at the selected version. If unavailable, open the official sources in [CONTRIBUTING.md](../CONTRIBUTING.md#platform-lifecycle) and identify any unverified details.

## Local checks and live access

[check-harness.sh](tools/check-harness.sh) validates offline at three [levels](../CONTRIBUTING.md#validation-levels). Quick is the default and takes seconds. It covers governance and [the repository structure](tools/check-structure.rb). The `harness` suite tests the guard, the governance checker, the structure rules and the levels in disposable checkouts. Suites run one after another, because each already uses most of the processor. The [owner approval procedure](../PROJECT.md#changing-a-decision) applies even when the offline tests pass.

Before live work, the operator configures this checkout’s ignored `.env` from [env.example](../env.example) and selects the intended login outside the agent. Set the complete API server URL in `OPENSHIFT_API_URL` and the exact username in `OPENSHIFT_ADMIN_USER`. Every clone needs its own file. Keep the existing login unchanged between checks and commands. From the root, run the following in the same shell as the intended operation.

```bash
source deployment/lib/guard.sh && load_env && check_oc_logged_in
```

Continue only on success. Use an explicit namespace. The tool hook checks recognized direct CLI commands and `deployment/deploy.sh` and rejects target overrides. It cannot inspect every wrapper or expansion. Scripts must perform their own checks. No login probe runs at session start. Human authorization for sensitive operations remains separate.
