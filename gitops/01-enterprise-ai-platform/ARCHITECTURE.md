# Enterprise AI Platform architecture

This is the protected inventory and dependency graph for [rhai-demo](../../PROJECT.md#component-contract). Changes to membership, ownership, prerequisites or readiness gates require explicit [owner approval](../../PROJECT.md#who-decides). See [ADR 0013](../../docs/decisions/0013-protected-platform-architecture.md) for ownership, [ADR 0014](../../docs/decisions/0014-platform-operator-and-readiness-order.md) for installation order and [Platform operations](README.md) for release evidence and validation.

## Environment boundary

[ADR 0016](../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md) defines the handoff for [rhdp-aws](../../deployment/environments/rhdp-aws/README.md). Discover the supplied administrator, identity configuration, base nodes and Lightspeed installation before bootstrap. RHDP owns the cluster and base nodes. Platform provisions additional GPU workers and demo access. Preserve the supplied administrator and existing identity sources.

Platform takes over Lightspeed configuration and operations after checking the existing writer and agreeing a handoff. Platform publishes a suitable approved model through MaaS. Verify the governed route before enabling Lightspeed for demo users. Lightspeed readiness is separate from Platform readiness.

## Platform deployment layers

[ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) defines three [profiles](../../deployment/profiles/README.md) within Enterprise AI Platform. They share the component inventory. Each profile adds a distinct readiness check.

| Profile | Prerequisites | Scope and handoff |
| --- | --- | --- |
| `platform-core` | Environment preflight and GitOps bootstrap | The 15 components below provide GPU capacity, shared serving controllers, storage, identity, MLflow, observability and MaaS. |
| `platform-inference` | `platform-core` | Verify [inference services](inference-services/README.md) for the selected topology, including runtime configuration, hardware profiles and scaling prerequisites. No model is required. |
| `platform-model-lifecycle` | `platform-core` and `platform-inference` | Use the core’s storage, tracking and access controls together with inference capabilities. Prepare selected [model services](model-services/README.md), evaluate [individual models](models/README.md) and publish approved models through MaaS. |

The lifecycle layer depends directly on both earlier layers. Resolve shared components once. The `platform-core` profile retains separate owners for serving controllers, gateway infrastructure and MaaS policies as listed below. Inference provides the tuning options. Model lifecycle tests and chooses settings for each model. Catalog, registry and evaluation tooling stay outside the mandatory core. Their specific deployment components remain to be selected.

## Mandatory components

Verify the existing OpenShift cluster and the proposed OpenShift AI release against [versions.yaml](../../versions.yaml). Bootstrap OpenShift GitOps separately under `gitops/bootstrap/`. The bootstrap controller must be able to reconcile Applications before any managed component starts.

The `platform-core` profile contains all 15 mandatory components. Every complete profile includes them. The graph key identifies a node below. Use the full component ID in `component.yaml` and `gitops/applications/<id>.yaml`. Paths are relative to `gitops/01-enterprise-ai-platform/`. Each component keeps its checks and metadata at its root and its desired state in `manifests/`. See [ADR 0020](../../docs/decisions/0020-repository-layout-and-component-ownership.md).

| Key | Component ID | Path | Responsibility |
| --- | --- | --- | --- |
| RHOAI | `platform-rhoai-operator` | `infrastructure/openshift-ai/operator` | OpenShift AI Operator and APIs |
| OBSOP | `platform-observability-operators` | `observability/operators` | Monitoring Operators, including Cluster Observability Operator |
| MAASOPS | `platform-maas-operators` | `governance/maas-operators` | Connectivity Link, Kuadrant, gateway and TLS prerequisites |
| WORKERS | `platform-gpu-workers` | `infrastructure/compute/gpu-workers` | Additional GPU workers, separate from the base workers |
| NFD | `platform-node-feature-discovery` | `infrastructure/compute/node-feature-discovery` | Node Feature Discovery and hardware labels |
| STORE | `platform-object-storage` | `infrastructure/storage/object-storage` | S3-compatible storage and bucket provisioning |
| CORE | `platform-rhoai-core` | `infrastructure/openshift-ai/core` | Shared OpenShift AI resources, Kueue integration and serving controllers |
| NVIDIA | `platform-nvidia-gpu-operator` | `infrastructure/compute/nvidia-gpu-operator` | GPU drivers, device plugin and telemetry |
| ACCESS | `platform-access` | `infrastructure/identity/access` | Demo identity configuration, users, groups and persona permissions |
| KUEUE | `platform-kueue` | `infrastructure/compute/kueue` | Red Hat build of Kueue Operator and admission service checks |
| DB | `platform-maas-database` | `governance/maas-database` | PostgreSQL for MaaS key management and retained data |
| ML | `platform-mlflow` | `model-services/mlflow` | MLflow instances, tracking configuration and artifact connections |
| OBS | `platform-observability` | `observability/monitoring` | Platform, user workload and GPU monitoring |
| QUOTAS | `platform-gpu-quotas` | `infrastructure/compute/gpu-quotas` | GPU resource flavors, queues and quotas |
| MAAS | `platform-maas` | `governance/maas` | MaaS access, keys, policies, quotas, rate limits and usage controls |

## Shared resource ownership

| Sole GitOps owner | Scope |
| --- | --- |
| `platform-rhoai-core` | `DSCInitialization` including shared telemetry settings, `DataScienceCluster` including Kueue integration, serving, MLflow Operator, AI Gateway and MaaS enablement, and `OdhDashboardConfig` including dashboard flags |
| `platform-mlflow` | MLflow instance resources and references to tracking and artifact stores |
| `platform-maas-operators` | Connectivity Link installation, Kuadrant configuration, gateway infrastructure and TLS prerequisites |
| `platform-maas` | Tenant access configuration, database connection binding and shared policies on the existing gateway |

Other Applications and scripts may read these shared resources. They must never render, patch or take ownership of them. Submit any required change to the three shared resources through Core alone. Leave controller-generated resources and status with their controllers.

Platform plans authenticated distributed inference with llm-d for private models. All model consumers use MaaS.

## Dependency graph

Arrows run from prerequisite to consumer. Each arrow between components is a direct `requires` entry. The seven roots after bootstrap use `requires: []`. The 15 inventory rows define the core components. Dotted arrows show environment checks, profile prerequisites and model release gates. Keep profile names and readiness milestones out of component `requires` entries. The three consumer modules independently select the approved models they need. Independent branches may proceed in parallel. The two outgoing edges from Connectivity Link represent distinct checks within the same Application. Core needs the installed Operator APIs. MaaS needs the reconciled service after Core.

```mermaid
flowchart TD
    OCP["RHDP AWS · existing OpenShift cluster"]
    CHECK["Environment preflight"]
    OLS["Verify Lightspeed installation and ownership"]
    INFERENCE["platform-inference · Runtime and hardware profiles ready"]
    LIFECYCLE["platform-model-lifecycle · Model services and onboarding"]
    CANDIDATE["Restricted candidate through MaaS"]
    EVAL["Quality, performance, cost, security and safety"]
    APPROVAL{"Human approval for intended use"}
    MODEL["Approved model through MaaS"]
    DEV["AI Development Platform"]
    DATA["Enterprise Data"]
    AGENTS["Agentic AI"]
    CONFIG["Platform operates Lightspeed"]
    BOOT["GitOps bootstrap"]
    RHOAI["OpenShift AI Operator"]
    OBSOP["Observability Operators"]
    WORKERS["GPU workers"]
    NFD["Node Feature Discovery"]
    STORE["Object storage"]
    CORE["OpenShift AI Core · DSC integration"]
    ACCESS["Demo users, groups and access"]
    NVIDIA["NVIDIA GPU Operator"]
    KUEUE["Kueue Operator after cert-manager check"]
    QUOTAS["Kueue admission and GPU quotas"]
    OBS["Observability"]
    ML["MLflow"]
    MAASOPS["Connectivity Link Operator and APIs"]
    DB["MaaS database"]
    MAAS["MaaS · Kuadrant, TLS and policy checks"]
    READY{"platform-core · All 15 components ready"}
    OCP --> CHECK
    CHECK --> BOOT
    CHECK -.-> OLS
    BOOT --> RHOAI
    BOOT --> OBSOP
    BOOT --> MAASOPS
    BOOT --> KUEUE
    BOOT --> WORKERS
    BOOT --> NFD
    BOOT --> STORE
    RHOAI --> CORE
    OBSOP --> CORE
    MAASOPS --> CORE
    KUEUE --> CORE
    CORE --> ACCESS
    WORKERS --> NVIDIA
    NFD --> NVIDIA
    CORE --> QUOTAS
    NVIDIA --> QUOTAS
    CORE --> OBS
    NVIDIA --> OBS
    CORE --> ML
    STORE --> ML
    CORE --> DB
    MAASOPS --> MAAS
    CORE --> MAAS
    DB --> MAAS
    ACCESS --> MAAS
    OBS --> MAAS
    QUOTAS --> READY
    ML --> READY
    MAAS --> READY
    READY -.-> INFERENCE
    READY -.-> LIFECYCLE
    INFERENCE -.-> LIFECYCLE
    LIFECYCLE -.-> CANDIDATE
    CANDIDATE -.-> EVAL
    EVAL -.->|Pass| APPROVAL
    APPROVAL -.->|Approved| MODEL
    MODEL -.-> DEV
    MODEL -.-> DATA
    MODEL -.-> AGENTS
    MODEL -.-> CONFIG
    OLS -.-> CONFIG
```

## Readiness gates

Here **OpenShift AI Core** refers to the `platform-rhoai-core` component. **Platform core ready** covers the entire `platform-core` profile.

1. **Before Core.** Check configured cert-manager as a cluster prerequisite for Kueue. Stop if it is unavailable. Verify both the Red Hat build of Kueue Operator and Connectivity Link are installed and expose their APIs. Use the Operator readiness checks here. Requiring a Kueue instance or a ready Kuadrant instance at this point could block the Core reconciliation needed to bring them up. Keep model access closed.
2. **Core.** Reconcile the shared resources, including `spec.components.kueue.managementState: Unmanaged` and `autoCreateQueues: false` on the DSC. Verify integration, dashboard and serving controllers. Core may enable dependencies needed by Connectivity Link. Do not wait here for downstream MaaS policies, a published model or a test request.
3. **GPU quotas.** Core brings in the Kueue Operator transitively. After activation, verify the Kueue instance, webhook and admission APIs. Combine them with allocatable NVIDIA capacity before reconciling resource flavors and queues. Verify usable quota and single queue ownership.
4. **MaaS.** Core supplies the serving controllers and the Connectivity Link component owns Kuadrant, gateway and TLS resources throughout. After Core, check controller dependencies, one ready Kuadrant instance, a programmed gateway and working TLS. Verify observability, access and PostgreSQL before configuring MaaS. Require the expected gateway policies to exist and report `Enforced=True`. A missing dependency, missing policy or failed check blocks access.
5. **Platform core ready.** GPU quotas, MLflow and MaaS together cover all 15 components. Require healthy Applications synced to the intended revisions and passing read-only checks, including final gateway health. A targeted operation cannot certify Platform.
6. **Inference ready.** After core readiness, check that the selected runtime configuration fits the hardware profile and available GPU capacity. Verify required APIs and scaling prerequisites for the topology. Resolve the [Leader Worker Set question](../../BACKLOG.md#platform-ordering) before enabling a topology that may need it. Keep model requests and benchmarks in the next layer.
7. **Candidate ready for evaluation.** With core and inference ready, verify the selected model services, access to the model artifact or external provider, and MLflow tracking. Onboard the model and restrict MaaS access to evaluators. Verify every expected policy, permitted evaluator requests, denial of ordinary users and missing or invalid credentials, throttling and usage attribution. Block direct access outside the governed route.
8. **Approved for consumption.** Follow the [model lifecycle](model-lifecycle/README.md). Require passing evidence and explicit human approval for the tested revision, configuration and audience. Verify access for the intended consumers and denial for others. If any check fails, keep access closed. Model rejection does not invalidate a healthy core.

If a selected build cannot satisfy this order, stop and review the evidence with the owner. Never bypass health checks, disable authentication or add another writer to resolve a cycle.
