# Enterprise AI Platform

The Platform is the mandatory foundation of every [solution](../README.md#solutions). It already delivers the first one, governed model inference: approved private and external models that authorized users call through Models-as-a-Service.

Two profiles lead there, and their [stages](ARCHITECTURE.md#deployment-stages) decide how far to deploy. The second one is planned, so the Platform is [not complete yet](#review-status).

1. `openshift-ai-foundation` brings up the GPU infrastructure, storage, identity, monitoring, OpenShift AI with its model services and Gen AI Studio, and the first [private model](models/README.md). Its [walkthrough](../../demos/enterprise-ai-platform/README.md) shows the result.
2. `models-as-a-service` adds [governed access](#models-as-a-service-planned), [qualification](models/README.md#model-lifecycle) and publication. Its [walkthrough](../../demos/models-as-a-service/README.md) follows the same model.

## What the Foundation delivers

The owner confirmed this scope on 2026-12-25. `apply openshift-ai-foundation` has to reproduce it, with the [steps that need a person](../../deployment/README.md#where-a-person-steps-in).

| Area | Result |
| --- | --- |
| Access | `ai-admin` and `ai-developer` with [their rights](cluster-configs/users-and-projects/README.md#architecture), and the projects **Demo sandbox**, **Private models** and **Model evaluation** |
| Working in projects | Workbenches and AI Pipelines, and buckets for files, models and pipelines with ready connections in **Demo sandbox**. [Users and projects](cluster-configs/users-and-projects/README.md) lists them. |
| Models | Catalog, `demo-registry` with the approved version, and [Qwen3.8 27B](models/qwen3-8-27b/README.md) on one GPU behind an authenticated gateway |
| Gen AI Studio | Qwen as an AI asset endpoint for administrators, and Playgrounds with optional tracing. A person creates a Playground, so none is delivered. |
| Shared services | MLflow, EvalHub, object storage, and GPU quotas with hardware profiles |
| Observability | Metrics, alerts and traces for `ai-admin`, and the [GPU dashboard](components/gpu-operator-certified/README.md#architecture) and storage pages in the OpenShift console |
| Not included | MaaS, external models, benchmarks, Trainer, and any access of developers to the model |

The [walkthrough](../../demos/enterprise-ai-platform/README.md) shows it, and its [acceptance table](../../demos/enterprise-ai-platform/README.md#foundation-acceptance) holds the evidence.

## Directories

| Directory | What to find there |
| --- | --- |
| [components/](components/) | Products, such as [OpenShift AI](components/openshift-ai/README.md), [Kueue](components/redhat-build-of-kueue/README.md) and [MLflow](components/mlflow/README.md) |
| [cluster-configs/](cluster-configs/) | Settings of the cluster, such as [GPU workers](cluster-configs/gpu-workers/README.md) and [users and projects](cluster-configs/users-and-projects/README.md) |
| [models/](models/README.md) | Each model and the way from candidate to approved service |

## Platform operations and Red Hat alignment

See the [protected inventory, ownership and dependency graph](ARCHITECTURE.md) for the architecture referenced by [ADR 0012](../../docs/decisions/0012-modular-component-and-deployment-contract.md). [ADR 0013](../../docs/decisions/0013-protected-platform-architecture.md) records the separation of architecture and operational evidence.

**Design status** — Use [versions.yaml](../../versions.yaml) for approved product targets and channels. All 17 components of `openshift-ai-foundation` are implemented and have a guide. Of `models-as-a-service`, [`platform-maas`](components/models-as-a-service/README.md) and [`platform-model-publication`](models/model-publication/README.md) are deployed, and [what is still open](#models-as-a-service-planned) follows below. The table describes the evidence to collect. Routine updates here cannot change a dependency, owner or gate.

## Before the first Application

1. **Check the supplied environment.** Run [preflight](../../deployment/environments/rhdp-aws/README.md#preflight) and resolve what it reports. It covers the checks below except regional GPU quota and capacity, which need AWS or RHDP. Compare [RHDP inputs](../../deployment/environments/rhdp-aws/environment.yaml) with the actual cluster, base nodes and administrator. Discover identity providers and existing users. Pre-created demo users and an external identity provider are not assumed. Verify releases, subscriptions, catalog and registry access, network connectivity, DNS, ingress, default persistent storage and regional GPU capacity. Check cert-manager before installing Kueue.
2. **Bootstrap GitOps separately** with [its own command](../../deployment/bootstrap/README.md#deploy). Establish OpenShift GitOps, Argo CD, resource tracking, the AppProject and permissions. Verify that the controller can read the repository and reconcile in the intended scope. Keep its lifecycle separate from the Applications it manages.

For a restart or replacement, follow the [RHDP lifecycle checks](../../deployment/environments/rhdp-aws/README.md#lifecycle). Verify the existing environment before resuming. Repeat preflight and bootstrap on a replacement cluster.

## Review status

**Reviewed 2026-12-23.** [Red Hat’s support matrix](https://access.redhat.com/kb/rhoai-supported-configs) includes OpenShift 5.0 for OpenShift AI 3.6. Verify the actual builds, platform architecture, accelerator stack and [Operator support windows](https://access.redhat.com/support/policy/updates/openshift_operators) before rollout. The targets for OpenShift GitOps, Connectivity Link, Kueue and the three observability Operators also list OpenShift 5.0. Their component READMEs record available builds and support dates. OpenShift Data Foundation, Node Feature Discovery and the NVIDIA GPU Operator were installed on 2026-12-25.

State of the reference cluster on 2026-12-26:

| State | Components |
| --- | --- |
| Deployed and verified | [Bootstrap](../../deployment/bootstrap/README.md) and all 17 components of `openshift-ai-foundation`, with all functional tests passed at commit `da9a1d8` while a GPU ran |
| Deployed and confirmed by the owner in the browser | [Gen AI Studio with the OGX Operator](components/openshift-ai/README.md#gen-ai-studio): Qwen as an AI asset endpoint, a Playground that answers `ai-admin` and a trace of it. Also the pages for [storage](components/openshift-data-foundation/README.md) and [GPU metrics](components/gpu-operator-certified/README.md). |
| Known limitations | [OBS-1](components/observability-operators/README.md#support) until 2027-01-24, GPU-1, GPU-2, ODF-1, OGX-1 and QWEN-1 in the [index](#component-index) |
| Accepted | The owner [accepted the Foundation](../../demos/enterprise-ai-platform/README.md#foundation-acceptance) on 2026-12-25 |
| Waived at the acceptance, not verified | Steps 1–3 with both users, storage from a workbench, and a direct request to the model by each user. The [acceptance session](../../demos/enterprise-ai-platform/README.md#acceptance-session) describes them. |
| Follow-up after the acceptance | [Database restores and a pipeline with the sandbox bucket](../../BACKLOG.md#component-deployment), and the same deployment on a [fresh environment](../../BACKLOG.md#rhdp-validation) |
| Deployed and accepted by the owner on 2026-12-25 | Stage 09 at commit `68fe640`, with the [MaaS gateway](components/redhat-connectivity-link/README.md#architecture) and the [MaaS database](components/models-as-a-service/README.md) |
| Deployed and accepted by the owner on 2026-12-25 | [Stage 10](components/openshift-ai/README.md#models-as-a-service) at commit `48776b1`, which turns on Models-as-a-Service without giving anyone access |
| Deployed, verified and accepted by the owner on 2026-12-26 | Stage 11 with the [restricted publication](models/model-publication/README.md) of Qwen through MaaS, deployed at commit `d997623`. The way back is [tested](models/model-publication/README.md#recovery-and-removal). The approved corrections after an architecture review run since `cdaf2d3`. Both functional tests pass with them. |
| Measured on 2026-12-26 | [Speed, coding and cost of Qwen](models/qwen3-8-27b/README.md#qualification) |
| Deployed, functional tests passed on 2026-12-26 | [Stage 14](ARCHITECTURE.md#deployment-stages) with the [shared MCP servers](components/openshift-mcp-servers/README.md) and [GPT-6 Luna](models/external-models/README.md) for evaluators. The pages in the browser are not checked. |
| Open | Approval of the promotion, access for developers, and the [usage view](../../BACKLOG.md#task-006-models-as-a-service) |

A read-only [environment review](../../deployment/environments/rhdp-aws/README.md#observed-state) on 2026-12-23 recorded the starting point. **Pending** means evidence is incomplete. **—** means deviations have yet to be assessed. The [Platform architecture](ARCHITECTURE.md#readiness-gates) settles the order. The [installation and upgrade checks](../../BACKLOG.md#platform-ordering) remain open.

## Component index

Open a component to see the Red Hat sections, design choices, version constraints and checks. Keep implementation details in the linked README.

| Component | Readiness evidence | Alignment | Deviations |
| --- | --- | --- | --- |
| [Bootstrap](../../deployment/bootstrap/README.md#product-alignment) | Controller, tracking and permissions verified | Pending | — |
| [platform-rhoai-operator](components/openshift-ai/README.md#product-alignment) | Operator available and required APIs served | Pending | — |
| [platform-observability-operators](components/observability-operators/README.md#product-alignment) | Monitoring controllers available and APIs served | Pending | [OBS-1](components/observability-operators/README.md#support) |
| [platform-maas-operators](components/redhat-connectivity-link/README.md#product-alignment) | Before Core, Connectivity Link, Kuadrant and the internal gateway ready | Pending | — |
| [platform-gpu-workers](cluster-configs/gpu-workers/README.md#product-alignment) | Requested GPU machines provisioned and nodes Ready | Pending | [GPU-1](cluster-configs/gpu-workers/README.md#limitations) |
| [platform-node-feature-discovery](components/nfd/README.md#product-alignment) | Discovery running and reporting hardware labels | Pending | — |
| [platform-object-storage](components/openshift-data-foundation/README.md#product-alignment) | S3 endpoint reachable and bucket provisioning available | Pending | [ODF-1](components/openshift-data-foundation/README.md#approval-of-dependencies) |
| [platform-rhoai-core](components/openshift-ai/README.md#product-alignment) | Shared resources reconciled, dashboard, Kueue integration, serving controllers and OGX Operator available | Pending | [OGX-1](components/openshift-ai/README.md#limitations) |
| [platform-nvidia-gpu-operator](components/gpu-operator-certified/README.md#product-alignment) | Drivers and device plugin healthy, GPUs allocatable and telemetry available | Pending | [GPU-2](components/gpu-operator-certified/README.md#limitations) |
| [platform-access](cluster-configs/users-and-projects/README.md#product-alignment) | Demo logins work, supplied admin access is preserved and ai-admin and ai-developer permissions match policy | Pending | — |
| [platform-kueue](components/redhat-build-of-kueue/README.md#product-alignment) | cert-manager verified, Kueue Operator running and APIs served before DSC activation | Pending | — |
| [platform-mlflow](components/mlflow/README.md#product-alignment) | Authorized tracking query succeeds and metadata and artifact stores are accessible | Pending | — |
| [platform-observability](cluster-configs/monitoring/README.md#product-alignment) | Platform, user workload and GPU metrics available | Pending | — |
| [platform-gpu-quotas](cluster-configs/gpu-quotas/README.md#product-alignment) | After Core, admission works and GPU queues expose usable quota | Pending | — |
| [platform-model-registry](components/model-registry/README.md#product-alignment) | Catalog and registry available, approved models registered with their artifact | Pending | — |
| [platform-evaluation](components/evalhub/README.md#product-alignment) | EvalHub ready with its tools, collections and evaluation project | Pending | — |
| [platform-inference-services](cluster-configs/hardware-profiles/README.md#product-alignment) | Serving controllers and GPU profile available, gateway authenticated | Pending | — |
| [platform-model-qwen3-8-27b](models/qwen3-8-27b/README.md#product-alignment) | Approved artifact admitted, healthy and refused to callers without permission | Pending | [QWEN-1](models/qwen3-8-27b/README.md#limitations) |
| [platform-maas](components/models-as-a-service/README.md#product-alignment) | Persistent database ready and reachable by its service identity, Kuadrant ready, gateway programmed, TLS and database binding verified, expected policies enforced | Pending | — |
| [platform-model-publication](models/model-publication/README.md#product-alignment) | Restricted access works through MaaS, everyone else is refused and the former route is closed | Pending | [MAAS-1](models/qwen3-8-27b/README.md#limitations) |
| [platform-mcp-servers](components/openshift-mcp-servers/README.md#product-alignment) | Permitted tools work, and Secrets, other projects and callers without permission are refused | Passed on 2026-12-26 | [MCP-1, MCP-2](components/openshift-mcp-servers/README.md#limitations) |
| [platform-external-models](models/external-models/README.md#product-alignment) | An evaluator gets an answer through MaaS, everyone else is refused | Passed on 2026-12-26 | [EXT-1](models/external-models/README.md#limitations) |

## Models-as-a-Service, planned

[Stages 09–13](ARCHITECTURE.md#deployment-stages) add it, and the [architecture](ARCHITECTURE.md#models-as-a-service) defines the owners and dependencies. Each requirement now stands with its component:

| Subject | Component |
| --- | --- |
| Gateway and public address | [Connectivity Link](components/redhat-connectivity-link/README.md#architecture) |
| Activation and dashboard pages | [OpenShift AI](components/openshift-ai/README.md#models-as-a-service) |
| Database, authentication, limits and usage | [Models-as-a-Service](components/models-as-a-service/README.md) |
| Audience, budgets and the published endpoint | [Model publication](models/model-publication/README.md) |
| Models of external providers | [External models](models/external-models/README.md) |

This section keeps what is still open, reviewed on 2026-12-25 for OpenShift AI 3.6.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Playground for developers | [Playground with MaaS](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground) | Needs no API key and consumes the quota of the subscription. In the Foundation its requests reached the model only through `/v1/chat/completions`, as the log of the gateway showed on 2026-12-25. | After the promotion, create one as `ai-developer` in `demo-sandbox`, which holds no model of its own, and check the counters. | Pending |
| Other endpoints | [MaaS support and known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | In 3.6, `/v1/messages` and `/v1/responses` bypass token counting, so [consumers must not reach them](models/qwen3-8-27b/README.md#access-through-models-as-a-service). Governance of embedding models is a Technology Preview. | Prove usage and throttling for each further endpoint before anyone uses it, also for Enterprise RAG. | Pending |

## Updating a component

Use the existing **Product alignment** section in its component README. Follow [ADR 0012](../../CONTRIBUTING.md#component-documentation) and the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle).

1. **Check the catalog.** Follow [ADR 0015](../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md) for selections and upgrades. Link the product target from the component README and record the deployment pin, observed version, update strategy, support status and next deadline.
2. **Update the affected rows in the same change as the configuration.** Link the exact release and chapter, manifest and field. Explain significant choices briefly and link the approved ADR for architectural decisions. Replace planned checks with dated results and a safe evidence reference. Keep an unverified row **Pending**.
3. **Record exceptions once.** Mark the row **Deviation** and link its ID to a short note below the table. Include the difference from the cited guidance, reason, affected profiles, risk and support impact, mitigation, verification, recovery, owner approval reference and date, and review or removal trigger. Obtain approval before implementation. Link ongoing limitations from the [backlog](../../BACKLOG.md).
4. **On upgrade**, compare old and new guidance, release notes and defaults. Reopen affected rows, including dependencies and previous exceptions. Check recovery and retained data. After verification, update the index with the summary and any exception links. Use **Aligned** only when all applicable checks pass and no exception remains. Git history retains earlier decisions and evidence.

## Functional validation

Keep functional evidence separate. Demonstrate GPU workload admission, an authenticated object write, read and cleanup, an MLflow run with a metric and retrievable artifact, allowed and denied persona access, and MaaS authentication before publishing a model. Use isolated test resources and document cleanup for any writes.

Platform owns model hardware profiles and publication. Follow the [model lifecycle](models/README.md#model-lifecycle) before promotion. After restricted publication, verify missing and invalid credentials are denied, valid requests succeed and quotas, rate limits and usage work through MaaS before allowing consumers. Every solution uses the same governed path, including embedding, reranking and evaluation calls. Each owns its experiments and datasets and reuses the shared services. Additional distributed tracing, showback and advanced dashboards are outside the readiness gate.
