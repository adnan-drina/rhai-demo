# 0010 · Shared, tool-independent agent harness

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved a single `AGENTS.md` for the repository, and leaving validation levels and commands to CONTRIBUTING.md.

## Context

Contributors use different coding tools. Duplicated instructions drift and can produce conflicting decisions about the same resource. Every instruction that a tool loads also takes attention and context from the task.

## Decision

Keep one set of instructions, skills, hooks and checks for every tool. Tool-specific files only connect a tool to it.

> Maintain a single repository-level AGENTS.md by default. Introduce directory-specific agent instructions only when a distinct operational boundary or demonstrated need justifies them. Avoid duplicating architecture, documentation and procedures.

Each kind of guidance has one place:

| Guidance | Place |
| --- | --- |
| What every agent must do or never do, and which guide to read for a task | Root [AGENTS.md](../../AGENTS.md) |
| Decision rights and architecture | [PROJECT.md](../../PROJECT.md), the decision records and the [Platform architecture](../../gitops/platform/ARCHITECTURE.md) |
| How to build, deploy and demonstrate | The README of the directory and [CONTRIBUTING.md](../../CONTRIBUTING.md) |
| Repeatable specialist procedures | Skills in `.agents/skills/` |
| Objective rules | Checks in `.agents/tools/` and hooks |

A README explains how to carry out a rule. It never holds the only copy of a mandatory one, because READMEs are not protected and routine updates to them stay easy. The root file names the guides explicitly, since tools do not load a README by themselves.

Another instruction file for agents in this project needs explicit owner approval and a justification, whatever its name or tool. The checks reject any that nobody approved.

Check objective rules automatically. Leave architecture to human review.

Validate offline in proportion to the scope and risk of a change. [CONTRIBUTING.md](../../CONTRIBUTING.md#validation-levels) defines the levels. Live validation is separate. No level replaces release validation, the cluster guard, ownership checks, the lifecycle review or owner approval.

## Consequences

Every regression scenario stays reachable from the most complete level. Extend the existing suites instead of adding a framework.

New rules, skills, hooks and tool wiring require the project owner’s approval under [0007](0007-architectural-authority.md). Test the shared implementation and its wiring. A tool without hook support still follows the same review and cluster safety procedures.

[Current decisions and approval process](../../PROJECT.md)
