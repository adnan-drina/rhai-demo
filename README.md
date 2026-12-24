# Red Hat AI — From Metal to Agents

**From token consumers to token providers**

A developer asks for a code change. An agent reads the project standards, edits the application, runs tests and asks for a review. How much inference did that change consume? Which documents did the agent see? Who could approve the result?

**rhai-demo** explores how an enterprise can answer those questions on Red Hat OpenShift AI. A platform team can serve private models on shared infrastructure and offer governed access to other teams. Developers get a common way to use models, connect authorized knowledge and delegate work while retaining human control.

> **Project status** — See [versions.yaml](versions.yaml) for approved release targets and the [Platform review](gitops/01-enterprise-ai-platform/README.md#review-status) for compatibility evidence. [GitOps bootstrap](gitops/bootstrap/README.md) runs on the reference cluster and reconciles a test Application from this repository. The [deployment commands](deployment/README.md#deploy-a-component) have installed the [Kueue Operator](gitops/01-enterprise-ai-platform/infrastructure/compute/kueue/README.md). The Connectivity Link Operator [did not start at first](gitops/01-enterprise-ai-platform/governance/maas-operators/README.md#architecture) and its fix is being verified. The OpenShift AI Operator is ready to deploy. The other Platform components, profiles and runnable demos are pending.

## One model service, four demonstrations

Start with [From token consumer to token provider](demos/README.md#offer-a-model). Show how a candidate earns approval and how the team controls access through MaaS.

Follow a team modernizing an order service. A missing order should produce a useful error without exposing customer details. The first three demos can stand alone or form part of the [modernization walkthrough](demos/README.md). AI Ops with OCP5 stands alone.

| Demonstration | Customer question | Evidence to show |
| --- | --- | --- |
| [Enterprise AI Development](demos/enterprise-development/README.md) | What does a successful code change cost? | Run the same tests on two serving configurations. Compare latency, token usage and estimated GPU cost per accepted change. |
| [Enterprise RAG](demos/enterprise-rag/README.md) | Which standard informed the change, and who can read it? | Trace an answer to a document revision, change the standard and repeat with a restricted identity. |
| [Enterprise Agents](demos/enterprise-agents/README.md) | What can an agent do on our behalf? | Trace a proposed change, a denied action, an independent review, a human decision and access revocation. |
| [AI Ops with OCP5](demos/ai-ops/README.md) | Can AI help us run the cluster without losing control of it? | Trace an investigation, a refused write and a fix that a person approves. |

## Architecture

### Red Hat’s metal to agents framework

Red Hat describes [four software layers on a hardware foundation](https://www.redhat.com/en/blog/what-metal-agents-navigating-architecture-enterprise-ai). Read from the hardware up to see how a workload becomes a governed service. Hybrid cloud and accelerator choice let enterprises decide where to run that workload.

```mermaid
flowchart BT
    H["Hardware foundation · Compute and accelerator choice"]
    I["AI infrastructure · Orchestration and resource sharing"]
    S["Inference services · Model performance and token economics"]
    M["Model services · Access, governance and data integration"]
    A["Agent services · Tools, identity and controlled execution"]
    H --> I --> S --> M --> A
```

### How this project divides responsibility

[ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) groups the hardware foundation, AI infrastructure, inference and model services under Enterprise AI Platform. The independent consumer modules, including AI Ops, use its governed models. The [dependency graph](gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph) shows how core readiness, inference services and model lifecycle fit together.

```mermaid
flowchart BT
    subgraph Platform["Enterprise AI Platform"]
        C["platform-core"]
        I["platform-inference"]
        P["platform-model-lifecycle"]
        C --> I
        C --> P
        I --> P
    end
    P --> D["AI Development Platform"]
    P --> E["Enterprise Data"]
    P --> A["Agentic AI"]
    P --> O["AI Ops"]
```

| Area | Responsibility in this project | Outcome to demonstrate |
| --- | --- | --- |
| **Enterprise AI Platform** | Provision GPUs and shared services, serve models and evaluate them before publication through Models-as-a-Service (MaaS). | Show why a model was approved, who can call it and what capacity they used. |
| **AI Development Platform** | Provide workspaces, coding assistants, templates and delivery workflows. | Measure the cost of a tested, accepted code change. |
| **Enterprise Data** | Ingest, tag and retrieve authorized content. Track its origin, evaluate answers and apply application guardrails. | Connect enterprise data to models and agents while preserving access rules and source history. |
| **Agentic AI** | Isolate execution, assign identities, govern tool access and trace actions across the agent lifecycle. | Scale agentic workflows with clear limits and accountable human decisions. |
| **AI Ops** | Install and operate OpenShift Lightspeed. Plan governed cluster tools and human-approved remediation. | Shorten an investigation while a person decides what changes. |

### Where the data goes

All model consumers use MaaS, including embedding, reranking and evaluation calls. Platform owns the gateway, shared policies and model publication. A private endpoint describes network access. The model’s hosting location determines where inference runs. An approved external provider receives the content routed to it, which can include code and retrieved passages. Tool calls can send data separately. The walkthroughs use synthetic inputs and assume on-cluster inference.

## How deployment will work

1. **Check the environment and bootstrap OpenShift GitOps.** Start with the [preinstalled RHDP cluster on AWS](deployment/environments/rhdp-aws/README.md) and its read-only [preflight](deployment/environments/rhdp-aws/README.md#preflight), then run [bootstrap](gitops/bootstrap/README.md#deploy).
2. **Bring up `platform-core`.** Every complete profile requires [all 15 core components](gitops/01-enterprise-ai-platform/ARCHITECTURE.md), including GPUs, object storage and MLflow. [Core readiness](gitops/01-enterprise-ai-platform/ARCHITECTURE.md#readiness-gates) is independent of model publication.
3. **Prepare `platform-inference`.** Verify the [serving runtime and hardware profile](gitops/01-enterprise-ai-platform/inference-services/README.md) before deploying a model.
4. **Qualify models with `platform-model-lifecycle`.** Restrict candidates to evaluators through MaaS. Follow the [model lifecycle](gitops/01-enterprise-ai-platform/model-lifecycle/README.md) to verify access controls, capability, performance, cost and safety before human approval and promotion.
5. **Run the selected demo.** Enterprise RAG can run without the developer portal or agent runtime. Additional [profiles](deployment/profiles/README.md) reuse approved models and shared Applications.

The mandatory baseline, generative AI scope, MaaS-only model access and single-owner GitOps profiles are [project decisions](PROJECT.md). See the [deploy, resume and rebuild checks](deployment/environments/rhdp-aws/README.md#lifecycle) for the reference environment. Portability across sites and savings from self-hosting remain to be measured. See [Platform operations](gitops/01-enterprise-ai-platform/README.md) for release and readiness evidence.

## Repository map

| Path | Purpose |
| --- | --- |
| [gitops/](gitops/README.md) | [Bootstrap](gitops/bootstrap/README.md), [Applications](gitops/applications/), [demo components](gitops/demos/README.md) and five reusable modules |
| [demos/](demos/README.md) | Scenario walkthroughs, example applications and fixtures |
| [deployment/](deployment/README.md) | Environments, profiles and shared automation |
| [docs/](docs/) | [Architectural decisions](docs/decisions/) and supporting guidance |

The five reusable modules are [01 Enterprise AI Platform](gitops/01-enterprise-ai-platform/README.md), [02 AI Development Platform](gitops/02-ai-development-platform/README.md), [03 Enterprise Data](gitops/03-enterprise-data/README.md), [04 Agentic AI](gitops/04-agentic-ai/README.md) and [05 AI Ops](gitops/05-ai-ops/README.md).

Each GitOps component keeps its documentation, dependency declaration and checks beside `manifests/`. Argo CD will reconcile only the manifests or a selected overlay. Module numbers guide navigation. Dependencies determine deployment order.

See the [project charter](PROJECT.md) for decision authority and [agent instructions](AGENTS.md) for working in this repository.

## Contributing

Start with the [engineering and lifecycle guide](CONTRIBUTING.md), including the offline checks and Red Hat support references. See [the agent harness](.agents/README.md) for tool setup and [the backlog](BACKLOG.md) for known gaps.

## Red Hat perspectives

These articles explain the design goals. Use [release-specific documentation](CONTRIBUTING.md#platform-lifecycle) to establish support and configuration.

- **Inference services** — [Why agentic AI needs an open inference stack](https://www.redhat.com/en/blog/why-agentic-ai-needs-open-inference-stack) and [From inference to agents](https://www.redhat.com/en/blog/inference-agentic-ai-scaling-enterprise-foundation-red-hat-ai-34) connect serving efficiency with evaluation and operational control.
- **Data** — [Enterprise AI needs a data strategy](https://www.redhat.com/en/blog/enterprise-ai-needs-data-strategy-not-just-model-strategy) explains lineage and access. [Deploy an enterprise RAG chatbot](https://developers.redhat.com/articles/2026/01/29/deploy-enterprise-rag-chatbot-red-hat-openshift-ai) illustrates a retrieval workflow.
- **Agents** — [AI agents are reshaping enterprise applications](https://www.redhat.com/en/blog/ai-agents-are-reshaping-enterprise-applications-red-hat-ai-evolving-them) covers platform controls. [Bring Your Own Agent with OpenClaw](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition) illustrates how those controls apply to a third-party agent.
