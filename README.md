# Red Hat AI — From Metal to Agents

**From token consumers to token providers**

A developer asks for a code change. An agent reads the project standards, edits the application, runs tests and asks for a review. How much inference did that change consume? Which documents did the agent see? Who could approve the result?

**rhai-demo** explores how an enterprise can answer those questions on Red Hat OpenShift AI. A platform team can serve private models on shared infrastructure and offer governed access to other teams. Developers get a common way to use models, connect authorized knowledge and delegate work while retaining human control.

> **Project status** — In December 2026 the owner accepted both Platform profiles, AI Development and AI Ops, on an environment that no longer exists. Every new environment needs its own deployment and acceptance. The [Platform review](gitops/platform/README.md#acceptance-and-known-limitations) and the [backlog](docs/BACKLOG.md#current-priorities) say where we stand. Enterprise Data and Agentic AI are planned.

## Demo walkthroughs

> Which model is running, who can call it, what does it cost, and who approves what an agent does?

- **The Platform, in this order** — [Enterprise AI Platform](demos/enterprise-ai-platform/README.md) brings up a private model. [Model evaluation and selection](demos/model-evaluation/README.md) compares two versions of that model. [Models-as-a-Service](demos/models-as-a-service/README.md) gives developers access to the selected version within a token budget.
- **The solutions, each by itself** — [Enterprise AI Development](demos/enterprise-development/README.md) follows a code change through its checks to a human decision. [AI Ops with OCP5](demos/ai-ops/README.md) lets an assistant investigate a fault, and a person approves the fix.
- **Planned** — [AI Security](demos/ai-security/README.md), [Enterprise RAG](demos/enterprise-rag/README.md) and [Enterprise Agents](demos/enterprise-agents/README.md).

The [walkthrough catalog](demos/README.md#walkthrough-catalog) says what each one asks and shows, and what it needs.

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

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

| Layer | Contains | Selection |
| --- | --- | --- |
| **Platform** | The hardware foundation, AI infrastructure, inference and model services, with integrated enterprise model inference | Always |
| **Solutions** | AI Development Platform, Enterprise Data, Agentic AI and AI Ops | Each one by itself |

Bootstrap installs the GitOps infrastructure that delivers both. It has its own lifecycle. [ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) defines the layers, and the [dependency graph](gitops/platform/ARCHITECTURE.md#dependency-graph) shows how the components of both Platform profiles fit together. This division is our own. Red Hat’s layers above are product guidance.

```mermaid
flowchart BT
    B["Bootstrap · OpenShift GitOps"]
    subgraph Platform["Platform · Enterprise AI Platform with integrated model inference"]
        F["openshift-ai-foundation"]
        G["models-as-a-service"]
        F --> G
    end
    subgraph Solutions["Solutions · each one by itself"]
        D["AI Development Platform"]
        E["Enterprise Data"]
        A["Agentic AI"]
        O["AI Ops"]
    end
    B -. "delivers" .-> Platform
    B -. "delivers" .-> Solutions
    G --> D
    G --> E
    G --> A
    G --> O
```

| Part | Responsibility in this project | Outcome to demonstrate |
| --- | --- | --- |
| **[Enterprise AI Platform](gitops/platform/README.md)**, with integrated model inference | Provision GPUs and shared services, serve models and evaluate them before publication through Models-as-a-Service (MaaS). | Show why a model was approved, who can call it and what capacity they used. |
| **[AI Development Platform](gitops/solutions/ai-appdev/README.md)** | Provide workspaces, coding assistants and delivery workflows. | Follow a tested code change to the person who accepts it. |
| **[Enterprise Data](gitops/solutions/ai-data/README.md)** | Ingest, tag and retrieve authorized content. Track its origin, evaluate answers and apply application guardrails. | Connect enterprise data to models and agents while preserving access rules and source history. |
| **[Agentic AI](gitops/solutions/ai-agents/README.md)** | Isolate execution, assign identities, govern tool access and trace actions across the agent lifecycle. | Scale agentic workflows with clear limits and accountable human decisions. |
| **[AI Ops](gitops/solutions/ai-ops/README.md)** | Install and operate OpenShift Lightspeed, with governed cluster tools and corrections that a person approves. | Shorten an investigation while a person decides what changes. |

### Where the data goes

All solutions use MaaS, including embedding, reranking and evaluation calls. Platform owns the gateway, shared policies and model publication. A private endpoint describes network access. The model’s hosting location determines where inference runs. An approved external provider receives the content routed to it, which can include code and retrieved passages. Tool calls can send data separately. The walkthroughs use synthetic inputs and assume on-cluster inference.

## How deployment works

One command deploys and operates the demonstration. Its [guide](deployment/README.md) covers a fresh cluster, the return after a shutdown and every option.

```bash
./deployment/deploy.sh help
```

1. **Check the environment and bootstrap OpenShift GitOps.** Start with the [preinstalled RHDP cluster on AWS](deployment/environments/rhdp-aws/README.md) and its read-only [preflight](deployment/environments/rhdp-aws/README.md#preflight), then run [bootstrap](deployment/bootstrap/README.md#deploy).
2. **Bring up `openshift-ai-foundation`.** [Its 17 components](gitops/platform/ARCHITECTURE.md#component-inventory-and-ownership) go from GPUs and object storage to the first private model. Administrators can try it in the Playground of Gen AI Studio. Only they and automated checks can call that model.
3. **Add `models-as-a-service`.** Restrict candidates to evaluators through MaaS. Follow the [model lifecycle](gitops/platform/models/README.md#model-lifecycle) to verify access controls, performance, capability and cost for the intended use before human approval and publication. The Platform is then complete and delivers governed inference.
4. **Add the solutions that you need.** Each one deploys without the others and reuses the approved models and shared services. A [demo](demos/README.md) then shows one or more of them. Enterprise RAG, for example, needs neither the developer portal nor the agent runtime.

The mandatory baseline, generative AI scope, MaaS-only model access and single-owner GitOps profiles are [project decisions](docs/README.md). See the [deploy, resume and rebuild checks](deployment/environments/rhdp-aws/README.md#lifecycle) for the reference environment. Portability across sites and savings from self-hosting remain to be measured.

## Repository map

| Path | Purpose |
| --- | --- |
| [gitops/platform/](gitops/platform/README.md) | Enterprise AI Platform, including integrated model inference |
| [gitops/solutions/](gitops/README.md#solutions) | The solutions that build on it, one directory each |
| [demos/](demos/README.md) | Scenarios that show the solutions, one directory each |
| [deployment/](deployment/README.md) | The command `deploy.sh`, the [bootstrap](deployment/bootstrap/README.md), the environments, automation and tests |
| [docs/](docs/README.md) | The project charter with the architectural decisions, and the [backlog](docs/BACKLOG.md) |

See the [project charter](docs/README.md) for decision authority and [agent instructions](AGENTS.md) for working in this repository.

## Contributing

Start with the [engineering and lifecycle guide](CONTRIBUTING.md), including the validation steps and Red Hat support references. See [the agent harness](.agents/README.md) for tool setup and [the backlog](docs/BACKLOG.md) for known gaps.

## Red Hat perspectives

These articles explain the design goals. Use [release-specific documentation](CONTRIBUTING.md#platform-lifecycle) to establish support and configuration.

- **Inference services** — [Why agentic AI needs an open inference stack](https://www.redhat.com/en/blog/why-agentic-ai-needs-open-inference-stack) and [From inference to agents](https://www.redhat.com/en/blog/inference-agentic-ai-scaling-enterprise-foundation-red-hat-ai-34) connect serving efficiency with evaluation and operational control.
- **Data** — [Enterprise AI needs a data strategy](https://www.redhat.com/en/blog/enterprise-ai-needs-data-strategy-not-just-model-strategy) explains lineage and access. [Deploy an enterprise RAG chatbot](https://developers.redhat.com/articles/2026/01/29/deploy-enterprise-rag-chatbot-red-hat-openshift-ai) illustrates a retrieval workflow.
- **Agents** — [AI agents are reshaping enterprise applications](https://www.redhat.com/en/blog/ai-agents-are-reshaping-enterprise-applications-red-hat-ai-evolving-them) covers platform controls. [Bring Your Own Agent with OpenClaw](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition) illustrates how those controls apply to a third-party agent.
