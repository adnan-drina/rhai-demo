# Enterprise AI Platform

The Platform lets a team offer governed AI models on its own infrastructure. It brings up GPUs, shared AI services and a first private model, and then opens approved models to users with permissions, budgets and usage records. Every [solution](../README.md#solutions) builds on it.

## What the Platform delivers

Two profiles share the same components. Deploy the first one alone, or continue with the second.

| Profile | You get | See it |
| --- | --- | --- |
| `openshift-ai-foundation` | GPU infrastructure, storage, monitoring and OpenShift AI with a private model. Only administrators and automated checks can call it. | [Enterprise AI Platform](../../demos/enterprise-ai-platform/README.md) |
| `models-as-a-service` | The same model through Models-as-a-Service (MaaS): restricted evaluation, human approval, subscriptions, token budgets and usage, and shared tools for assistants | [Models-as-a-Service](../../demos/models-as-a-service/README.md) |

One optional stage adds models of external providers for evaluators. No profile depends on it.

### The Foundation in detail

`apply openshift-ai-foundation` has to reproduce this scope, which the owner confirmed on 2026-12-25, [without a person on the way](../../deployment/README.md#start-on-a-new-cluster).

| Area | Result |
| --- | --- |
| Access | `ai-admin` and `ai-developer` with [their rights](cluster-configs/users-and-projects/README.md#architecture), and the projects **Demo sandbox**, **Private models** and **Model evaluation** |
| Working in projects | Workbenches, AI Pipelines and [buckets with ready connections](cluster-configs/users-and-projects/README.md) in **Demo sandbox** |
| Models | Catalog, `demo-registry` with the approved version, and [Qwen3.8 27B](models/qwen3-8-27b/README.md) on one GPU behind an authenticated gateway |
| Gen AI Studio | Qwen as an AI asset endpoint for administrators, and Playgrounds with optional tracing. A person creates a Playground, so none is delivered. |
| Shared services | MLflow, EvalHub, object storage, and GPU quotas with hardware profiles |
| Observability | Metrics, alerts and traces for `ai-admin`, and the [GPU dashboard](components/gpu-operator-certified/README.md#architecture) and storage pages in the OpenShift console |

## Review status

| Part | State on 2026-12-28 |
| --- | --- |
| Foundation | [Accepted by the owner](../../demos/enterprise-ai-platform/README.md#foundation-acceptance) on 2026-12-25, with three waived checks |
| Models-as-a-Service | Deployed, and both mandatory tests passed. The owner [approved the promotion](models/qwen3-8-27b/README.md#promotion-decision) of Qwen on 2026-12-28. The [MaaS Portal](components/openshift-ai/README.md#maas-portal) is live, and `ai-developer` [verified access, metering and key revocation](../../demos/models-as-a-service/README.md#profile-acceptance) on the reference cluster. |
| MCP servers and external model on the reference cluster | Deployed. The functional test of the MCP servers passed. Gen AI Studio [shows an error](components/openshift-mcp-servers/README.md#further-limitations) for one of them. External inference is operational for evaluators, with authentication and usage verified. [Isolation between subscriptions and the spending restrictions at the provider](models/external-models/README.md#verify) are pending. |
| Fresh environment | Deployed as far as the MCP servers on 2026-12-28. The five mandatory Foundation tests passed, and the architect [validated the Foundation independently](../../demos/enterprise-ai-platform/README.md#fresh-environment). The NVIDIA dashboard failed at first and works since a correction. The owner accepted the Foundation the same day at `c0b9a9e`, without waivers. Both mandatory tests of [Models-as-a-Service](../../demos/models-as-a-service/README.md#fresh-environment) passed at `ec16f9c`, and both users completed their checks. The owner accepted the profile the same day at `d3514ad`. The MCP servers followed at `cb58fa9` with the [MCP Gateway](components/openshift-mcp-servers/README.md#mcp-gateway-for-assistants), the subscriptions for [coding assistants](models/model-publication/README.md#coding-assistants) and [OpenShift Lightspeed](models/model-publication/README.md#openshift-lightspeed), and the [data source for charts](cluster-configs/monitoring/README.md). Its functional tests passed. |
| External models, fresh environment | [Three providers](models/external-models/README.md), deployed at `e058457` on 2026-12-28 for evaluators only. All three answer and refuse callers outside the audience. MaaS [does not count every request](models/external-models/README.md#limitations) of GPT-6 Luna. |

The README of each component holds its evidence.

## Deploy and validate

Check the [environment](../../deployment/environments/rhdp-aws/README.md#preflight) and run the [bootstrap](../../deployment/bootstrap/README.md) first. The [deployment guide](../../deployment/README.md#start-on-a-new-cluster) then leads through both profiles, including approvals, GPU cost and recovery.

```bash
./deployment/deploy.sh plan openshift-ai-foundation
```

```bash
./deployment/deploy.sh apply openshift-ai-foundation
```

```bash
./deployment/deploy.sh validate openshift-ai-foundation
```

`validate` only reads. `test` runs the [functional tests](../../deployment/README.md#test) that an [acceptance](ARCHITECTURE.md#acceptance) needs.

## Components

[components/](components/) holds products, [cluster-configs/](cluster-configs/) settings of the cluster, and [models/](models/README.md) the models with their way from candidate to approved service. Each guide explains configuration, operation, Red Hat alignment and evidence.

| Area | Component guide | Exceptions and limitations |
| --- | --- | --- |
| OpenShift AI | [OpenShift AI](components/openshift-ai/README.md), `platform-rhoai-operator` and `platform-rhoai-core` | [OGX-1](components/openshift-ai/README.md#limitations) |
| GPU and scheduling | [GPU workers](cluster-configs/gpu-workers/README.md) | [GPU-1](cluster-configs/gpu-workers/README.md#limitations) |
| | [NVIDIA GPU Operator](components/gpu-operator-certified/README.md) | [GPU-2](components/gpu-operator-certified/README.md#limitations) |
| | [Node Feature Discovery](components/nfd/README.md), [Kueue](components/redhat-build-of-kueue/README.md), [GPU quotas](cluster-configs/gpu-quotas/README.md) and [hardware profiles](cluster-configs/hardware-profiles/README.md) | |
| Storage | [OpenShift Data Foundation](components/openshift-data-foundation/README.md) | [ODF-1](components/openshift-data-foundation/README.md#approval-of-dependencies) |
| Access | [Users and projects](cluster-configs/users-and-projects/README.md) | |
| Observability | [Observability Operators](components/observability-operators/README.md) | [OBS-1](components/observability-operators/README.md#support) |
| | [Monitoring](cluster-configs/monitoring/README.md) | |
| Models and evidence | [Model registry](components/model-registry/README.md), [MLflow](components/mlflow/README.md) and [EvalHub](components/evalhub/README.md) | |
| Private model | [Qwen3.8 27B](models/qwen3-8-27b/README.md) | [QWEN-1, MAAS-1](models/qwen3-8-27b/README.md#limitations) |
| Optional and temporary | [Qwen3.8 27B FP8](models/qwen3-8-27b-fp8/README.md), a candidate for comparison | [QWEN-2, MAAS-1](models/qwen3-8-27b-fp8/README.md#limitations) |
| Governed access | [Connectivity Link](components/redhat-connectivity-link/README.md) with the gateways, [Models-as-a-Service](components/models-as-a-service/README.md) and [model publication](models/model-publication/README.md) | |
| Tools for assistants | [MCP servers and MCP Gateway](components/openshift-mcp-servers/README.md) | [MCP-1, MCP-2, MCP-4](components/openshift-mcp-servers/README.md#limitations) |
| Optional | [External models](models/external-models/README.md) | [EXT-1](models/external-models/README.md#limitations) |

## Learn more

- [Architecture](ARCHITECTURE.md) — stages, owners, dependencies, readiness, and which [product capabilities](ARCHITECTURE.md#product-capabilities) we adopt
- [Lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) for upgrades
- [GitOps guide](../README.md#place-a-component) — add or change a component
- [Backlog](../../BACKLOG.md) — open work, decisions and known limitations
