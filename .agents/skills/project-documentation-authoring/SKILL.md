---
name: project-documentation-authoring
metadata:
  author: rhai-demo
  version: 1.3.0
  skill-group: Project
description: >
  Use when changing the project README, a component guide, lifecycle evidence, a demo walkthrough or the backlog.
---

# Write project documentation

Check [the architecture](../../../docs/README.md) for intent and Git for implemented state. If they conflict, report the discrepancy to the owner. Write each subject in its [authoritative source](../../../docs/README.md#authoritative-sources) and link to it elsewhere.

- Follow the [writing guidance](../../../CONTRIBUTING.md#simplified-technical-english). Rewrite only what you change.
- Keep project positioning and demo outcomes in the README. Keep each walkthrough in its demo. Record validation and acceptance in the owning platform, solution or component guide.
- Follow [component documentation](../../../CONTRIBUTING.md#component-documentation) in a component README. Use the [lifecycle review](../../../CONTRIBUTING.md#platform-lifecycle) to source current and proposed versions, support windows and procedures. Cite the section matching the release.
- Label previews, upstream examples and untested behavior. A deployed claim needs evidence from the target environment.
- Put limitations, workarounds and removal conditions in [docs/BACKLOG.md](../../../docs/BACKLOG.md). Keep temporary plans and run evidence out of the repository.
- Update the existing guides in the same change as behavior. Inspect referenced manifests and scripts, and run the [light checks](../../../CONTRIBUTING.md#validation), which include relative links. Reuse verified product evidence that is already recorded. Only report tests actually performed.

## Research a walkthrough

Use the [four questions and structure](../../../demos/README.md#walkthrough-style) to write for the person using the product. Follow [Enterprise AI Platform](../../../demos/enterprise-ai-platform/README.md) as the reference example.

1. Read the walkthrough and identify its main component. What does the reader need to decide? Compare nearby walkthroughs so that each explores a distinct problem.
2. In `rh-brain`, start with the wiki index. Search by component, related features and customer concerns. Follow the source notes to the original Red Hat articles. If the wiki is unavailable, search Red Hat Developer and the Red Hat Blog directly.
3. Read the most relevant articles and their caveats. Identify the customer problem, how Red Hat positions the component and the outcome a reader can observe. Adapt the example to the demo. Link to the public articles. Keep private notes and local paths out of the walkthrough.
4. Match the catalog question, opening and conclusion to the same decision. Check each claim against the implementation and recorded evidence. Use the Red Hat documentation MCP for release-specific behavior. Local inference alone cannot establish regulatory compliance.
5. For **How it works**, trace one example through the component guides. Check who handles the data and who enforces permissions. Include only the parts that help the reader understand the steps. Distinguish the recorded setup from a planned design.
6. Address the reader directly. Follow the [walkthrough style](../../../demos/README.md#walkthrough-style). At first use, explain the component’s role in the reader’s task. Ground the explanation in Red Hat documentation or an article found in `rh-brain`. Connect it to an action or a visible result. At each role change, tell the reader what they can do and where their data goes.
7. Read the walkthrough once without a cluster. Can you follow the decision using the text and visuals? Then check that someone with access can follow the same steps. Distinguish recorded results from live actions. Keep preparation, rehearsal and test records out of the story.
