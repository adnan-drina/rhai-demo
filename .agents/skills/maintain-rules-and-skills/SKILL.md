---
name: maintain-rules-and-skills
metadata:
  author: rhai-demo
  version: 1.3.0
  skill-group: Project
description: >
  Use when adding, changing or retiring project instructions, agent skills, tool wiring, command hooks or governance checks.
---

# Maintain the shared harness

Read the [project charter](../../../docs/README.md), decisions 0007 and 0010 and the [harness map](../../README.md). Check owner authorization before changing protected behavior.

1. Put decision rights in docs/README.md and current architectural decisions in numbered ADRs. Git preserves the history. Keep only what every agent must do or never do in the root AGENTS.md, together with the routing to the guides. It is the only instruction file, and another one needs owner approval under ADR 0010. Put how-to guidance in the README of the directory, never the only copy of a mandatory rule.
2. Put repeatable procedures in skills. For a new skill, use [agentskills-authoring](../agentskills-authoring/SKILL.md). Before you remove a rule, name the protected file or check that still holds it.
3. Use a checker for objective file rules and a hook for actions that must stop before execution. Maintain shared code once. Add neither where a product or an existing check already does the work.
4. Check whether new bridge files are protected by the governance checker and tracked by Git. Never change approval scope indirectly. Follow [ADR 0007](../../../docs/decisions/0007-architectural-authority.md) when amending, creating or retiring an ADR. Require explicit owner approval and keep retired numbers reserved.
5. Run the [light checks](../../../CONTRIBUTING.md#validation). Try a changed hook or check once by hand, with one input that it must accept and one that it must refuse. Write no test suite for it. Report protected changes for human review and leave the baseline untouched.
