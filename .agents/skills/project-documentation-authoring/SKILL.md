---
name: project-documentation-authoring
metadata:
  author: rhai-demo
  version: 1.1.0
  skill-group: Project
description: >
  Use when changing the project README, a component guide, lifecycle evidence, a demo walkthrough or the backlog.
---

# Write project documentation

Check [the architecture](../../../docs/README.md) for intent and Git for implemented state. If they conflict, report the discrepancy to the owner. Write each subject in its [authoritative source](../../../docs/README.md#authoritative-sources) and link to it elsewhere.

- Follow the [writing guidance](../../../CONTRIBUTING.md#simplified-technical-english). Rewrite only what you change.
- Keep project positioning and demo outcomes in the README. Keep each walkthrough in its demo. Show the audience, action, visible outcome and which data leaves the platform.
- Follow [component documentation](../../../CONTRIBUTING.md#component-documentation) in a component README. Use the [lifecycle review](../../../CONTRIBUTING.md#platform-lifecycle) to source current and proposed versions, support windows and procedures. Cite the section matching the release.
- Label previews, upstream examples and untested behavior. A deployed claim needs evidence from the target environment.
- Put limitations, workarounds and removal conditions in [docs/BACKLOG.md](../../../docs/BACKLOG.md). Keep temporary plans and run evidence out of the repository.
- Update the existing guides in the same change as behavior. Inspect referenced manifests and scripts, and run the [light checks](../../../CONTRIBUTING.md#validation), which include relative links. Reuse verified product evidence that is already recorded. Only report tests actually performed.

## Research a walkthrough

Use the [four questions in the walkthrough guide](../../../demos/README.md#walkthrough-style) when you write or revise a demo story.

1. Read the walkthrough and its references. Search for the enterprise concern as well as the product terms. For MaaS, try “shadow AI” and “showback” alongside “model access” and “token quotas”.
2. If you have access to `rh-brain`, start with the wiki index. Follow related topics to the source notes. Check their caveats. Without wiki access, search Red Hat Developer and the Red Hat Blog directly.
3. Read the original articles. Two to four are usually enough. Adapt a customer problem, example or question to the people and actions in this demo. Link to the public articles. Keep private notes and local paths out of the walkthrough.
4. Check the message against the implementation and recorded evidence. For product behavior, use the Red Hat documentation MCP for the target release. For example, a usage chart can show token consumption. A claim about savings needs separate cost evidence.
