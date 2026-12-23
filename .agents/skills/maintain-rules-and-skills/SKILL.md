---
name: maintain-rules-and-skills
metadata:
  author: rhai-demo
  version: 1.0.0
  skill-group: Project
description: >
  Use when adding, changing or retiring project instructions, agent skills, tool wiring, command hooks or governance checks.
---

# Maintain the shared harness

Read [PROJECT.md](../../../PROJECT.md), decisions 0007 and 0010 and the [harness map](../../README.md). Check owner authorization before changing protected behavior.

1. Put decision rights in PROJECT.md and history in numbered records. Keep frequent, costly constraints in AGENTS.md. Put directory-specific constraints in the nearest scoped file and link it from the root.
2. Put repeatable procedures in skills. For a new skill, use [agentskills-authoring](../agentskills-authoring/SKILL.md). Keep user guidance in the README or contribution guide.
3. Use a checker for objective file rules and a hook for actions that must stop before execution. Maintain shared code once. Add a positive and negative test plus a wiring check for each blocking hook.
4. Check whether new bridge files are protected by the governance checker and tracked by Git. Never change approval scope indirectly. Keep existing accepted ADRs intact.
5. Run the checks in [CONTRIBUTING.md](../../../CONTRIBUTING.md#work-and-review). Test any baseline changes in a disposable Git fixture. Report protected changes for human review and leave the real baseline untouched.
