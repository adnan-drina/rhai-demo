# 0021 · Enterprise AI Platform and independently deployable solutions

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved recording the decision of 2026-12-29 that both demo users may use OpenShift Lightspeed with Qwen in the AI Ops demonstration only. On 2026-12-29 the owner approved one tool that changes the cluster, for corrections in OpenShift Lightspeed. The same day the owner allowed exceptions in which an assistant calls a shared MCP server without the MCP Gateway, and approved the first one for the charts of OpenShift Lightspeed. The OpenShift Ops Assistant moved from AI Ops to the walkthrough of Models-as-a-Service. On 2026-12-28 the owner made the MCP services a part of the profile Models-as-a-Service, approved an MCP Gateway with its Technology Preview in OpenShift AI, and approved Claude from Anthropic and Nemotron from NVIDIA as further external models for evaluators. On that day the owner also approved two [exceptions](#exceptions-for-uncounted-usage) for usage that Models-as-a-Service does not count. On that day the owner also decided how to read benchmark answers that end at a [generation limit](#model-evaluation-and-promotion). On 2026-12-26 the owner approved inline RAG with files in one Playground as a simple example of the Platform. Enterprise retrieval stays with Enterprise Data. On that day the owner also extended the Platform with shared MCP infrastructure and approved the Technology Previews that it needs: the MCP Catalog, the MCP Registry and the discovery of registered servers. Developer Previews stay off. On 2026-12-25 the owner made model qualification proportional to the intended use and the demonstrated risks, and left advanced security evaluation to later solution work. On that day the owner also placed Gen AI Studio and the OGX Operator in the Foundation. Models-as-a-Service extends both with governed consumption. On 2026-12-24 the owner approved two layers, Platform and Solutions, with governed model inference as an integrated part of the Platform. This replaces five peer modules. The complete, validated Platform is the prerequisite of every solution. ADR 0001 on the shared Platform is consolidated here.

## Context

The demonstrations share infrastructure and controls, and every team needs governed models. Five modules side by side hid that one of them carries the others and already delivers a complete result. Each demonstration must also work independently for its own audience. A model can change more often than the cluster that serves it. Cluster operators need to investigate issues independently of the tools used to build applications or run agents.

## Decision

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

| Layer | What it is | Selection |
| --- | --- | --- |
| **Platform** | The shared foundation, including integrated enterprise model inference | Both profiles are mandatory. External models are optional. |
| **Solutions** | Enterprise AI capabilities built on the Platform | Each one by itself |

[Bootstrap](../../deployment/bootstrap/README.md) sets up the GitOps infrastructure that delivers both layers. It belongs to neither and has [its own lifecycle](0009-bash-first-automation.md). Where a rule applies to the Platform and to every solution, these records say **module**.

These layers are a choice of this project. Red Hat’s product documentation decides [how each product is installed and configured](0011-red-hat-product-alignment-and-lifecycle-management.md).

### Platform with integrated model inference

Governed model inference is the first solution, and the Platform delivers it. It is therefore no separate module and has no directory, ApplicationSet or lifecycle of its own. The complete Platform provides:

- hardware and GPU infrastructure, AI infrastructure and workload scheduling
- object storage and supporting data services
- identity, security, governance and observability
- the OpenShift AI dashboard and access to the platform
- the model catalog and registry
- private model serving, starting with Qwen3.8, and the integration of approved external models
- Gen AI Studio with AI asset endpoints and the Playground, and the OGX Operator behind it
- the MCP Lifecycle Operator, the MCP Catalog and Registry, shared MCP servers for OpenShift, and an MCP Gateway for assistants that act for a signed-in user
- the prompt registry of MLflow
- shared evaluation and experiment tracking
- model onboarding, qualification for the intended use and controlled promotion
- Models-as-a-Service with governed consumption, usage monitoring and access enforcement

Two deployment profiles deliver it. They share the same components and owners, and the [Platform architecture](../../gitops/platform/ARCHITECTURE.md#deployment-stages) names their stages.

1. **`openshift-ai-foundation`** leads from infrastructure to a working private model that administrators can discover, operate and try in a Playground. It includes the first registered and privately hosted model, the shared evaluation infrastructure, Gen AI Studio and the OGX Operator. Only administrators and automated checks can call the model.
2. **`models-as-a-service`** leads from private inference to governed consumption by authorized developers, applications and agents. It adds publication and authorization, subscriptions, API keys, token limits, inference priority, usage reporting, shared MCP services and qualification for the intended use. Developers then use the Playground through a subscription.

MaaS extends the same OpenShift AI configuration, the same OGX Operator and the same model deployment. It adds no second copy and no other route. A Playground is created during a demonstration and never delivered by Git. Trying a model there is operational verification and qualifies nothing. A person may add files to one Playground to show grounded answers. Shared knowledge sources, permissions for documents and measured retrieval belong to Enterprise Data, and saved or deployed agents to Agentic AI.

Together they are the complete Platform, on which every solution builds. External models extend it in a further, optional stage. They are no condition for accepting a profile or for starting a solution, and they need no MCP service. No MCP service needs them. This describes the target. The [Platform guide](../../gitops/platform/README.md#review-status) records what is implemented and validated.

### Solutions

| Solution | Owns | Evidence of success |
| --- | --- | --- |
| Integrated model inference, part of the Platform | The capabilities listed above | An approved model serves authorized requests through MaaS. Unauthorized calls fail. |
| AI Development Platform | Developer portal, workspaces, coding assistants, templates, software delivery and modernization workflows | A developer can make, test and submit a change for review. |
| Enterprise Data | Private data processing, enterprise knowledge, retrieval, customization, application guardrails and advanced evaluation | An answer cites permitted evidence and respects revocation. |
| Agentic AI | Isolated runtimes, identities, tool access of its agents, collaboration, agent evaluation and AgentOps | Delegated actions are traceable and unauthorized actions are denied. |
| AI Ops | AI-assisted cluster operations, including the complete lifecycle of OpenShift Lightspeed | An authorized operator receives an answer, MaaS attributes the request and a user without access is denied. |

- **Every solution builds on the complete Platform.** It is deployed and validated only on a Platform whose two profiles are ready and validated, because it needs governed model access. It reaches models through MaaS and reuses the shared services without a second copy or owner.
- **Solutions are independent.** Each has its own ApplicationSet and can be deployed without any other solution. A dependency between two solutions needs explicit [owner approval](0007-architectural-authority.md).
- **The Platform depends on no solution and no demonstration.**
- **The Platform shares tools, a solution decides how to use them.** Platform owns the MCP servers, the MCP Gateway, their permissions and their registration. The gateway is the governed entry for shared tools. An assistant calls a server without it only under an exception that the owner approved, with limits and a condition for its end. An assistant or an agent that calls the tools, its prompt and its evaluation belong to the solution. Only the Playground configuration of the MaaS walkthrough stays with the Platform, because it shows the tools and is no deployed assistant. Tools read only, with one exception: OpenShift Lightspeed may create or update a resource through the MCP Gateway, for administrators of OpenShift AI only and with a private model. A person approves each change in the chat, and it uses the OpenShift permissions of that person. Lightspeed enforces this approval for changes that the model requests. The gateway and the tool do not check it, so an administrator can call the tool without it. The tool refuses Secrets and permissions. An assistant reads with the OpenShift permissions of the person who asks, while OpenShift-MCP in the Playground reads with a narrow account of its own. Any other write tool, and guardrails for tool calls, need their own approval.
- **`gitops/solutions/` only groups directories.** It adds no layer, shared ApplicationSet or order of deployment.

Ownership is not a deployment sequence. A module says who is responsible for a capability. The dependency graph and the [stages](0012-modular-component-and-deployment-contract.md) say when it is deployed.

### Solutions and demonstrations

A solution is a reusable capability. A demonstration tells a story with it. The [demonstrations](../../demos/README.md#which-solution-each-demonstration-shows) keep their own names and directories. One demonstration may combine several solutions. A reusable solution never requires a demonstration to be installed.

### Model evaluation and promotion

| Enterprise AI Platform owns | Enterprise Data owns |
| --- | --- |
| Shared evaluation infrastructure, including MLflow and EvalHub | Custom evaluation datasets |
| Model onboarding and lifecycle management | Evaluation of enterprise knowledge |
| Baseline performance and capability for the intended use | Evaluation and optimization of RAG |
| Cost assessment | Advanced security evaluation, adversarial testing and red teaming, for example with Garak |
| Validation of access enforcement | Judge-model workflows |
| Promotion, governed publication and retirement | Application guardrails and advanced evaluation scenarios |

**Qualification is proportional to the intended use and the demonstrated risks.** It answers whether a model is good, fast and economical enough for one named purpose. A coding assistant is therefore measured on code, not on a general catalog of tests. Platform sets the evidence for each intended use and is responsible for the promotion decision. The [promotion process](../../gitops/platform/models/README.md#model-lifecycle) records it, and the owner agrees on the criteria before deciding. If required evidence is missing or failed, promotion is blocked.

The right-hand column is later solution work. A first model does not wait for it. If an intended use or a demonstrated risk calls for such evidence, it becomes a requirement for that use. Enterprise Data then reuses Platform’s evaluation services and hands over the results.

**A cut answer proves nothing about capability.** A problem that ends at a generation limit is inconclusive for the capability of a model, and a valid result for its performance under that limit. A failure of the evaluation infrastructure makes a run invalid. A score supports a promotion only if it meets the threshold with every cut problem counted as unsolved. If cut problems could change the outcome, the score is inconclusive: it neither qualifies nor disqualifies the model, and the promotion stays pending until there is better evidence or the owner approves an exception. Original results stay in MLflow. No score is recalculated from completed answers only.

**Access controls are never proportional.** Authentication, authorization, usage attribution, quota enforcement and isolation through MaaS are mandatory for every model. Only the two exceptions below apply.

#### Exceptions for uncounted usage

OpenShift AI does not count every kind of request. The owner accepted these two gaps on 2026-12-28 for demonstrations with synthetic data. Authentication, authorization and isolation have no exception.

| | Private model Qwen | External models |
| --- | --- | --- |
| **Accepted gap** | The output of a client that streams with [`continuous_usage_stats`](../../gitops/platform/components/models-as-a-service/README.md#limitations) | The same, every request to [`/v1/responses`](../../gitops/platform/models/external-models/README.md#limitations), and the chats of GPT-6 Luna that do not stream |
| **Audience** | The developer group of the demo, once the owner has approved the promotion | Evaluators only |
| **Condition** | Our own applications use a setting that counts in full | The owner has confirmed the [limit at the provider](../../gitops/platform/models/external-models/README.md#limit-the-spending): a hard limit at OpenAI, a spend limit of the workspace at Anthropic, and at NVIDIA a trial account without purchased credits, because no limit is offered there. Until then nobody sends a request to that provider. Harmless demonstration text only. |
| **Ends** | When the product counts such requests, or before real users or real data | The same, and before anyone but evaluators gets access |

Neither exception promotes a model or approves a cost. Test both gaps again at every upgrade.

The same process and agreed criteria apply to private and external models. Limit candidates to authorized evaluators through MaaS. Require explicit human approval of the exact model revision, serving configuration and intended use before consumers get access. Reassess changes before switching consumers and retain a recovery path. [ADR 0003](0003-governed-model-access.md) governs access, including the narrow exception before MaaS exists.

## Consequences

- The Platform is useful by itself, and each solution runs on it without the others. Enterprise RAG can use an approved model without the developer portal, agent runtime or AI Ops.
- A model can change independently of the shared services.
- A new solution needs owner approval. The structure check knows the approved ones.
- AI Ops uses Platform identity, monitoring and gateway services. Lightspeed needs a model approved for cluster operations and a verified MaaS route before user access. One exception: in the AI Ops demonstration only, `ai-admin` and `ai-developer` may use it with the private model Qwen. This does not qualify Qwen for cluster operations, and any other use needs its own approval. Its installation is outside the [RHDP prerequisites](0016-demo-environment-ownership-and-lifecycle.md), and its readiness is independent of Platform readiness. Review shared ownership and access boundaries before giving it further tools.

[Current decisions and approval process](../../PROJECT.md)
