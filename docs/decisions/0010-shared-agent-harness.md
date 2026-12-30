# 0010 · Shared, tool-independent agent harness

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved protecting only what holds decisions, rules, security controls or their enforcement. The same day the owner approved the project charter at `docs/README.md` as the one protected README. On 2026-12-25 the owner approved a single `AGENTS.md` for the repository, and reducing the checks to light ones without test suites.

## Context

Contributors use different coding tools. Duplicated instructions drift and can produce conflicting decisions about the same resource. Every instruction that a tool loads also takes attention and context from the task.

## Decision

Keep one set of instructions, skills, hooks and checks for every tool. Tool-specific files only connect a tool to it.

> Maintain a single repository-level AGENTS.md by default. Introduce directory-specific agent instructions only when a distinct operational boundary or demonstrated need justifies them. Avoid duplicating architecture, documentation and procedures.

Each kind of guidance has one place:

| Guidance | Place |
| --- | --- |
| What every agent must do or never do, and which guide to read for a task | Root [AGENTS.md](../../AGENTS.md) |
| Decision rights and architecture | The [project charter](../README.md), the decision records and the [Platform architecture](../../gitops/platform/ARCHITECTURE.md) |
| How to build, deploy and demonstrate | The README of the directory and [CONTRIBUTING.md](../../CONTRIBUTING.md) |
| Repeatable specialist procedures | Skills in `.agents/skills/` |
| Objective rules | Checks in `.agents/tools/` and hooks |

A README explains how to carry out a rule. It never holds the only copy of a mandatory one, because an ordinary README is not protected and routine updates to it stay easy. **One README is the exception:** `docs/README.md` is the project charter. It holds decision rights, so the governance check protects it. For the same reason `CONTRIBUTING.md`, `env.example` and the skills for [documentation](../../.agents/skills/project-documentation-authoring/SKILL.md) and [pull request summaries](../../.agents/skills/prepare-pr-summary/SKILL.md) are not protected. They help with the work and hold no rule of their own. The root file names the guides explicitly, since tools do not load a README by themselves.

Another instruction file for agents in this project needs explicit owner approval and a justification, whatever its name or tool. The checks reject any that nobody approved.

Check objective rules automatically. Leave architecture to human review.

One command runs the light checks of the files in Git: structure, links, syntax, rendering and governance. They say nothing about how a product behaves. [ADR 0018](0018-pragmatic-engineering-and-lightweight-governance.md) says how that is validated. No check replaces the cluster guard, the lifecycle review or owner approval.

## Consequences

New rules, skills, hooks and tool wiring require the project owner’s approval under [0007](0007-architectural-authority.md). Try a changed hook or check once with an accepted and a refused example. A tool without hook support still follows the same review and cluster safety procedures.

[Current decisions and approval process](../README.md)
