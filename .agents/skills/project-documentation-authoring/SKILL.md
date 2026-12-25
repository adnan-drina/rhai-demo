---
name: project-documentation-authoring
metadata:
  author: rhai-demo
  version: 1.0.1
  skill-group: Project
description: >
  Use when changing the project README, a component guide, lifecycle evidence, a demo walkthrough or the backlog.
---

# Write project documentation

Check [the architecture](../../../PROJECT.md) for intent and Git for implemented state. If they conflict, report the discrepancy to the owner. Write each subject in its [authoritative source](../../../PROJECT.md#authoritative-sources) and link to it elsewhere.

- Keep project positioning and demo outcomes in the README. Keep each walkthrough in its demo. Show the audience, action, visible outcome and which data leaves the platform.
- Follow [component documentation](../../../CONTRIBUTING.md#component-documentation) in a component README. Use the [lifecycle review](../../../CONTRIBUTING.md#platform-lifecycle) to source current and proposed versions, support windows and procedures. Cite the section matching the release.
- Label previews, upstream examples and untested behavior. A blog supports positioning. A deployed claim needs evidence from the target environment.
- Put limitations, workarounds and removal conditions in [BACKLOG.md](../../../BACKLOG.md). Keep temporary plans and run evidence out of the repository.
- Update the existing guides in the same change as behavior. Inspect referenced manifests and scripts, and run the quick [validation level](../../../CONTRIBUTING.md#validation-levels), which checks relative links. Reuse verified product evidence that is already recorded. Only report tests actually performed.
