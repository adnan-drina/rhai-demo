---
name: agentskills-authoring
metadata:
  author: rhai-demo
  version: 1.0.1
  skill-group: Project
description: >
  Use when writing or revising a SKILL.md, its trigger description, frontmatter or supporting examples, or checking for overlapping skill triggers.
---

# Author a project skill

Follow the [Agent Skills specification](https://agentskills.io/specification) and [shared harness rules](../../README.md). Confirm the owner approved the new or changed procedure.

1. Identify a repeatable task where repository choices matter. Prefer extending one existing procedure if the same request would trigger both. Add a product skill when a real component and its Git pin exist.
2. Use `.agents/skills/<name>/SKILL.md` and the frontmatter of an adjacent skill. Match the directory name. Describe when to use the skill in at most 300 characters. Keep the body within 150 lines. Register it in root AGENTS.md.
3. Name the authoritative files, ordered procedure, review boundaries, pitfalls and evidence. Link official product sections at the pinned release. Keep transient incident details and duplicated pins out of the skill.
4. Compare three representative requests and two near misses against the descriptions alone. Resolve overlaps. Exercise one example and one failure. Run the quick [validation level](../../../CONTRIBUTING.md#validation-levels) and report the result.
