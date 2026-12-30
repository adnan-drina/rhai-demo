# Demo walkthroughs

Where does a prompt go? How do you know a model is worth deploying? Can you trust an AI assistant’s diagnosis of an outage?

Choose a question you face at work. Follow the steps in your own environment or explore the screenshots and recordings to see how each team makes its decision.

## Walkthrough catalog

Start with [Enterprise AI Platform](enterprise-ai-platform/README.md) for the full story, or go straight to the task you want to explore.

| Suggested order | Walkthrough | Your question | What it shows | Builds on | Status |
| --- | --- | --- | --- | --- | --- |
| 1 | [Enterprise AI Platform](enterprise-ai-platform/README.md) | Where does my prompt go, and what does the platform store? | Private inference on OpenShift AI, project permissions, model provenance and what a trace records | [Platform](../gitops/platform/README.md), profile `openshift-ai-foundation` | Demonstrated. [Document grounding](enterprise-ai-platform/README.md#ground-the-answer-in-a-document) awaits a live check. |
| 2 | [Model evaluation and selection](model-evaluation/README.md) | Does a different model version improve coding enough to justify the switch? | Speed tests in EvalHub, coding results in MLflow and a scoring error that changes the picture | [Platform](../gitops/platform/README.md), profile `openshift-ai-foundation` | Recorded comparison. [Steps 2, 3 and 8](model-evaluation/README.md#what-is-live-on-a-new-cluster) can also use live pages. |
| 3 | [Models-as-a-Service](models-as-a-service/README.md) | How can developers get self-service access to a model within a token budget? | MaaS subscriptions, API keys, a developer’s first request and usage by subscription | [Platform](../gitops/platform/README.md), profile `models-as-a-service` | [Demonstrated](../gitops/platform/components/models-as-a-service/README.md#fresh-environment). [Step 10](models-as-a-service/README.md#step-10--compare-private-and-external-models) shows discovery only. |
| 4 | [Enterprise AI Development](enterprise-development/README.md) | Can I use a coding assistant while protecting source code and keeping our review process? | A change in Dev Spaces, a failed pipeline check, a correction and a maintainer’s decision | [AI Development Platform](../gitops/solutions/ai-appdev/README.md) | Demonstrated |
| 5 | [AI Ops with OCP5](ai-ops/README.md) | Should I roll back if customers can’t reach a service but its pods are ready? | A Lightspeed diagnosis, a chart and the evidence you need before approving a fix | [AI Ops](../gitops/solutions/ai-ops/README.md) | [Demonstrated](../gitops/solutions/ai-ops/README.md#walkthrough-evidence) |
| — | [AI Security](ai-security/README.md) | Can we reduce unsafe replies without blocking useful ones? | A pipeline that compares the same Garak checks on Qwen with and without NeMo Guardrails | [Enterprise Data](../gitops/solutions/ai-data/README.md#planned-checks-for-ai-security) | Planned |
| — | [Enterprise RAG](enterprise-rag/README.md) | Can I trace an answer to the current policy and protect restricted documents? | A policy change, the passage behind the answer and what another user can retrieve | [Enterprise Data](../gitops/solutions/ai-data/README.md) | Planned |
| — | [Enterprise Agents](enterprise-agents/README.md) | How do I keep an agent’s review independent of the author’s work? | Separate identities and tools, a human decision and withdrawal of permissions | [Agentic AI](../gitops/solutions/ai-agents/README.md) | Planned |

**Demonstrated** means the team completed the walkthrough on an earlier cluster. Your projects, data and results may differ.

## Walkthrough style

**Write for the person using the product.** A reader should be able to follow the walkthrough alone, with or without a cluster. Use [Enterprise AI Platform](enterprise-ai-platform/README.md) as the reference example.

Identify the main Red Hat product or component. Find the enterprise problem it helps solve. Start with a decision your reader faces and use these four questions to shape the story.

- **Enterprise concern.** What problem does the reader face, and what is at stake?
- **Business objective.** What would a successful outcome look like?
- **Value of integration.** What becomes easier when the products work together?
- **Red Hat positioning.** Which Red Hat message can the reader verify through the experience?

[Research the story](../.agents/skills/project-documentation-authoring/SKILL.md#research-a-walkthrough) and write it in `demos/<scenario>/README.md`. Use [Simplified Technical English](../CONTRIBUTING.md#simplified-technical-english) and address the reader as “you”. Ask questions they can answer from what they see. Give each walkthrough a distinct question. For example, private inference asks where a prompt goes. MaaS asks who can use the model and how much they can consume.

| Section | What to include |
| --- | --- |
| Who this is for | Name the people who face the decision. Distinguish their job roles from demo accounts. |
| Why this matters | Describe the enterprise problem and why the outcome matters. |
| What you'll do | State the task and the decision you can make afterwards. |
| How it works | Follow one request, change or decision through the main components. Use a short table to show what each does for the reader. Link to the relevant guides. |
| Before you begin | Give the minimum access, starting state and data restrictions. Explain how to follow along without a login and identify any data that leaves the platform. |
| Step 1 — Action or question | Follow the happy path. Focus on one task at a time. Name the user and project at each switch. Use **bold** for interface labels, `code` for resource names and blockquotes for exact prompts. |
| What you should see | Describe the visible result and why it matters. Add one visual. Explain how a live result might differ from the recording. |
| What you've learned | Answer the opening question. Explain any limits on the conclusion. |
| Explore further | Link relevant Red Hat articles and release-specific guidance. |
| Next demo | Connect the next question to the [catalog order](#walkthrough-catalog). |

In **How it works**, use plain English and give each component its official name. Explain abbreviations on first use. For planned work, describe the proposed roles and leave undecided products unnamed.

**Introduce each component where the reader uses it.** In one or two sentences, explain what it does for this task and what the reader can check. For example, introduce MLflow through the chat trace in one walkthrough and the comparison of benchmark runs in another. Let each walkthrough stand alone. Skip definitions that repeat the overview.

Show steps, examples and visuals inline. Use collapsible sections only when the project owner explicitly requests them. Keep each step useful without its image. Use synthetic data and demo accounts. State any approval, preview limitation or data sharing before the action it affects. Stop if a model or tool would send data to an unapproved destination.

Leave out presenter cues and rehearsal instructions. Link to the [deployment guide](../deployment/README.md) for setup and recovery. Keep validation procedures and acceptance records in the owning platform, solution or component guide. Update walkthrough status only in the catalog.

### Visuals and live evidence

Give each demonstrated step **one visual**, either a screenshot or a captioned GIF. For a planned step, describe the expected result and wait for a live run before adding a visual.

These instructions are for contributors who capture and verify visuals.

1. Start each scenario in a fresh **Incognito** or **Private** session. For a second user, use another browser or a separate Guest profile. Two private windows in one browser can share a login.
2. For the **OpenShift Dev Spaces editor**, use a regular window in a dedicated browser profile. Private browsing can [prevent editor panels from loading](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/troubleshoot-con_troubleshooting_webview_loading_error).
3. Verify the cluster and sign-in page. Use the local `.env` to sign in without waiting for the owner. Read only the password for the scene’s account. Use `RHOAI_ADMIN_PASSWORD` for `ai-admin` or `RHOAI_DEVELOPER_PASSWORD` for `ai-developer`. Enter it privately. Keep credentials out of chat, logs, screenshots and Git.
4. Confirm the user and project before rehearsal or capture. If anything is uncertain, credentials are missing or sign-in fails, pause the scene and report the problem. Never substitute a more privileged account.
5. Select **dark mode** where available. Otherwise, keep the product’s native appearance. Keep the viewport, zoom and theme consistent.

**Capture one step at a time.** Decide what the visual should show. Perform the step live. Capture, process and review the result before moving on. Keep an existing capture if it still shows the right result. Record any missing evidence. Never simulate a result.

- Use a **screenshot** for a visible state, such as [Qwen ready in Private models](enterprise-ai-platform/README.md#step-4--explore-the-running-model). Name the role and project so readers know whose view they are seeing.
- Use a **short, captioned GIF** for a sequence, such as [finding a model in AI hub](enterprise-ai-platform/README.md#step-3--discover-qwen-and-check-its-version). Use real frames in order and give each caption time to read.
- Capture only the relevant view. Frame the active tab around the feature and its outcome. Keep login, key creation, diagnostics, negative tests and validation output off screen. Preserve real responses, including model mistakes, and explain their limits. Keep addresses, tokens, credentials, private data, chat history and raw traces out of every frame. Show only prompts explicitly approved for the demo. Treat generated claims as unverified.
- Place the visual directly after **What you should see**. Use descriptive alt text and a relative link into the walkthrough’s own `media/` directory. Use exact product labels in the caption. Explain what the user accomplished.
- Record the date, deployed revision and observed result in the owning guide. A visible deployment can confirm its displayed status. Only a request tests whether a particular user can call it. Record untested roles and actions separately and keep owner acceptance explicit.

When you finish, close only the sessions you opened for the demo.
