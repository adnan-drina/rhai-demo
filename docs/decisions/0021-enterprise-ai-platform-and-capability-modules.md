# 0021 · Enterprise AI Platform, project scope and solution boundaries

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved consolidating ADR 0002 on GPU infrastructure and ADR 0006 on the generative AI focus here. Model qualification, promotion and accounting exceptions moved to [ADR 0003](0003-governed-model-access.md). The same day the owner approved operating windows for GPU capacity. Git holds the earlier amendments.

## Context

Red Hat AI spans more use cases than this project can meaningfully show. The project demonstrates private inference and its operating costs, which a deployment that relies entirely on an external provider cannot do.

The demonstrations share infrastructure and controls, and every team needs governed models. Five modules side by side hid that one of them carries the others and already delivers a complete result. Each demonstration must also work independently for its own audience. Cluster operators need to investigate issues independently of the tools used to build applications or run agents.

## Decision

### Project scope

Focus on LLM inference, enterprise knowledge and governed agent execution. Feature Store and AutoML stay outside the current scope. Tie every addition to an agreed use case. A portfolio announcement alone does not justify a dependency.

### GPU infrastructure and private inference

Every complete deployment includes GPU infrastructure, scheduling and private inference. An external model never replaces them and never waives the GPU prerequisite.

