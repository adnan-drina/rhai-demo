# 0010 · Shared, tool-independent agent harness

**Status** — Accepted by the project owner on 2026-12-23 in the request to implement the day-one harness and ADRs 0008–0010.

**Last amended** — 2026-12-24. The owner approved validation levels based on risk.

## Context

Contributors use different coding tools. Duplicated instructions drift and can produce conflicting decisions about the same resource.

## Decision

Keep project authority in PROJECT.md, responsibilities in root and scoped AGENTS.md files, and reusable procedures, hooks and offline checks in `.agents/`. Tool-specific files only connect tools to shared behavior. Prefer checks for objective rules and human review for architecture.

Use official Red Hat guidance for the installed and proposed releases throughout the lifecycle. Keep project preferences distinct from vendor requirements. Add product skills and version checks as components acquire actual Git pins.

The harness validates offline at three levels. The change’s scope and risk select the level.

| Level | Coverage |
| --- | --- |
| Quick, the default | Governance, repository layout, decision records, links, syntax, component contracts, rendering and whitespace |
| Targeted | Quick and the regression suites or scenarios that the change affects |
| Full | Quick and every regression suite. Required for high-impact changes. |

[CONTRIBUTING.md](../../CONTRIBUTING.md#validation-levels) names the high-impact changes and the commands. Live validation is separate and proportional to the change. No level replaces release validation, the cluster guard, ownership checks, the lifecycle review or owner approval.

## Consequences

Keep every regression scenario reachable from the full level. Extend the existing suites instead of adding a framework.

New rules, skills, hooks and tool wiring require the project owner’s approval under [0007](0007-architectural-authority.md). Test the shared implementation and its wiring. A tool without hook support still follows the same review and cluster safety procedures.

[Current decisions and approval process](../../PROJECT.md)
