# Red Hat AI — From Metal to Agents

**From token consumers to token providers**

A developer asks for a code change. An agent reads the project standards, edits the application, runs tests and asks for a review. How much inference did that change consume? Which documents did the agent see? Who could approve the result?

**rhai-demo** explores how an enterprise can answer those questions on Red Hat OpenShift AI. A platform team can serve private models on shared infrastructure and offer governed access to other teams. Developers get a common way to use models, connect authorized knowledge and delegate work while retaining human control.

> **Project status** — See [versions.yaml](versions.yaml) for approved release targets and the [Platform review](platform/README.md#review-status) for compatibility evidence. Exact builds, GitOps resources, profiles, runnable demos and live validation are pending. There is no deployment command yet.

## One application, three demonstrations

Follow a team modernizing an order service. A missing order should produce a useful error without exposing customer details. Each demo can stand alone or form part of the [modernization walkthrough](demos/README.md).

| Demonstration | Customer question | Evidence to show |
| --- | --- | --- |
| [Enterprise AI Development](demos/enterprise-development/README.md) | What does a successful code change cost? | Run the same tests on two serving configurations. Compare latency, token usage and estimated GPU cost per accepted change. |
| [Enterprise RAG](demos/enterprise-rag/README.md) | Which standard informed the change, and who can read it? | Trace an answer to a document revision, change the standard and repeat with a restricted identity. |
| [Collaborative AI Agents](demos/collaborative-agents/README.md) | What can an agent do on our behalf? | Trace a proposed change, a denied action, an independent review, a human decision and access revocation. |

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

The modules group work by owner. For example, model services span Platform’s access policies, Inference’s published models and Data’s integration with authorized knowledge. The arrows show the shared foundation. The [Platform dependency graph](platform/ARCHITECTURE.md#dependency-graph) defines deployment order.

```mermaid
flowchart BT
    P["Platform · Governance, observability and security"]
    P --> I["Inference · Serve and optimize models"]
    P --> D["Data · Connect authorized knowledge"]
    P --> A["Agents · Govern actions and tools"]
```

| Area | Responsibility in this project | Outcome to demonstrate |
| --- | --- | --- |
| **Platform** | Share GPU capacity, identity, storage, authenticated serving infrastructure, Models-as-a-Service (MaaS), monitoring and MLflow. | Offer self-service access with quotas and show which team used the capacity. |
| **Inference** | Select models from the catalog, manage versions and hardware profiles, deploy, publish and tune models. | Deliver fast, flexible and efficient inference at a measurable cost per task. |
| **Data** | Ingest, tag and retrieve authorized content. Track its origin, evaluate answers and apply application guardrails. | Connect enterprise data to models and agents while preserving access rules and source history. |
| **Agents** | Isolate execution, assign identities, govern tool access and trace actions across the agent lifecycle. | Scale agentic workflows with clear limits and accountable human decisions. |

### Where the data goes

All model consumers use MaaS, including embedding, reranking and evaluation calls. Platform owns the gateway and shared policies. Inference publishes individual models. A private endpoint describes network access. The model’s hosting location determines where inference runs. An approved external provider receives the content routed to it, which can include code and retrieved passages. Tool calls can send data separately. The walkthroughs use synthetic inputs and assume on-cluster inference.

## How deployment will work

1. **Check the environment and bootstrap OpenShift GitOps.** Start with the [preinstalled RHDP cluster on AWS](environments/rhdp-aws/README.md).
2. **Bring up the shared Platform.** Every complete profile requires [all 15 Platform components](platform/ARCHITECTURE.md), including GPUs, object storage and MLflow. [Platform readiness](platform/ARCHITECTURE.md#readiness-gates) is independent of model publication.
3. **Publish and verify the model.** Inference publishes behind restricted access. Verify model policies, permitted and denied requests, and throttling through MaaS before opening access to consumers.
4. **Run the selected demo.** Enterprise RAG can run without the developer portal or agent runtime. Additional profiles reuse shared Applications.

The mandatory baseline, generative AI scope, MaaS-only model access and single-owner GitOps profiles are [project decisions](PROJECT.md). See the [deploy, resume and rebuild checks](environments/rhdp-aws/README.md#lifecycle) for the reference environment. Portability across sites and savings from self-hosting remain to be measured. See [Platform operations](platform/README.md) for release and readiness evidence.

## Repository map

| Path | Purpose |
| --- | --- |
| [platform/](platform/), [inference/](inference/), [data/](data/), [agents/](agents/) | Capability guides, deployment logic and validation |
| [demos/](demos/) | Walkthroughs, example applications and scenario inputs |
| [gitops/bootstrap/](gitops/bootstrap/) and [gitops/applications/](gitops/applications/) | GitOps initialization and Argo CD Application definitions |
| [gitops/platform/](gitops/platform/), [gitops/inference/](gitops/inference/), [gitops/data/](gitops/data/), [gitops/agents/](gitops/agents/), [gitops/demos/](gitops/demos/) | Desired state grouped by owner |
| [environments/rhdp-aws/](environments/rhdp-aws/) | Reference cluster, provisioning options and lifecycle checks |
| [profiles/](profiles/) | Selections of capabilities and demos with their dependencies |
| [scripts/](scripts/) and [docs/](docs/) | Shared automation and operating guidance |
| [PROJECT.md](PROJECT.md) and [docs/decisions/](docs/decisions/) | Project charter, decision authority and architectural decision records |
| [AGENTS.md](AGENTS.md) and [.agents/skills/](.agents/skills/) | Contributor instructions and repeatable reviews for coding agents |

## Contributing

Start with the [engineering and lifecycle guide](CONTRIBUTING.md), including the offline checks and Red Hat support references. See [the agent harness](.agents/README.md) for tool setup and [the backlog](BACKLOG.md) for known gaps.

## Red Hat perspectives

These articles explain the design goals. Use [release-specific documentation](CONTRIBUTING.md#platform-lifecycle) to establish support and configuration.

- **Inference** — [Why agentic AI needs an open inference stack](https://www.redhat.com/en/blog/why-agentic-ai-needs-open-inference-stack) and [From inference to agents](https://www.redhat.com/en/blog/inference-agentic-ai-scaling-enterprise-foundation-red-hat-ai-34) connect serving efficiency with evaluation and operational control.
- **Data** — [Enterprise AI needs a data strategy](https://www.redhat.com/en/blog/enterprise-ai-needs-data-strategy-not-just-model-strategy) explains lineage and access. [Deploy an enterprise RAG chatbot](https://developers.redhat.com/articles/2026/01/29/deploy-enterprise-rag-chatbot-red-hat-openshift-ai) illustrates a retrieval workflow.
- **Agents** — [AI agents are reshaping enterprise applications](https://www.redhat.com/en/blog/ai-agents-are-reshaping-enterprise-applications-red-hat-ai-evolving-them) covers platform controls. [Bring Your Own Agent with OpenClaw](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition) illustrates how those controls apply to a third-party agent.
