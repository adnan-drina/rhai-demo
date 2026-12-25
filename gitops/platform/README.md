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

**Design status** — Use [versions.yaml](../../versions.yaml) for approved product targets and channels. All 17 components of `openshift-ai-foundation` are implemented and have a guide. The components of `models-as-a-service` are [planned](#models-as-a-service-planned). The table describes the evidence to collect. Routine updates here cannot change a dependency, owner or gate.

## Before the first Application

1. **Check the supplied environment.** Run [preflight](../../deployment/environments/rhdp-aws/README.md#preflight) and resolve what it reports. It covers the checks below except regional GPU quota and capacity, which need AWS or RHDP. Compare [RHDP inputs](../../deployment/environments/rhdp-aws/environment.yaml) with the actual cluster, base nodes and administrator. Discover identity providers and existing users. Pre-created demo users and an external identity provider are not assumed. Verify releases, subscriptions, catalog and registry access, network connectivity, DNS, ingress, default persistent storage and regional GPU capacity. Check cert-manager before installing Kueue.
2. **Bootstrap GitOps separately** with [its own command](../../deployment/bootstrap/README.md#deploy). Establish OpenShift GitOps, Argo CD, resource tracking, the AppProject and permissions. Verify that the controller can read the repository and reconcile in the intended scope. Keep its lifecycle separate from the Applications it manages.

For a restart or replacement, follow the [RHDP lifecycle checks](../../deployment/environments/rhdp-aws/README.md#lifecycle). Verify the existing environment before resuming. Repeat preflight and bootstrap on a replacement cluster.

## Review status

**Reviewed 2026-12-23.** [Red Hat’s support matrix](https://access.redhat.com/kb/rhoai-supported-configs) includes OpenShift 5.0 for OpenShift AI 3.6. Verify the actual builds, platform architecture, accelerator stack and [Operator support windows](https://access.redhat.com/support/policy/updates/openshift_operators) before rollout. The targets for OpenShift GitOps, Connectivity Link, Kueue and the three observability Operators also list OpenShift 5.0. Their component READMEs record available builds and support dates. OpenShift Data Foundation, Node Feature Discovery and the NVIDIA GPU Operator were installed on 2026-12-25.

State of the reference cluster on 2026-12-25:

| State | Components |
| --- | --- |
| Deployed and verified | [Bootstrap](../../deployment/bootstrap/README.md) and all 17 components of `openshift-ai-foundation`, with all functional tests passed at commit `da9a1d8` while a GPU ran |
| Deployed and confirmed by the owner in the browser | [Gen AI Studio with the OGX Operator](components/openshift-ai/README.md#gen-ai-studio): Qwen as an AI asset endpoint, a Playground that answers `ai-admin` and a trace of it. Also the pages for [storage](components/openshift-data-foundation/README.md) and [GPU metrics](components/gpu-operator-certified/README.md). |
| Known limitations | [OBS-1](components/observability-operators/README.md#support) until 2027-01-24, GPU-1, GPU-2, ODF-1, OGX-1 and QWEN-1 in the [index](#component-index) |
| Accepted | The owner [accepted the Foundation](../../demos/enterprise-ai-platform/README.md#foundation-acceptance) on 2026-12-25 |
| Waived at the acceptance, not verified | Steps 1–3 with both users, storage from a workbench, and a direct request to the model by each user. The [acceptance session](../../demos/enterprise-ai-platform/README.md#acceptance-session) describes them. |
| Follow-up after the acceptance | [Database restores and a pipeline with the sandbox bucket](../../BACKLOG.md#component-deployment), and the same deployment on a [fresh environment](../../BACKLOG.md#rhdp-validation) |
| Planned | [Models-as-a-Service](#models-as-a-service-planned) |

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
| [platform-maas](#models-as-a-service-planned) | Persistent database ready and reachable by its service identity, Kuadrant ready, gateway programmed, TLS and database binding verified, expected policies enforced | Pending | — |

## Models-as-a-Service, planned

Task 006 adds `platform-maas` with its PostgreSQL in `components/models-as-a-service`, and `platform-model-publication` and `platform-external-models` in `models/`. The [architecture](ARCHITECTURE.md#models-as-a-service) already defines their owners and dependencies, and [stages 09–11](ARCHITECTURE.md#deployment-stages). Their directories and guides arrive with the implementation. Until then this section keeps the requirements that were reviewed on 2026-12-23 for OpenShift AI 3.6.

**Database** — `platform-maas` owns PostgreSQL, its credentials and the connection binding. Keep persistent data independent of gateway policies.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| PostgreSQL | [Infrastructure requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | This release calls for separately provisioned PostgreSQL 14 or newer for API keys. Provider and supported update path remain open. | Verify service connectivity and database version. Exercise backup and recovery before migration. | Pending |
| Namespace | [Database Secret](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | From 3.5 onward resolve the infrastructure namespace from the tenant status before binding `maas-db-config`. Check for a legacy location on upgrade. On 2026-12-25, with MaaS off, neither the default namespace `redhat-ai-gateway-infra` nor the tenant API existed. Stage 09 therefore creates the credentials, and stage 10 creates this Secret once the namespace exists. If MaaS is already on by then, Red Hat’s procedure restarts `maas-api`. | Verify namespace, reference and connectivity without printing credentials. | Pending |

**Access and policy** — Core alone activates the AI Gateway and MaaS, in stage 10. The shared policies follow in stage 11, because they need the controllers and APIs that this brings. After Core and inference readiness, Platform restricts candidates to evaluators and [requires approval](models/README.md#model-lifecycle) before granting consumer access. The [readiness gates](ARCHITECTURE.md#readiness-gates) require checks of Kuadrant and gateway health before Core activates MaaS, and of the MaaS controllers and database before the policies. Verify policies after creation. Test model access only after restricted publication.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Gateway prerequisites | [Deployment checks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Wait for Core, access, observability and PostgreSQL. Recheck Connectivity Link before configuring access. | Require one ready Kuadrant instance, a programmed MaaS gateway and Authorino TLS. | Pending |
| Platform authentication | [LLMInferenceService authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configure_llminferenceservice_authentication) | Keep platform authentication enabled for the shared serving path. Verify actual enforcement even when defaults enable it. | Check identity and API access before publication. Test valid, missing and invalid credentials after publication. | Pending |
| Gen AI Studio | [Enable MaaS](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_enable_mass) and [Playground with MaaS](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground) | Set `modelAsService: true` and `inferencePriorityField: true` in the overlay of Core. OGX and `genAiStudio` are already on. A Playground needs no API key and consumes the quota of the subscription. The guide also names `externalModels`, but the [dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) says that new installations cannot set this field. | As `ai-developer`, create a Playground in `demo-sandbox`, which holds no model of its own, and select the subscription. | Pending |
| Gateway selection | [Models-as-a-Service deployments](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-gateway_discovery_for_llmd) | Distinguish `maas-default-gateway` from the default llm-d gateway `openshift-ai-inference`. Check the published route and namespace permissions. | Verify the governed gateway is used and access cannot bypass policy. | Pending |
| Enforcement | [MaaS known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Check the expected gateway policies at Platform readiness and model policies on restricted publication. Missing or unenforced policies block access. | Verify `Enforced=True`, denied unauthenticated access and effective rate limits before allowing consumers. | Pending |
| Token limits | [MaaS metering limitations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Quotas start with `/v1/chat/completions` only. In 3.6, `/v1/messages` and `/v1/responses` can bypass subscription token counting, so consumers must not reach them. Do not infer token enforcement from successful authentication. | Test counters and refusal at quota independently for each route before use. | Pending |
| Endpoint coverage | [MaaS support and known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Review metering by route. Embedding model governance is Technology Preview in 3.6. Verify support for each Enterprise RAG endpoint separately. | Prove usage and throttling per route. Hold unverified routes for review and keep the MaaS boundary. | Pending |

## Updating a component

Use the existing **Product alignment** section in its component README. Follow [ADR 0012](../../CONTRIBUTING.md#component-documentation) and the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle).

1. **Check the catalog.** Follow [ADR 0015](../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md) for selections and upgrades. Link the product target from the component README and record the deployment pin, observed version, update strategy, support status and next deadline.
2. **Update the affected rows in the same change as the configuration.** Link the exact release and chapter, manifest and field. Explain significant choices briefly and link the approved ADR for architectural decisions. Replace planned checks with dated results and a safe evidence reference. Keep an unverified row **Pending**.
3. **Record exceptions once.** Mark the row **Deviation** and link its ID to a short note below the table. Include the difference from the cited guidance, reason, affected profiles, risk and support impact, mitigation, verification, recovery, owner approval reference and date, and review or removal trigger. Obtain approval before implementation. Link ongoing limitations from the [backlog](../../BACKLOG.md).
4. **On upgrade**, compare old and new guidance, release notes and defaults. Reopen affected rows, including dependencies and previous exceptions. Check recovery and retained data. After verification, update the index with the summary and any exception links. Use **Aligned** only when all applicable checks pass and no exception remains. Git history retains earlier decisions and evidence.

## Functional validation

Keep functional evidence separate. Demonstrate GPU workload admission, an authenticated object write, read and cleanup, an MLflow run with a metric and retrievable artifact, allowed and denied persona access, and MaaS authentication before publishing a model. Use isolated test resources and document cleanup for any writes.

Platform owns model hardware profiles and publication. Follow the [model lifecycle](models/README.md#model-lifecycle) before promotion. After restricted publication, verify missing and invalid credentials are denied, valid requests succeed and quotas, rate limits and usage work through MaaS before allowing consumers. Every solution uses the same governed path, including embedding, reranking and evaluation calls. Each owns its experiments and datasets and reuses the shared services. Additional distributed tracing, showback and advanced dashboards are outside the readiness gate.
