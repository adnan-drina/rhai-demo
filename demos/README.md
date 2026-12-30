# Demo walkthroughs

Start with the Platform. Each of its two [profiles](../gitops/platform/ARCHITECTURE.md#deployment-stages) has its own walkthrough, which shows what users can do with the deployed profile. Each solution walkthrough can stand alone. Those of AI Development and AI Ops run today, and Enterprise RAG and Enterprise Agents are planned.

1. [Enterprise AI Platform](enterprise-ai-platform/README.md) shows `openshift-ai-foundation` from the side of the team that provides a model. An early dashboard visit is optional. Present the full walkthrough at stage 06, before the move to MaaS.
2. [Models-as-a-Service](models-as-a-service/README.md) shows `models-as-a-service` with the same Qwen model, from the decision to share it to the developer who finds it in the MaaS Portal and uses it within a budget. Present it once the profile is complete and the approved model is available to developers. Only step 10 needs the optional stage 11.
3. [Model evaluation and selection](model-evaluation/README.md) compares two versions of that Qwen model and shows how to reach a decision that others can follow. It uses finished runs and starts none.

Show how someone completes a task in the product. The [validation scripts and functional tests](../deployment/README.md#validate) cover system health, enforcement, failure and recovery. Keep those results and any required manual checks in the acceptance section, outside the presentation. The owner accepted both profiles on a [fresh environment](models-as-a-service/README.md#fresh-environment).

## Which solution each demonstration shows

| Walkthrough | What the audience will decide | Capability |
| --- | --- | --- |
| [Enterprise AI Platform](enterprise-ai-platform/README.md) | Which model is running, and who can call it? | [Platform](../gitops/platform/README.md), profile `openshift-ai-foundation` |
| [Models-as-a-Service](models-as-a-service/README.md) | Is this model good enough for our developers, and can they use it within a budget? | [Platform](../gitops/platform/README.md), profile `models-as-a-service` |
| [Model evaluation and selection](model-evaluation/README.md) | Which of two model versions should we run, and how sure are we? | [Platform](../gitops/platform/README.md), profile `models-as-a-service` |
| [Enterprise AI Development](enterprise-development/README.md) | Can an assistant change our code without lowering our standard? | [AI Development Platform](../gitops/solutions/ai-appdev/README.md) |
| [Enterprise RAG](enterprise-rag/README.md) | Which policy informed the answer and who could read it? | [Enterprise Data](../gitops/solutions/ai-data/README.md) |
| [Enterprise Agents](enterprise-agents/README.md) | Who can propose, review and accept a change? | [Agentic AI](../gitops/solutions/ai-agents/README.md) |
| [AI Ops with OCP5](ai-ops/README.md) | Who authorizes a change to the cluster? | [AI Ops](../gitops/solutions/ai-ops/README.md) |

## Walkthrough style

Write each walkthrough in `demos/<scenario>/README.md`. Use [Enterprise AI Platform](enterprise-ai-platform/README.md) as the example. Follow the happy path. Give each scene one user, one product feature and one visible outcome. Write directly to the presenter in plain language. Keep the sequence usable from the text alone.

| Section | What to include |
| --- | --- |
| Title, audience and status | Name the demo, who it serves and what has been demonstrated. Distinguish planned steps, previews and verified results. |
| Why this matters | Open with the decision the audience faces and a concrete example. |
| What you'll do | Describe the outcome in one or two sentences. |
| Before you begin | Name the starting state, roles, synthetic inputs, permissions and prerequisites. Explain what data leaves the platform. Link setup and recovery to the owning guide. |
| Step 1 — Action | Give each numbered step a short verb-led heading. Use **bold** for UI labels, `code` for resource names and blockquotes for reusable prompts. Name the signed-in role and project. Begin a separate scene when the role changes. End with **What you should see** and an observable result. Identify stop conditions and any action that needs approval. |
| Wrap-up | Return to the opening question. Describe the evidence, what remains unproven and how to leave the demo ready for another session. |
| References | Link the owning component and release-specific Red Hat guidance for product behavior. Label illustrative upstream examples. |
| Next demo | Offer a related walkthrough or return to this index. Presentation order creates no deployment dependency. |

### Visuals and live evidence

Use [Enterprise AI Platform](enterprise-ai-platform/README.md) as the reference. Each numbered walkthrough step gets **one visual**, either a screenshot or a captioned GIF. This applies to the walkthrough itself, separate from setup, acceptance checklists and optional scenes.

Start each scenario in a fresh **Incognito** or **Private** session in an available browser. Confirm the environment, signed-in user and project before rehearsing or recording. For a second identity, use another browser’s private session or a separate Guest profile. Two private windows in one browser can share a login. **An editor in OpenShift Dev Spaces needs a regular window** in a browser profile of its own. In a private window [its panels do not load](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/troubleshoot-con_troubleshooting_webview_loading_error), in Chrome unless all cookies are allowed and in Firefox never. Close only the demo sessions you opened. Leave other sessions intact.

**Sign in without waiting for the owner.** Use the demo account for the scene from the project’s local `.env`. For `ai-admin` read `RHOAI_ADMIN_USER` and `RHOAI_ADMIN_PASSWORD`. For `ai-developer` read `RHOAI_DEVELOPER_USER` and `RHOAI_DEVELOPER_PASSWORD`. Verify the intended cluster and sign-in page first. Read only the required fields, pass the password privately to the sign-in form and confirm the signed-in identity before capture. Keep credentials out of chat, logs, screenshots and Git. If the target or account is uncertain, credentials are missing or sign-in fails, pause that scene and report the blocker. Never substitute a more privileged account.

Select **dark mode** in each dashboard that offers it. Keep the viewport, zoom and theme consistent across steps. If the product has no theme control, keep its native appearance. Use the exact product labels on screen and explain what the user accomplished in the caption.

Work one step at a time. Identify what the audience should learn, perform the step live, then capture, process and review its visual before moving on. Keep an existing capture if it still shows the right result. If evidence is missing, say what remains to capture. Never simulate a result.

- Use a **screenshot** for a visible state, such as [Qwen ready in Private models](enterprise-ai-platform/README.md#step-3--check-the-project-boundary). Name the role and project so readers know whose view they are seeing.
- Use a **short, captioned GIF** for a sequence, such as [finding a model in AI hub](enterprise-ai-platform/README.md#step-4--follow-one-model-through-ai-hub). Use real frames in order and give each caption time to read. Put the animation in a collapsed `<details>` block with a descriptive summary so readers can choose when to view it.
- Capture only the relevant view. Frame the active tab around the feature and its outcome. Keep login, key creation, diagnostics, negative tests and validation output off screen. Preserve real responses, including model mistakes, and explain their limits. Keep addresses, tokens, credentials, private data, chat history and raw traces out of every frame. Show only prompts explicitly approved for the demo. Treat generated claims as unverified.
- Place the visual directly after **What you should see**. Use descriptive alt text and a relative link into the walkthrough’s own `media/` directory. Keep the steps complete without images. Refresh a visual when the relevant screen or behavior changes.
- Record the date, deployed revision and observed result in the walkthrough. A visible deployment can confirm its displayed status. Only a request tests whether a particular user can call it. Record untested roles and actions separately and keep owner acceptance explicit.

## Deployable examples

An example application that exists only for one scenario belongs in `demos/<scenario>/gitops/<component>/`. It follows the same [component layout](../gitops/README.md#place-a-component) as every other component. A future demo interface for Enterprise RAG could use `demos/enterprise-rag/gitops/rag-ui/`. Create the directory together with its first component. [Coolstore](enterprise-development/gitops/coolstore/README.md) is the first one.

Services that a second scenario can use belong in the Platform or a [solution](../gitops/README.md#solutions). A demo may require both. Neither ever requires a demo.

## Modernize an order service

A planned story for RAG and Agents, once both exist. Development shows [Coolstore](enterprise-development/README.md) today. For a standalone session, supply the example directly.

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

Once Enterprise Data exists, verify that Enterprise RAG works without the developer portal or agent runtime. Then add a second solution and confirm the same shared Applications and model publication still serve the first one. These checks are pending. See [open work](../BACKLOG.md).
