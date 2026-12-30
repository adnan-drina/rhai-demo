# Enterprise AI Platform

The Platform lets a team offer governed AI models on its own infrastructure. It brings up GPUs, shared AI services and a first private model, and then opens approved models to users with permissions, budgets and usage records. Every [solution](../README.md#solutions) builds on it.

## What the Platform delivers

The owner confirmed this scope of the Foundation on 2026-12-25. `apply openshift-ai-foundation` has to reproduce it [without a person on the way](../../deployment/README.md#start-on-a-new-cluster).

| Area | Result |
| --- | --- |
| Access | `ai-admin` and `ai-developer` with [their rights](cluster-configs/users-and-projects/README.md#architecture), and the projects **Demo sandbox**, **Private models** and **Model evaluation** |
| Working in projects | Workbenches, AI Pipelines and [buckets with ready connections](cluster-configs/users-and-projects/README.md) in **Demo sandbox** |
| Models | Catalog, `demo-registry` with the approved version, and [Qwen3.8 27B](models/qwen3-8-27b/README.md) on one GPU behind an authenticated gateway |
| Gen AI Studio | Qwen as an AI asset endpoint for administrators, and Playgrounds with optional tracing. A person creates a Playground, so none is delivered. |
| Shared services | MLflow, EvalHub, object storage, and GPU quotas with hardware profiles |
| Observability | Metrics, alerts and traces for `ai-admin`, and the [GPU dashboard](components/gpu-operator-certified/README.md#architecture) and storage pages in the OpenShift console |

Models-as-a-Service (MaaS) then opens the same model to approved users: restricted evaluation, human approval, subscriptions, token budgets and usage, and shared tools for assistants.

## Deployment profiles

Two profiles share the same components. Deploy the first one alone, or continue with the second.

| Profile | You get |
| --- | --- |
| `openshift-ai-foundation` | A private model that only administrators and automated checks can call |
| `models-as-a-service` | Governed access to the same model for developers, applications and agents |

An optional stage adds [models of external providers](models/external-models/README.md) for evaluators. No profile depends on it. The architecture lists the [stages](ARCHITECTURE.md#deployment-stages).

## Deployment and operations

The [deployment guide](../../deployment/README.md#start-on-a-new-cluster) leads through both profiles, including the environment, the bootstrap, approvals, GPU cost and recovery. The targets are `openshift-ai-foundation`, `models-as-a-service` and, for every stage, `platform`. `./deployment/deploy.sh status` shows what a cluster has.

Each component has a guide for its configuration, operation, Red Hat alignment and evidence. The [component inventory](ARCHITECTURE.md#component-inventory-and-ownership) links to all of them. [components/](components/) holds products, [cluster-configs/](cluster-configs/) settings of the cluster, and [models/](models/README.md) the models with their way from candidate to approved service.

## Demonstrations

| Demonstration | Shows |
| --- | --- |
| [Enterprise AI Platform](../../demos/enterprise-ai-platform/README.md) | The Foundation |
| [Models-as-a-Service](../../demos/models-as-a-service/README.md) | Governed access |
| [Model Evaluation](../../demos/model-evaluation/README.md) | How we choose a model |

## Acceptance and known limitations

The owner accepted the Platform on an environment that no longer exists. That supports the design and the model approval. A new environment needs its own checks and [acceptance](ARCHITECTURE.md#acceptance). The one of 2026-12-30 [passed all checks and tests](../../deployment/README.md#what-happens-on-the-way). The [backlog](../../docs/BACKLOG.md#current-priorities) says what is still open. Every date in a component guide is evidence from the environment of that day.

| Part | Accepted by the owner |
| --- | --- |
| Foundation | 2026-12-28, [without waivers](../../demos/enterprise-ai-platform/README.md#fresh-environment) |
| Models-as-a-Service | 2026-12-28, [with the checks of both users](../../demos/models-as-a-service/README.md#fresh-environment) |
| [External models](models/external-models/README.md) | Optional and for evaluators only, with [accounting gaps](models/external-models/README.md#limitations) |

The guides explain the approved exceptions and the known limitations. The [backlog](../../docs/BACKLOG.md#known-limitations) says when the open ones close.

| Area | Exceptions and limitations |
| --- | --- |
| OpenShift AI | [OGX-1](components/openshift-ai/README.md#limitations), [MAAS-4](components/openshift-ai/README.md#login-of-the-page-usage) |
| GPU | [GPU-1](cluster-configs/gpu-workers/README.md#limitations), [GPU-2](components/gpu-operator-certified/README.md#limitations) |
| Storage | [ODF-1](components/openshift-data-foundation/README.md#approval-of-dependencies) |
| Observability | [OBS-1](components/observability-operators/README.md#support) |
| Private model | [QWEN-1, MAAS-1](models/qwen3-8-27b/README.md#limitations) |
| Governed access | [MAAS-2, MAAS-3](components/models-as-a-service/README.md#limitations) |
| Tools for assistants | [MCP-1, MCP-2, MCP-4](components/openshift-mcp-servers/README.md#limitations) |
| External models | [EXT-1](models/external-models/README.md#limitations) |

## Architecture and further reading

- [Architecture](ARCHITECTURE.md) — components, owners, dependencies, readiness, and which [product capabilities](ARCHITECTURE.md#product-capabilities) we adopt
- [Model lifecycle](models/README.md#model-lifecycle) — from candidate to approved service
- [Lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) for upgrades
- [GitOps guide](../README.md#place-a-component) — add or change a component
- [Backlog](../../docs/BACKLOG.md) — open work and decisions
