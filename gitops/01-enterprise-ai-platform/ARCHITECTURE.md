# Enterprise AI Platform architecture

This is the protected inventory and dependency graph for [rhai-demo](../../PROJECT.md#component-contract). Changes to membership, ownership, prerequisites or readiness gates require explicit [owner approval](../../PROJECT.md#who-decides). See [ADR 0013](../../docs/decisions/0013-protected-platform-architecture.md) for ownership and installation order. See [Platform operations](README.md) for release evidence and validation.

## Environment boundary

[ADR 0016](../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md) defines the handoff for [rhdp-aws](../../deployment/environments/rhdp-aws/README.md). Discover the supplied administrator, identity configuration and base nodes before bootstrap. RHDP owns the cluster and base nodes. Platform provisions additional GPU workers and demo access. Preserve the supplied administrator and existing identity sources.

[AI Ops](../05-ai-ops/README.md) owns the complete OpenShift Lightspeed lifecycle under [ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). Platform publishes a suitable approved model through MaaS. Verify the governed route before enabling Lightspeed for demo users. AI Ops readiness is separate from Platform readiness.

## Deployment profiles

[ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) defines two [profiles](../../deployment/profiles/README.md) within Enterprise AI Platform. They share this inventory.

| Profile | Prerequisites | Scope and handoff |
| --- | --- | --- |
| `openshift-ai-foundation` | Environment preflight and GitOps bootstrap | 17 components from GPU infrastructure to the first private model, including storage, identity, scheduling, MLflow, observability, the model registry and evaluation. Only administrators and automated checks can call the model. |
| `models-as-a-service` | `openshift-ai-foundation` | MaaS with its database, then the publication of private and of external models. [Baseline qualification](model-lifecycle/README.md) and human approval come before any consumer gets access. |

Resolve shared components once. Keep the owners below when a profile adds a capability.

## Mandatory components

Verify the existing OpenShift cluster and the proposed OpenShift AI release against [versions.yaml](../../versions.yaml). Bootstrap OpenShift GitOps separately under `gitops/bootstrap/`. The bootstrap controller must be able to reconcile Applications before any managed component starts.

A complete deployment includes every component of the selected profile. The graph key identifies a node below. Use the full component ID in `component.yaml` and `application.yaml`. Paths are relative to `gitops/01-enterprise-ai-platform/`. Each directory holds everything its component needs. See [ADR 0020](../../docs/decisions/0020-repository-layout-and-component-ownership.md).

### OpenShift AI Foundation

| Key | Component ID | Path | Responsibility |
| --- | --- | --- | --- |
| RHOAI | `platform-rhoai-operator` | `infrastructure/openshift-ai/operator` | OpenShift AI Operator and APIs |
| OBSOP | `platform-observability-operators` | `observability/operators` | Monitoring Operators, including Cluster Observability Operator |
| MAASOPS | `platform-maas-operators` | `governance/maas-operators` | Connectivity Link, Kuadrant, Authorino TLS and the gateways for models |
| KUEUE | `platform-kueue` | `infrastructure/compute/kueue` | Red Hat build of Kueue Operator and admission service checks |
| WORKERS | `platform-gpu-workers` | `infrastructure/compute/gpu-workers` | Additional GPU workers, separate from the base workers |
| NFD | `platform-node-feature-discovery` | `infrastructure/compute/node-feature-discovery` | Node Feature Discovery and hardware labels |
| STORE | `platform-object-storage` | `infrastructure/storage/object-storage` | OpenShift Data Foundation with a standalone Multicloud Object Gateway for S3 buckets. No Ceph. |
| NVIDIA | `platform-nvidia-gpu-operator` | `infrastructure/compute/nvidia-gpu-operator` | GPU drivers, device plugin and telemetry |
| CORE | `platform-rhoai-core` | `infrastructure/openshift-ai/core` | Shared OpenShift AI resources, Kueue integration and serving controllers |
| ACCESS | `platform-access` | `infrastructure/identity/access` | Demo users, groups, projects and persona permissions |
| OBS | `platform-observability` | `observability/monitoring` | Platform, user workload and GPU monitoring |
| QUOTAS | `platform-gpu-quotas` | `infrastructure/compute/gpu-quotas` | GPU resource flavors, queues and quotas |
| ML | `platform-mlflow` | `model-services/mlflow` | MLflow instances, tracking configuration and artifact connections |
| REG | `platform-model-registry` | `model-services/model-registry` | Central model registry with its database, access and registered models |
| EVAL | `platform-evaluation` | `model-services/evaluation` | EvalHub with its database, evaluation project, tools and collections |
| INFER | `platform-inference-services` | `inference-services` | Hardware profiles, runtime settings and checks that the inference gateway enforces authentication |
| QWEN | `platform-model-qwen3-8-27b` | `models/qwen3-8-27b` | First private model, deployed with llm-d |

### Models-as-a-Service

| Key | Component ID | Path | Responsibility |
| --- | --- | --- | --- |
| DB | `platform-maas-database` | `governance/maas-database` | PostgreSQL for MaaS key management and retained data |
| MAAS | `platform-maas` | `governance/maas` | MaaS access, keys, shared policies, quotas, rate limits and usage controls |
| PUB | `platform-model-publication` | `governance/model-publication` | Publication of approved private models to their audience through MaaS |
| EXT | `platform-external-models` | `governance/external-models` | Approved external providers and models, their credentials and their publication through MaaS |

## Shared resource ownership

| Sole GitOps owner | Scope |
| --- | --- |
| `platform-rhoai-core` | `DSCInitialization` including shared telemetry settings, `DataScienceCluster` including Kueue integration, serving, MLflow Operator, AI Gateway and MaaS enablement, and `OdhDashboardConfig` including dashboard flags. Also the permission that lets OpenShift AI write its monitoring resources in `redhat-ods-monitoring`. |
| `platform-mlflow` | MLflow instance resources and references to tracking and artifact stores |
| `platform-maas-operators` | Connectivity Link installation, Kuadrant configuration, gateway infrastructure and TLS prerequisites |
| `platform-model-qwen3-8-27b` | Its `LLMInferenceService`, including the gateway that it uses. Each further private model gets its own component. |
| `platform-maas` | Tenant access configuration, database connection binding and shared policies on the MaaS gateway |
| `platform-model-publication` | MaaS references, access policies and subscriptions for private models |
| `platform-external-models` | External providers and models, with their MaaS references, access policies and subscriptions |

Other Applications and scripts may read these shared resources. They must never render, patch or take ownership of them. Submit any required change to the three shared OpenShift AI resources through Core alone. Leave controller-generated resources and status with their controllers.

OpenShift AI creates `DSCInitialization/default-dsci` and `OdhDashboardConfig/odh-dashboard-config` itself. Core may take over exactly these two in place, after a person names the resource and only while nothing else owns it. No component may adopt any other existing resource.

Consumers own their ObjectBucketClaims on the shared object storage. Ordinary volumes use the cluster’s EBS storage class `gp3-csi`. MLflow, the model registry, EvalHub and MaaS each own a separate PostgreSQL instance, so one can be recovered without the others.

## Private model serving

Private models use `LLMInferenceService` (llm-d) from the first deployment, so the same deployment serves both profiles.

1. **Foundation.** The model uses the gateway `openshift-ai-inference`, which is reachable only inside the cluster. Connectivity Link checks each token and requires permission to read that one `LLMInferenceService`. Administrators and a dedicated service account for automated checks have it. Developers do not.
2. **Models-as-a-Service.** After MaaS passes its checks, the model’s gateway reference changes to `maas-default-gateway`. `platform-model-publication` then publishes it to the approved audience. The model is not redeployed and the first gateway no longer reaches it.

All consumers use MaaS. The first gateway is never a consumer route.

## Dependency graph

Arrows run from prerequisite to consumer. Each solid arrow is a direct `requires` entry, and the component check rejects any difference. The seven roots after bootstrap use `requires: []`. Dotted arrows show environment checks, profile milestones and release gates, which stay out of `requires`. Independent branches may proceed in parallel. Consumer modules independently select the approved models they need.

```mermaid
flowchart TD
    OCP["RHDP AWS · existing OpenShift cluster"] -.-> CHECK["Environment preflight"]
    CHECK -.-> BOOT["GitOps bootstrap"]
    subgraph FOUNDATION["openshift-ai-foundation"]
        RHOAI["OpenShift AI Operator"]
        OBSOP["Observability Operators"]
        MAASOPS["Connectivity Link, Kuadrant and gateways"]
        KUEUE["Kueue Operator after cert-manager check"]
        WORKERS["GPU workers"]
        NFD["Node Feature Discovery"]
        STORE["Object storage"]
        CORE["OpenShift AI Core · DSC integration"]
        NVIDIA["NVIDIA GPU Operator"]
        ACCESS["Users, groups and projects"]
        OBS["Observability"]
        QUOTAS["Kueue admission and GPU quotas"]
        ML["MLflow"]
        REG["Model registry"]
        EVAL["Evaluation"]
        INFER["Inference services"]
        QWEN["First private model"]
    end
    subgraph GOVERNED["models-as-a-service"]
        DB["MaaS database"]
        MAAS["MaaS"]
        PUB["Private model publication"]
        EXT["External models"]
    end
    BOOT -.-> RHOAI & OBSOP & MAASOPS & KUEUE & WORKERS & NFD & STORE
    RHOAI --> CORE
    OBSOP --> CORE
    MAASOPS --> CORE
    KUEUE --> CORE
    WORKERS --> NVIDIA
    NFD --> NVIDIA
    CORE --> ACCESS
    CORE --> OBS
    NVIDIA --> OBS
    CORE --> QUOTAS
    NVIDIA --> QUOTAS
    ACCESS --> QUOTAS
    CORE --> ML
    STORE --> ML
    CORE --> REG
    ACCESS --> REG
    ML --> EVAL
    ACCESS --> EVAL
    QUOTAS --> INFER
    INFER --> QWEN
    REG --> QWEN
    READY{"Foundation ready · consumer access closed"}
    QWEN -.-> READY
    OBS -.-> READY
    EVAL -.-> READY
    CORE --> DB
    MAASOPS --> MAAS
    CORE --> MAAS
    DB --> MAAS
    ACCESS --> MAAS
    OBS --> MAAS
    READY -.-> MAAS
    MAAS --> PUB
    QWEN --> PUB
    MAAS --> EXT
    QUALIFY["Baseline qualification through restricted MaaS access"]
    APPROVAL{"Human approval for intended use"}
    PUB -.-> QUALIFY
    EXT -.-> QUALIFY
    EVAL -.-> QUALIFY
    QUALIFY -.->|Pass| APPROVAL
    APPROVAL -.->|Approved model| CONSUMERS["AI Development · Enterprise Data · Agentic AI · AI Ops"]
```

## Readiness gates

Here **Core** refers to the `platform-rhoai-core` component.

1. **Before Core.** Check configured cert-manager as a cluster prerequisite for Kueue. Stop if it is unavailable. Verify that the Red Hat build of Kueue Operator is installed and serves its APIs, without requiring a Kueue instance. Verify Connectivity Link, one ready Kuadrant instance with Authorino TLS and a programmed inference gateway without routes. The model controllers then find authentication in place when Core starts them.
2. **Core.** Reconcile the shared resources, including `spec.components.kueue.managementState: Unmanaged` and `autoCreateQueues: false` on the DSC. Verify integration, dashboard and serving controllers. Do not wait here for downstream policies, a published model or a test request.
3. **GPU quotas.** Verify the Kueue instance, webhook and admission APIs. Combine them with allocatable NVIDIA capacity before relying on resource flavors and queues. Verify usable quota and single queue ownership.
4. **Inference access.** Before the first model, require the gateway’s authentication policy to report `Enforced=True` over TLS. Connectivity Link accepts every request if it started without its dependencies, so a missing policy or failed check blocks the model.
5. **Foundation ready.** All 17 components pass their read-only checks with healthy Applications on the intended revisions. An authorized administrator and the automated check receive an answer from the private model. Requests without a token, with an invalid token and from a developer are denied. A targeted operation cannot certify the profile.
6. **MaaS.** Verify the MaaS gateway, observability, access and PostgreSQL before configuring MaaS. Require its policies to exist and report `Enforced=True`. A missing dependency, missing policy or failed check blocks access.
7. **Candidate ready for evaluation.** Restrict MaaS access to evaluators. Verify permitted evaluator requests, denial of ordinary users and missing or invalid credentials, throttling and usage attribution. Block direct access outside the governed route.
8. **Approved for consumption.** Follow the [model lifecycle](model-lifecycle/README.md). Require passing evidence and explicit human approval for the tested revision, configuration and audience. Verify access for the intended consumers and denial for others. If any check fails, keep access closed. Model rejection does not invalidate a healthy Foundation.

GPU capacity can be paused. While it is, components that need a GPU report pending and the profile is not ready.

If a selected build cannot satisfy this order, stop and review the evidence with the owner. Never bypass health checks, disable authentication or add another writer to resolve a cycle.
