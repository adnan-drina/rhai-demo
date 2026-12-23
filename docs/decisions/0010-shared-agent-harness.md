# 0010 · Shared, tool-independent agent harness

**Status** — Accepted by the project owner on 2026-12-23 in the request to implement the day-one harness and ADRs 0008–0010.

## Context

Contributors use different coding tools. Duplicated instructions drift and can produce conflicting decisions about the same resource.

## Decision

Keep project authority in PROJECT.md, responsibilities in root and scoped AGENTS.md files, and reusable procedures, hooks and offline checks in `.agents/`. Tool-specific files only connect tools to shared behavior. Prefer checks for objective rules and human review for architecture.

Use official Red Hat guidance for the installed and proposed releases throughout the lifecycle. Keep project preferences distinct from vendor requirements. Add product skills and version checks as components acquire actual Git pins.

## Consequences

New rules, skills, hooks and tool wiring require the project owner’s approval under [0007](0007-architectural-authority.md). Test the shared implementation and its wiring. A tool without hook support still follows the same review and cluster safety procedures.

[Current decisions and approval process](../../PROJECT.md)
