# Demo walkthroughs

Which model should we run? Who can use it? How can it help us write code or investigate an outage?

Choose a question that matters to your audience. Each walkthrough shows how a team uses Red Hat products to answer it, step by step.

## Walkthrough catalog

Use the suggested order for a full presentation. You can also present any walkthrough on its own.

| Suggested order | Walkthrough | Question for the audience | What it shows | Builds on | Status |
| --- | --- | --- | --- | --- | --- |
| 1 | [Enterprise AI Platform](enterprise-ai-platform/README.md) | How can teams share a private model and keep control of their data? | Project access, then Qwen from the catalog through the registry to a private deployment and the Playground | [Platform](../gitops/platform/README.md), profile `openshift-ai-foundation` | Demonstrated. [Document grounding](enterprise-ai-platform/README.md#ground-the-answer-in-a-document) awaits a live check. |
| 2 | [Model evaluation and selection](model-evaluation/README.md) | Which of two model versions should we run, and how sure are we? | Speed, reasoning and coding results of two versions, and a decision that others can follow | [Platform](../gitops/platform/README.md), profile `openshift-ai-foundation` | Recorded comparison. [Steps 2, 3 and 8](model-evaluation/README.md#what-is-live-on-a-new-cluster) can also use live pages. |
| 3 | [Models-as-a-Service](models-as-a-service/README.md) | Is this model good enough for our developers, and can they use it within a budget? | The same model through restricted evaluation, a human decision, a developer’s request, its limit and the recorded usage | [Platform](../gitops/platform/README.md), profile `models-as-a-service` | [Demonstrated](models-as-a-service/README.md#fresh-environment). [Step 10](models-as-a-service/README.md#step-10--compare-private-and-external-models) shows discovery only. |
| 4 | [Enterprise AI Development](enterprise-development/README.md) | Can an assistant change our code without lowering our standard? | One change through a refused check, a correction and a human decision to the running service, with the tokens it used | [AI Development Platform](../gitops/solutions/ai-appdev/README.md) | Demonstrated |
| 5 | [AI Ops with OCP5](ai-ops/README.md) | Who authorizes a change to the cluster? | An investigation, a chart and a fix that a person approves | [AI Ops](../gitops/solutions/ai-ops/README.md) | [Demonstrated](ai-ops/README.md#rehearsal-record) |
| — | [Enterprise RAG](enterprise-rag/README.md) | Which policy informed the answer, and who could read it? | An answer traced to a document revision, a changed standard and a restricted identity | [Enterprise Data](../gitops/solutions/ai-data/README.md) | Planned |
| — | [Enterprise Agents](enterprise-agents/README.md) | Who can propose, review and accept a change? | A proposed change, a denied action, an independent review, a human decision and revoked access | [Agentic AI](../gitops/solutions/ai-agents/README.md) | Planned |

**Demonstrated** means the team completed the walkthrough on an earlier cluster. Rehearse on the target cluster before presenting. Update the status in this table only. In each walkthrough, distinguish live actions from recorded examples.

## Walkthrough style

Write each walkthrough in `demos/<scenario>/README.md`. Use the same structure and storytelling principles for every walkthrough. Show how Red Hat products work together to solve a business problem.

**Write the story for the audience.** Use four questions to shape the story. Weave the answers into the existing sections.

- **Enterprise concern.** Who faces the problem, and what is at stake?
- **Business objective.** What outcome does the organization need, and how will it measure success?
- **Value of integration.** What can the team do more easily when the products work together?
- **Red Hat positioning.** Which Red Hat message can the audience verify from what they see in the demo?

See [how to find and use Red Hat articles](../.agents/skills/project-documentation-authoring/SKILL.md#research-a-walkthrough).

Give people time to predict the result. Show what happened before you explain why. Use the next question to lead into the next scene.

**Write the instructions for the presenter.** Apply [Simplified Technical English](../CONTRIBUTING.md#simplified-technical-english) to the actions. Keep the conversation natural. Follow the happy path with one user, one feature and one visible outcome per scene. Make the text usable without the visuals.

Use synthetic data and test accounts. Keep approvals, data boundaries and stop conditions visible before the relevant action. Stop if a model or tool would send data to an unapproved destination. Put optional detail in presenter notes or a collapsed section.

Keep [validation and functional tests](../deployment/README.md#validate) separate from the presentation. Record test commands, results and required manual checks in the acceptance section. Keep rehearsal notes in the rehearsal record.

| Section | What to include |
| --- | --- |
| Title and audience | Name the demo and its audience. Keep dates and revisions in the evidence. |
| Why this matters | Open with the decision the audience faces and a concrete example. |
| What you'll do | Describe the outcome in one or two sentences. |
| Before you begin | Name the starting state, roles, synthetic inputs, permissions and prerequisites. Explain what data leaves the platform. Link setup and recovery to the owning guide. |
| Step 1 — Action or question | Choose a short action or a question worth answering. Name the role and project. Signal each change of user. Use **bold** for interface labels, `code` for resource names and blockquotes for the exact prompts. |
| What you should see | Point to the result on screen. Show the visual. If the result is surprising, ask the audience what might explain it. Distinguish the recorded result from what can vary in a live session. |
| Wrap-up | Return to the opening question. Describe the evidence, what remains unproven and how to leave the demo ready for another session. |
| References | Link the Red Hat articles that informed the story. For product behavior, link the owning component and release-specific documentation. Label illustrative upstream examples. |
| Next demo | Offer a related walkthrough or return to this index. Presentation order creates no deployment dependency. |

### Visuals and live evidence

Give each demonstrated step **one visual**, either a screenshot or a captioned GIF. For a planned step, describe the expected result and wait for a live run before adding a visual.

**Prepare the session**

1. Start each scenario in a fresh **Incognito** or **Private** session. For a second user, use another browser or a separate Guest profile. Two private windows in one browser can share a login.
2. For the **OpenShift Dev Spaces editor**, use a regular window in a dedicated browser profile. Private browsing can [prevent editor panels from loading](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/troubleshoot-con_troubleshooting_webview_loading_error).
3. Verify the cluster and sign-in page. Use the local `.env` to sign in without waiting for the owner. Read only the password for the scene’s account. Use `RHOAI_ADMIN_PASSWORD` for `ai-admin` or `RHOAI_DEVELOPER_PASSWORD` for `ai-developer`. Enter it privately. Keep credentials out of chat, logs, screenshots and Git.
4. Confirm the user and project before rehearsal or capture. If anything is uncertain, credentials are missing or sign-in fails, pause the scene and report the problem. Never substitute a more privileged account.
5. Select **dark mode** where available. Otherwise, keep the product’s native appearance. Keep the viewport, zoom and theme consistent.

**Capture one step at a time.** Decide what the visual should show. Perform the step live. Capture, process and review the result before moving on. Keep an existing capture if it still shows the right result. Record any missing evidence. Never simulate a result.

- Use a **screenshot** for a visible state, such as [Qwen ready in Private models](enterprise-ai-platform/README.md#step-4--check-the-project-boundary). Name the role and project so readers know whose view they are seeing.
- Use a **short, captioned GIF** for a sequence, such as [finding a model in AI hub](enterprise-ai-platform/README.md#step-3--follow-one-model-through-ai-hub). Use real frames in order and give each caption time to read. Put the animation in a collapsed `<details>` block with a descriptive summary so readers can choose when to view it.
- Capture only the relevant view. Frame the active tab around the feature and its outcome. Keep login, key creation, diagnostics, negative tests and validation output off screen. Preserve real responses, including model mistakes, and explain their limits. Keep addresses, tokens, credentials, private data, chat history and raw traces out of every frame. Show only prompts explicitly approved for the demo. Treat generated claims as unverified.
- Place the visual directly after **What you should see**. Use descriptive alt text and a relative link into the walkthrough’s own `media/` directory. Use exact product labels in the caption. Explain what the user accomplished.
- Record the date, deployed revision and observed result in the walkthrough. A visible deployment can confirm its displayed status. Only a request tests whether a particular user can call it. Record untested roles and actions separately and keep owner acceptance explicit.

When you finish, close only the sessions you opened for the demo.
