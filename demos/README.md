# Modernize an order service

**Presenter guide · Planned demonstrations.** Use this story to connect three demos or choose one for a focused session. [AI Ops with OCP5](#operate-the-cluster) is a separate walkthrough. The examples below are synthetic. No application, deployment or recorded results are included yet.

Each scenario keeps its walkthrough, example code and fixtures in its own directory.

## Which solution each demonstration shows

A solution is a reusable capability. A demonstration tells a story with it and may combine several.

| Solution | Demonstration |
| --- | --- |
| Integrated model inference, part of [Enterprise AI Platform](../gitops/platform/README.md) | Governed enterprise model serving, told in [Offer a model](#offer-a-model) |
| [AI Development Platform](../gitops/solutions/ai-appdev/README.md) | Enterprise AI-assisted development, in [Enterprise AI Development](enterprise-development/README.md) |
| [Enterprise Data](../gitops/solutions/ai-data/README.md) | [Enterprise RAG](enterprise-rag/README.md) |
| [Agentic AI](../gitops/solutions/ai-agents/README.md) | Collaborative enterprise agents, in [Enterprise Agents](enterprise-agents/README.md) |
| [AI Ops](../gitops/solutions/ai-ops/README.md) | [AI Ops with OCP5](ai-ops/README.md) |

## Deployable examples

An example application that exists only for one scenario belongs in `demos/<scenario>/gitops/<component>/`. It follows the same [component layout](../gitops/README.md#place-a-component) as every other component. A future demo interface for Enterprise RAG could use `demos/enterprise-rag/gitops/rag-ui/`. Create the directory together with its first component. No demo components exist yet.

Services that a second scenario can use belong in the Platform or a [solution](../gitops/README.md#solutions). A demo may require both. Neither ever requires a demo.

## Start with the decision

> Our order service sometimes returns customer details in an error message. Can the team fix it with a private coding model, show which standard applies and prove who authorized the change? What did it cost to get a change we can accept?

Use the same change request throughout. A lookup for a missing order must return HTTP 404 with only `{"code":"ORDER_NOT_FOUND"}` in the response body. An existing order must still return its original successful response. This is the fictional team’s current standard, revision 2.

## Tell the story

Before presenting, follow the [environment lifecycle checks](../deployment/environments/rhdp-aws/README.md#lifecycle) for a fresh, resumed or rebuilt cluster. After [core and inference readiness](../gitops/platform/ARCHITECTURE.md#readiness-gates), follow the [model lifecycle](../gitops/platform/models/README.md#model-lifecycle).

## Offer a model

**From token consumer to token provider.** Start with a candidate restricted to evaluators through MaaS. Show a developer being denied. Compare the candidate’s task results, performance, cost and safety with the agreed criteria. Show the human decision for this revision and configuration. A failed or unapproved candidate stays restricted. Verify the model’s policies, authorized access, rejection of missing or invalid credentials and throttling before allowing consumer traffic. Keep access closed if any check is missing or fails.

## Use the approved model

| Scene | What to show | Question for the audience |
| --- | --- | --- |
| Offer a model | Show a developer’s allowed request through MaaS, a denied request and usage attributed to the test team. | Who can use the service and how much capacity is available? |
| [Develop](enterprise-development/README.md) | Compare a coding suggestion with a tested migration using the same acceptance criteria. | Did faster inference produce an acceptable change at lower cost? |
| [Retrieve](enterprise-rag/README.md) | Ask where the error contract came from. Inspect the authorized passage and repeat with a restricted identity. | Can the team explain and reproduce the answer? |
| [Delegate](enterprise-agents/README.md) | Let one agent propose the change and a second review it. Show a denied action and a human decision. | Can the operator trace and withdraw access? |

Close with the proposed diff, test results, source revision, policy decisions and cost estimate side by side. Ask the human reviewer to accept or reject the change and explain why.

The sequence is for presentation. Each standalone demo starts with its own synthetic input. In the combined story the presenter can supply the approved standard to the next scene. No live integration between demos is assumed.

## Operate the cluster

[AI Ops with OCP5](ai-ops/README.md) is for the team that runs the Platform. An assistant investigates a synthetic fault, and a person decides whether to apply its fix. It stands alone and uses its own approved model access.

## Compare runs fairly

Before each run, agree on the expected outcome and failure cases. Keep a baseline, change one variable and repeat with the same test cases. Use a fresh test session for each identity. A faster response that violates an access rule fails the comparison.

| Record per run | What to capture |
| --- | --- |
| Reproduction | Run ID, scenario, code revision, model and serving configuration, prompt or policy version, input revision and concurrency |
| Quality | Expected and observed result, passed cases out of total cases, failed checks and reviewer disposition |
| Resource use | Elapsed time, input and output tokens including retries, GPU allocation and utilization over the same interval |
| Accountability | Test role, allowed and denied operations, source references and sanitized evidence identifiers |

Use the shared MLflow service to compare runs. Enterprise AI Platform evaluates models. AI Development Platform measures coding outcomes. Enterprise Data evaluates retrieval and answers. Agentic AI evaluates delegated actions. AI Ops evaluates investigations and approved fixes. A demo can compare its own results without installing another demo. Keep temporary results outside Git. Mark missing measurements as unavailable and separate estimates from observations.

## Keep the evidence credible

Use only synthetic code, documents and test identities. Route all model calls through MaaS to on-cluster models for this scenario. Check tool destinations separately. If a call would send content to an unapproved destination, stop that scene. Keep prompts, credentials and raw traces out of presentation captures.

When the solutions exist, verify Enterprise RAG works without the developer portal or agent runtime. Then add a second solution and confirm the same shared Applications and model publication still serve the first one. These checks are pending. See [open work](../BACKLOG.md).