- **GPU workers start at zero replicas.** The owner approves the cost of an activation, for a single one, an assignment or an [operating window](0016-demo-environment-ownership-and-lifecycle.md#operating-window).
- **Paused capacity is not readiness.** While GPU workers are paused, infrastructure and independent services can be [deployed](0012-modular-component-and-deployment-contract.md#dependencies-and-readiness). That never proves that a GPU works, that a model answers or that a profile is ready.
- **The Foundation is ready only with a running GPU and a successful request to the private model.** Models-as-a-Service starts only after that.

Documentation and offline checks need no cluster.

### Two layers

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

| Layer | What it is | Selection |
| --- | --- | --- |
| **Platform** | The shared foundation, including integrated enterprise model inference | Both profiles are mandatory. External models are optional. |
| **Solutions** | Enterprise AI capabilities built on the Platform | Each one by itself |

[Bootstrap](../../deployment/bootstrap/README.md) sets up the GitOps infrastructure that delivers both layers. It belongs to neither and has [its own lifecycle](0009-bash-first-automation.md). Where a rule applies to the Platform and to every solution, these records say **module**. The layers are a choice of this project. Red Hat’s product documentation decides [how each product is installed and configured](0015-product-version-management-and-controlled-upgrades.md).

### Platform with integrated model inference

Governed model inference is the first solution, and the Platform delivers it. It is therefore no separate module and has no directory, ApplicationSet or lifecycle of its own. The Platform is responsible for:

- hardware and GPU infrastructure, AI infrastructure and workload scheduling
- object storage and supporting data services
- identity, security, governance and observability
- the OpenShift AI dashboard and access to the platform
- the model catalog and registry
- private model serving and the integration of approved external models
- Gen AI Studio with AI asset endpoints and the Playground, the OGX Operator behind it and the prompt registry of MLflow
- shared MCP services: the MCP Lifecycle Operator, the MCP Catalog and Registry, MCP servers for OpenShift, and an MCP Gateway for assistants that act for a signed-in user
- shared evaluation and experiment tracking
- model onboarding, qualification for the intended use and controlled promotion
- Models-as-a-Service with governed consumption, usage monitoring and access enforcement

Two deployment profiles deliver it, and the [Platform architecture](../../gitops/platform/ARCHITECTURE.md#deployment-profiles-and-stages) names their stages and components.

1. **`openshift-ai-foundation`** leads from infrastructure to a working private model that administrators can discover, operate and try in a Playground. Only they and automated checks can call it.
2. **`models-as-a-service`** leads from private inference to governed consumption by authorized developers, applications and agents. Developers then use the Playground through a subscription. The shared MCP services belong to this profile.

MaaS extends the same OpenShift AI configuration, the same OGX Operator and the same model deployment. It adds no second copy and no other route.

**External models** extend the Platform in a further, optional stage. They are no condition for accepting a profile or for starting a solution. They need no MCP service, and no MCP service needs them.

**Playgrounds** — A person creates a Playground during a demonstration, and Git never delivers one. Trying a model there is operational verification and qualifies nothing. A person may add files to one Playground to show grounded answers, which the owner approved on 2026-12-26. Shared knowledge sources, permissions for documents and measured retrieval belong to Enterprise Data, and saved or deployed agents to Agentic AI.

This describes the target. The [Platform guide](../../gitops/platform/README.md#acceptance-and-known-limitations) records what was accepted.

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
- **`gitops/solutions/` only groups directories.** It adds no layer, shared ApplicationSet or order of deployment.

Ownership is not a deployment sequence. A module says who is responsible for a capability. The dependency graph and the [stages](0012-modular-component-and-deployment-contract.md) say when it is deployed.

### Shared tools and human approval

**The Platform shares tools, a solution decides how to use them.** Platform owns the MCP servers, the MCP Gateway, their permissions and their registration. An assistant or an agent that calls the tools, its prompt and its evaluation belong to the solution. Only the Playground configuration of the MaaS walkthrough stays with the Platform, because it shows the tools and is no deployed assistant.

- **The gateway is the governed entry for shared tools.** An assistant calls a server without it only under an exception that the owner approved, with limits and a condition for its end. The first one serves the [charts of Lightspeed](../../gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway), approved on 2026-12-29.
- **Whose permissions count** — An assistant reads with the OpenShift permissions of the person who asks. OpenShift-MCP in the Playground reads with a narrow account of its own.
- **Tools read only, with one exception**, approved on 2026-12-29. OpenShift Lightspeed may create or update a resource through the MCP Gateway, for administrators of OpenShift AI only and with a private model. The change uses the OpenShift permissions of the person. The tool refuses Secrets and permissions.
- **A person approves each change in the chat.** Lightspeed enforces this for changes that the model requests. The gateway and the tool do not check it, so an administrator can call the tool without it.
- **Any other write tool, and guardrails for tool calls, need their own approval.**
- **Previews** — The owner approved the Technology Previews that this needs: the MCP Catalog, the MCP Registry and the discovery of registered servers on 2026-12-26, and the MCP Gateway in OpenShift AI on 2026-12-28. Developer Previews stay off.

**Lightspeed in the demonstration** — Lightspeed needs a model approved for cluster operations and a verified MaaS route before user access. One exception, approved on 2026-12-29: in the AI Ops demonstration only, `ai-admin` and `ai-developer` may use it with the private model Qwen. This does not qualify Qwen for cluster operations, and any other use needs its own approval. Review shared ownership and access boundaries before giving it further tools.

### Solutions and demonstrations

A solution is a reusable capability. A demonstration tells a story with it. The [demonstrations](../../demos/README.md#walkthrough-catalog) keep their own names and directories. One demonstration may combine several solutions. A reusable solution never requires a demonstration to be installed.

### Model evaluation

| Enterprise AI Platform owns | Enterprise Data owns |
| --- | --- |
| Shared evaluation infrastructure, including MLflow and EvalHub | Custom evaluation datasets |
| Model onboarding and lifecycle management | Evaluation of enterprise knowledge |
| Baseline performance and capability for the intended use | Evaluation and optimization of RAG |
| Cost assessment | Advanced security evaluation, adversarial testing and red teaming, for example with Garak |
| Validation of access enforcement | Judge-model workflows |
| Promotion, governed publication and retirement | Application guardrails and advanced evaluation scenarios |

The right-hand column is later solution work. Where an intended use needs such evidence, Enterprise Data reuses Platform’s evaluation services and hands over the results. [ADR 0003](0003-governed-model-access.md#qualification-and-promotion) governs qualification, promotion and access.

## Consequences

- The Platform is useful by itself, and each solution runs on it without the others. Enterprise RAG can use an approved model without the developer portal, agent runtime or AI Ops.
- A new solution needs owner approval. The structure check knows the approved ones.
- AI Ops uses Platform identity, monitoring and gateway services. The installation of Lightspeed is outside the [RHDP prerequisites](0016-demo-environment-ownership-and-lifecycle.md), and its readiness is independent of Platform readiness.

[Current decisions and approval process](../README.md)
