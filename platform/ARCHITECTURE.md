# Platform architecture

This is the protected inventory and dependency graph for [rhai-demo](../PROJECT.md#component-contract). Changes to membership, ownership, prerequisites or readiness gates require explicit [owner approval](../PROJECT.md#who-decides). See [ADR 0013](../docs/decisions/0013-protected-platform-architecture.md) for ownership, [ADR 0014](../docs/decisions/0014-platform-operator-and-readiness-order.md) for installation order and [Platform operations](README.md) for release evidence and validation.

## Environment boundary

[ADR 0016](../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md) defines the handoff for [rhdp-aws](../environments/rhdp-aws/README.md). Discover the supplied administrator, identity configuration, base nodes and Lightspeed installation before bootstrap. RHDP owns the cluster and base nodes. Platform provisions additional GPU workers and demo access. Preserve the supplied administrator and existing identity sources.

Platform takes over Lightspeed configuration and operations after checking the existing writer and agreeing a handoff. Inference publishes a suitable model through MaaS. Verify the governed route before enabling Lightspeed for demo users. Lightspeed readiness is separate from Platform readiness.

## Mandatory components

Verify the existing OpenShift cluster and the proposed OpenShift AI release against [versions.yaml](../versions.yaml). Bootstrap OpenShift GitOps separately under `gitops/bootstrap/`. The bootstrap controller must be able to reconcile Applications before any managed component starts.

All 15 components are mandatory in every complete profile. The graph key identifies a node below. Use the full component ID in `component.yaml` and `gitops/applications/<id>.yaml`. Paths are relative to `gitops/platform/` for desired state and `platform/` for operational checks.

| Key | Component ID | Path | Responsibility |
| --- | --- | --- | --- |
| RHOAI | `platform-rhoai-operator` | `openshift-ai/operator` | OpenShift AI Operator and APIs |
| OBSOP | `platform-observability-operators` | `observability/operators` | Monitoring Operators, including Cluster Observability Operator |
| MAASOPS | `platform-maas-operators` | `governance/maas-operators` | Connectivity Link, Kuadrant, gateway and TLS prerequisites |
| WORKERS | `platform-gpu-workers` | `compute/gpu-workers` | Additional GPU workers, separate from the base workers |
| NFD | `platform-node-feature-discovery` | `compute/node-feature-discovery` | Node Feature Discovery and hardware labels |
| STORE | `platform-object-storage` | `storage/object-storage` | S3-compatible storage and bucket provisioning |
| CORE | `platform-rhoai-core` | `openshift-ai/core` | Shared OpenShift AI resources, Kueue integration and serving controllers |
| NVIDIA | `platform-nvidia-gpu-operator` | `compute/nvidia-gpu-operator` | GPU drivers, device plugin and telemetry |
| ACCESS | `platform-access` | `identity/access` | Demo identity configuration, users, groups and persona permissions |
| KUEUE | `platform-kueue` | `compute/kueue` | Red Hat build of Kueue Operator and admission service checks |
| DB | `platform-maas-database` | `governance/maas-database` | PostgreSQL for MaaS key management and retained data |
| ML | `platform-mlflow` | `shared-services/mlflow` | MLflow instances, tracking configuration and artifact connections |
| OBS | `platform-observability` | `observability/monitoring` | Platform, user workload and GPU monitoring |
| QUOTAS | `platform-gpu-quotas` | `compute/gpu-quotas` | GPU resource flavors, queues and quotas |
| MAAS | `platform-maas` | `governance/maas` | MaaS access, keys, policies, quotas, rate limits and usage controls |

## Shared resource ownership

| Sole GitOps owner | Scope |
| --- | --- |
| `platform-rhoai-core` | `DSCInitialization` including shared telemetry settings, `DataScienceCluster` including Kueue integration, serving, MLflow Operator, AI Gateway and MaaS enablement, and `OdhDashboardConfig` including dashboard flags |
| `platform-mlflow` | MLflow instance resources and references to tracking and artifact stores |
| `platform-maas-operators` | Connectivity Link installation, Kuadrant configuration, gateway infrastructure and TLS prerequisites |
| `platform-maas` | Tenant access configuration, database connection binding and shared policies on the existing gateway |

Other Applications and scripts may read these shared resources. They must never render, patch or take ownership of them. Submit any required change to the three shared resources through Core alone. Leave controller-generated resources and status with their controllers.

Platform enables authenticated distributed inference with llm-d for the project’s private models. Inference owns model-specific hardware profiles, runtimes, deployment, tuning and publication. No model or demo is needed to bring up Platform. All model consumers use MaaS.

## Dependency graph

Arrows run from prerequisite to consumer. Each arrow between components is a direct `requires` entry. The seven roots after bootstrap use `requires: []`. Only the 15 inventory rows are managed components. Dotted arrows show environment and consumer checks outside the component graph. Independent branches may proceed in parallel. The two outgoing edges from Connectivity Link represent distinct checks within the same Application. Core needs the installed Operator APIs. MaaS needs the reconciled service after Core.

```mermaid
flowchart TD
    OCP["RHDP AWS · existing OpenShift cluster"]
    CHECK["Environment preflight"]
    OLS["Verify Lightspeed installation and ownership"]
    MODEL["Verified model through MaaS"]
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
    READY{"Platform Ready"}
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
    READY --> Inference
    READY --> Data
    READY --> Agents
    Inference -.-> MODEL
    MODEL -.-> CONFIG
    OLS -.-> CONFIG
```

## Readiness gates

1. **Before Core.** Check configured cert-manager as a cluster prerequisite for Kueue. Stop if it is unavailable. Verify both the Red Hat build of Kueue Operator and Connectivity Link are installed and expose their APIs. Use the Operator readiness checks here. Requiring a Kueue instance or a ready Kuadrant instance at this point could block the Core reconciliation needed to bring them up. Keep model access closed.
2. **Core.** Reconcile the shared resources, including `spec.components.kueue.managementState: Unmanaged` and `autoCreateQueues: false` on the DSC. Verify integration, dashboard and serving controllers. Core may enable dependencies needed by Connectivity Link. Do not wait here for downstream MaaS policies, a published model or a test request.
3. **GPU quotas.** Core brings in the Kueue Operator transitively. After activation, verify the Kueue instance, webhook and admission APIs. Combine them with allocatable NVIDIA capacity before reconciling resource flavors and queues. Verify usable quota and single queue ownership.
4. **MaaS.** Core supplies the serving controllers and the Connectivity Link component owns Kuadrant, gateway and TLS resources throughout. After Core, check controller dependencies, one ready Kuadrant instance, a programmed gateway and working TLS. Verify observability, access and PostgreSQL before configuring MaaS. Require the expected gateway policies to exist and report `Enforced=True`. A missing dependency, missing policy or failed check blocks access.
5. **Platform Ready.** GPU quotas, MLflow and MaaS together cover all 15 components. Require healthy Applications synced to the intended revisions and passing read-only checks, including final gateway health. A targeted operation cannot certify Platform.
6. **Before consumer access.** Inference publishes a model behind restricted access. Check each expected model policy, deny requests with missing or invalid credentials, prove authorized access and exercise throttling before opening the route to consumers. Keep these functional checks separate from Platform readiness.

If a selected build cannot satisfy this order, stop and review the evidence with the owner. Never bypass health checks, disable authentication or add another writer to resolve a cycle.
