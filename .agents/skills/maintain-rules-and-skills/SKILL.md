---
name: maintain-rules-and-skills
metadata:
  author: rhai-demo
  version: 1.1.1
  skill-group: Project
description: >
  Use when adding, changing or retiring project instructions, agent skills, tool wiring, command hooks or governance checks.
---

# Maintain the shared harness

Read [PROJECT.md](../../../PROJECT.md), decisions 0007 and 0010 and the [harness map](../../README.md). Check owner authorization before changing protected behavior.

1. Put decision rights in PROJECT.md and current architectural decisions in numbered ADRs. Git preserves the history. Keep frequent, costly constraints in AGENTS.md. Put directory-specific constraints in the nearest scoped file and link it from the root.
2. Put repeatable procedures in skills. For a new skill, use [agentskills-authoring](../agentskills-authoring/SKILL.md). Keep user guidance in the README or contribution guide.
3. Use a checker for objective file rules and a hook for actions that must stop before execution. Maintain shared code once. Add a positive and negative test plus a wiring check for each blocking hook.
4. Check whether new bridge files are protected by the governance checker and tracked by Git. Never change approval scope indirectly. Follow [ADR 0007](../../../docs/decisions/0007-architectural-authority.md) when amending, creating or retiring an ADR. Require explicit owner approval and keep retired numbers reserved.
5. Use the quick [validation level](../../../CONTRIBUTING.md#validation-levels) for instructions and skills. Use the `harness` suite while changing a check or hook, and the full level once when it is finished. Test any baseline changes in a disposable Git fixture. Report protected changes for human review and leave the real baseline untouched.
