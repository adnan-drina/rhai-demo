# Demo walkthroughs

This is the catalog of all walkthroughs and the guide for presenting and writing them. A walkthrough shows how someone completes a task in the product. The [validation and the functional tests](../deployment/README.md#validate) cover system health, enforcement, failure and recovery. Keep those results and any required manual checks in the acceptance section, outside the presentation.

## Walkthrough catalog

| Walkthrough | Question for the audience | What it shows | Builds on | State |
| --- | --- | --- | --- | --- |
| [Enterprise AI Platform](enterprise-ai-platform/README.md) | Which model is running, and who can call it? | Two dashboard roles, then a registered model that answers from our own GPU, and a refused request | [Platform](../gitops/platform/README.md), profile `openshift-ai-foundation` | Demonstrated |
| [Models-as-a-Service](models-as-a-service/README.md) | Is this model good enough for our developers, and can they use it within a budget? | The same model through restricted evaluation, a human decision, a developer’s request, its limit and the recorded usage | [Platform](../gitops/platform/README.md), profile `models-as-a-service` | Demonstrated. Step 10 shows discovery only. |
| [Model evaluation and selection](model-evaluation/README.md) | Which of two model versions should we run, and how sure are we? | Speed, reasoning and coding results of two versions, and a decision that others can follow | [Platform](../gitops/platform/README.md), profile `openshift-ai-foundation` | Recorded comparison. No run required. |
| [Enterprise AI Development](enterprise-development/README.md) | Can an assistant change our code without lowering our standard? | One change through a refused check, a correction and a human decision to the running service, with the tokens it used | [AI Development Platform](../gitops/solutions/ai-appdev/README.md) | Demonstrated |
| [AI Ops with OCP5](ai-ops/README.md) | Who authorizes a change to the cluster? | An investigation, a chart and a fix that a person approves | [AI Ops](../gitops/solutions/ai-ops/README.md) | Demonstrated |
| [Enterprise RAG](enterprise-rag/README.md) | Which policy informed the answer, and who could read it? | An answer traced to a document revision, a changed standard and a restricted identity | [Enterprise Data](../gitops/solutions/ai-data/README.md) | Planned |
| [Enterprise Agents](enterprise-agents/README.md) | Who can propose, review and accept a change? | A proposed change, a denied action, an independent review, a human decision and revoked access | [Agentic AI](../gitops/solutions/ai-agents/README.md) | Planned |

**Demonstrated** means the team completed the walkthrough on an earlier cluster. Rehearse on the target cluster before presenting. Each walkthrough identifies the recorded results and any unverified scenes.

**Order** — Start with the Platform. Present Enterprise AI Platform in full at stage 06, before the move to MaaS. Models-as-a-Service needs the complete profile, and only its step 10 needs the optional stage 11. Every solution walkthrough can stand alone.

## Walkthrough style

Write each walkthrough in `demos/<scenario>/README.md`. Follow [Enterprise AI Platform](enterprise-ai-platform/README.md) for structure, [AI Ops](ai-ops/README.md) for storytelling and [Models-as-a-Service](models-as-a-service/README.md#why-this-matters) for enterprise value.

**Write the story for the audience.** Use four questions to shape the story. Weave the answers into the existing sections.

- **Enterprise concern.** Who faces a problem, and what is at stake? “Customers can’t reach the order service. Both pods are running. Would you roll back?”
- **Business objective.** What would success look like for that person? A developer can use an approved model without waiting for a new deployment.
- **Value of integration.** What can people do once the capabilities work together? Show how a developer gets a key with a token budget while the platform team keeps control of the GPU.
- **Red Hat positioning.** Which Red Hat message does the audience see in action? In MaaS, the platform team becomes a provider of AI services. See [how to find and use Red Hat articles](../.agents/skills/project-documentation-authoring/SKILL.md#research-a-walkthrough).

Give people time to predict the result. Show what happened before you explain why. Use the next question to lead into the next scene.

**Write the instructions for the presenter.** Apply [Simplified Technical English](../CONTRIBUTING.md#simplified-technical-english) to the actions. Keep the conversation natural. Follow the happy path with one user, one feature and one visible outcome per scene. Make the text usable without the visuals.

Keep approvals, data boundaries and stop conditions visible before the relevant action. Put optional detail in presenter notes or a collapsed section. Keep test commands, failure checks and rehearsal history in the acceptance or rehearsal record.

| Section | What to include |
| --- | --- |
| Title, audience and status | Name the demo and its audience. In one line, say what was demonstrated, recorded or planned. Flag any unverified scene where it appears. Keep dates and revisions in the evidence. |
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

- Use a **screenshot** for a visible state, such as [Qwen ready in Private models](enterprise-ai-platform/README.md#step-3--check-the-project-boundary). Name the role and project so readers know whose view they are seeing.
- Use a **short, captioned GIF** for a sequence, such as [finding a model in AI hub](enterprise-ai-platform/README.md#step-4--follow-one-model-through-ai-hub). Use real frames in order and give each caption time to read. Put the animation in a collapsed `<details>` block with a descriptive summary so readers can choose when to view it.
- Capture only the relevant view. Frame the active tab around the feature and its outcome. Keep login, key creation, diagnostics, negative tests and validation output off screen. Preserve real responses, including model mistakes, and explain their limits. Keep addresses, tokens, credentials, private data, chat history and raw traces out of every frame. Show only prompts explicitly approved for the demo. Treat generated claims as unverified.
- Place the visual directly after **What you should see**. Use descriptive alt text and a relative link into the walkthrough’s own `media/` directory. Use exact product labels in the caption. Explain what the user accomplished.
- Record the date, deployed revision and observed result in the walkthrough. A visible deployment can confirm its displayed status. Only a request tests whether a particular user can call it. Record untested roles and actions separately and keep owner acceptance explicit.

When you finish, close only the sessions you opened for the demo.

## Deployable examples

An example application that exists only for one scenario belongs in `demos/<scenario>/gitops/<component>/`. It follows the same [component layout](../gitops/README.md#place-a-component) as every other component. A future demo interface for Enterprise RAG could use `demos/enterprise-rag/gitops/rag-ui/`. Create the directory together with its first component. [Coolstore](enterprise-development/gitops/coolstore/README.md) is the first one.

Services that a second scenario can use belong in the Platform or a [solution](../gitops/README.md#solutions). A demo may require both. Neither ever requires a demo.

## Modernize an order service

A planned story for RAG and Agents, once both exist. Enterprise AI Development shows [Coolstore](enterprise-development/README.md) instead. For a standalone session, supply the example directly.

## Start with the decision

> Our order service sometimes returns customer details in an error message. Can the team fix it with a private coding model, show which standard applies and prove who authorized the change? What did it cost to get a change we can accept?

Use the same change request throughout. A lookup for a missing order must return HTTP 404 with only `{"code":"ORDER_NOT_FOUND"}` in the response body. An existing order must still return its original successful response. This is the fictional team’s current standard, revision 2.

## Tell the story

Before presenting, follow the [environment lifecycle checks](../deployment/environments/rhdp-aws/README.md#lifecycle) for a fresh, resumed or rebuilt cluster. Once the [readiness gate](../gitops/platform/ARCHITECTURE.md#readiness-gates) of the profile is passed, follow the [model lifecycle](../gitops/platform/models/README.md#model-lifecycle).

## Offer a model

**From token consumer to token provider.** Follow [Models-as-a-Service](models-as-a-service/README.md) from the restricted candidate to the approved service. The other scenes use only a model that a person approved there. Keep access closed if any check is missing or fails.

## Use the approved model

| Scene | What to show | Question for the audience |
| --- | --- | --- |
| [Offer a model](models-as-a-service/README.md) | Find Qwen in the Portal, ask from an application and see personal usage. | Who can use the service and how much capacity is available? |
| [Develop](enterprise-development/README.md) | Follow a change in Coolstore through a refused check and a correction to a human decision. | Who decides that the code is good enough? |
| [Retrieve](enterprise-rag/README.md) | Ask where the error contract came from. Follow a citation to the authorized passage. | Can the team explain and reproduce the answer? |
| [Delegate](enterprise-agents/README.md) | Follow a proposal through agent review to a human decision. | Can the operator trace and withdraw access? |

Close with the proposed diff, test results, source revision, policy decisions and cost estimate side by side. Ask the human reviewer to accept or reject the change and explain why.

The sequence is for presentation. Each standalone demo starts with its own synthetic input. In the combined story the presenter can supply the approved standard to the next scene. No live integration between demos is assumed.

## Operate the cluster

[AI Ops with OCP5](ai-ops/README.md) is for the team that runs the Platform. An assistant investigates a synthetic fault, and a person decides whether to apply its fix. It stands alone and uses its own approved model access.

## Compare runs fairly

For a benchmark or acceptance check outside the presentation, agree on the expected outcome and failure cases. Keep a baseline, change one variable and repeat with the same test cases. Use a fresh test session for each identity. A faster response that violates an access rule fails the comparison.

| Record per run | What to capture |
| --- | --- |
| Reproduction | Run ID, scenario, code revision, model and serving configuration, prompt or policy version, input revision and concurrency |
| Quality | Expected and observed result, passed cases out of total cases, failed checks and reviewer disposition |
| Resource use | Elapsed time, input and output tokens including retries, GPU allocation and utilization over the same interval |
| Accountability | Test role, allowed and denied operations, source references and sanitized evidence identifiers |

Use the shared MLflow service to compare runs. Enterprise AI Platform evaluates models. AI Development Platform measures coding outcomes. Enterprise Data evaluates retrieval and answers. Agentic AI evaluates delegated actions. AI Ops evaluates investigations and approved fixes. A demo can compare its own results without installing another demo. Keep temporary results outside Git. Mark missing measurements as unavailable and separate estimates from observations.

## Keep the evidence credible

Use only synthetic code, documents and test identities. Route all model calls through MaaS to on-cluster models for this scenario. Check tool destinations separately. If a call would send content to an unapproved destination, stop that scene. Follow the [capture guidelines](#visuals-and-live-evidence).

The [backlog](../docs/BACKLOG.md#demonstration-evidence) names what the planned walkthroughs still have to prove.
