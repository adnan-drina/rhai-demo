# Enterprise AI Platform architecture

This is the protected inventory and dependency graph for [rhai-demo](../../PROJECT.md). It is the only source for these subjects under [ADR 0013](../../docs/decisions/0013-protected-platform-architecture.md). Changes to membership, ownership, prerequisites or readiness gates require explicit [owner approval](../../PROJECT.md#who-decides). See [Platform operations](README.md) for release evidence and validation.

## Place in the architecture

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

This file covers the Platform, the mandatory layer. Integrated model inference is part of it, from GPU infrastructure to governed consumption, with one inventory, one ApplicationSet and one graph. [ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) lists the scope.

The [solutions](../README.md#solutions) build on the complete Platform and reach models through MaaS. Nothing here may depend on a solution or a demo. [Bootstrap](../../deployment/bootstrap/README.md) comes before both and is no component of the Platform. The inventory and the graph describe the target. The [review status](README.md#review-status) shows what is implemented and validated.

## Environment boundary

[ADR 0016](../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md) defines the handoff for [rhdp-aws](../../deployment/environments/rhdp-aws/README.md). Discover the supplied administrator, identity configuration and base nodes before bootstrap. RHDP owns the cluster and base nodes. Platform provisions additional GPU workers and demo access. Preserve the supplied administrator and existing identity sources.

[AI Ops](../solutions/ai-ops/README.md) owns the complete OpenShift Lightspeed lifecycle under [ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). Platform publishes a suitable approved model through MaaS. Verify the governed route before enabling Lightspeed for demo users. AI Ops readiness is separate from Platform readiness.

## Deployment stages

[One ApplicationSet](argocd/base/applicationset.yaml) generates the Application of every component. Its [stages](../../docs/decisions/0012-modular-component-and-deployment-contract.md#composition-and-profiles) are cumulative Kustomize overlays. Start a stage only when the earlier ones are [deployed](../../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness).

| Stage | Adds |
| --- | --- |
| [01-operators](argocd/overlays/01-operators/applications.yaml) | OpenShift AI Operator, observability Operators, Connectivity Link with its gateways, Kueue Operator |
| [02-openshift-ai](argocd/overlays/02-openshift-ai/applications.yaml) | OpenShift AI Core |
| [03-access](argocd/overlays/03-access/applications.yaml) | Users, groups and projects |
| [04-infrastructure](argocd/overlays/04-infrastructure/applications.yaml) | Node Feature Discovery, GPU workers, object storage |
| [05-gpu-operator](argocd/overlays/05-gpu-operator/applications.yaml) | NVIDIA GPU Operator |
| [06-platform-services](argocd/overlays/06-platform-services/applications.yaml) | Observability, GPU quotas, MLflow, model registry |
| [07-inference-and-evaluation](argocd/overlays/07-inference-and-evaluation/applications.yaml) | EvalHub, inference services, and Gen AI Studio with the OGX Operator as part of Core |
| [08-openshift-ai-foundation](argocd/overlays/08-openshift-ai-foundation/applications.yaml) | First private model |

[ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) defines two profiles, which share this inventory. Together they are the complete Platform. `openshift-ai-foundation` is complete with stage 08. The stages of `models-as-a-service` will follow it. Whoever starts them first runs the functional tests of Foundation with a running GPU.

| Profile | Prerequisites | Scope and handoff | Mandatory functional tests |
| --- | --- | --- | --- |
| `openshift-ai-foundation` | Environment preflight and GitOps bootstrap | 17 components from GPU infrastructure to the first private model, including storage, identity, scheduling, MLflow, observability, the model registry, evaluation and Gen AI Studio. Administrators find the model as an AI asset endpoint and can create a Playground for it. Only they and automated checks can call the model. | `platform-object-storage`, `platform-mlflow`, `platform-model-qwen3-8-27b` |
| `models-as-a-service` | `openshift-ai-foundation` | MaaS with its database, then the publication of private and of external models. It extends Core and reuses the OGX Operator and the model deployment of Foundation. Developers use the Playground with a subscription. [Baseline qualification](models/README.md#model-lifecycle) and human approval come before any consumer gets access. | `platform-maas`, `platform-model-publication` |

A profile is validated only when each of its mandatory tests ran and showed its result. What follows a complete profile starts only then, and a solution or demo only after both. Keep the owners below when a profile adds a capability.

The tests of `models-as-a-service` must show this:

| Component | Required functional evidence |
| --- | --- |
| `platform-maas` | Authentication, authorization, quotas, throttling and usage attribution |
| `platform-model-publication` | An approved private model answers its audience, and unauthorized access is denied |
| `platform-external-models` | When enabled: governed external inference and the access controls of the provider |

Passing them approves no model. [Qualification and human approval](models/README.md#model-lifecycle) stay separate, and so does the advanced evaluation of Enterprise Data.

## Mandatory components

Verify the existing OpenShift cluster and the proposed OpenShift AI release against [versions.yaml](../../versions.yaml). [Bootstrap](../../deployment/bootstrap/README.md) OpenShift GitOps separately. The bootstrap controller must be able to reconcile Applications before any managed component starts.

A complete deployment includes every component of the selected profile. The graph key identifies a node below. The component ID is also the name of the Argo CD Application. Paths are relative to `gitops/platform/` and name the directory that Argo CD builds. For planned components they name the reserved place. See [ADR 0020](../../docs/decisions/0020-repository-layout-and-component-ownership.md).

### OpenShift AI Foundation

| Key | Component ID | Path | Responsibility |
| --- | --- | --- | --- |
| RHOAI | `platform-rhoai-operator` | `components/openshift-ai/operator` | OpenShift AI Operator and APIs |
| OBSOP | `platform-observability-operators` | `components/observability-operators/operator` | Monitoring Operators, including Cluster Observability Operator |
| MAASOPS | `platform-maas-operators` | `components/redhat-connectivity-link/aggregate` | Connectivity Link, Kuadrant, Authorino TLS and the gateways for models |
| KUEUE | `platform-kueue` | `components/redhat-build-of-kueue/operator` | Red Hat build of Kueue Operator and admission service checks |
| WORKERS | `platform-gpu-workers` | `cluster-configs/gpu-workers/instance` | Additional GPU workers, separate from the base workers |
| NFD | `platform-node-feature-discovery` | `components/nfd/aggregate` | Node Feature Discovery and hardware labels |
| STORE | `platform-object-storage` | `components/openshift-data-foundation/aggregate` | OpenShift Data Foundation with a standalone Multicloud Object Gateway for S3 buckets. No Ceph. |
| NVIDIA | `platform-nvidia-gpu-operator` | `components/gpu-operator-certified/aggregate` | GPU drivers, device plugin and telemetry |
| CORE | `platform-rhoai-core` | `components/openshift-ai/instance` | Shared OpenShift AI resources, Kueue integration, serving controllers, Gen AI Studio and the OGX Operator |
| ACCESS | `platform-access` | `cluster-configs/users-and-projects/instance` | Demo users, groups, projects and persona permissions |
| OBS | `platform-observability` | `cluster-configs/monitoring/instance` | Platform, user workload and GPU monitoring |
| QUOTAS | `platform-gpu-quotas` | `cluster-configs/gpu-quotas/instance` | GPU resource flavors, queues and quotas |
| ML | `platform-mlflow` | `components/mlflow/instance` | MLflow instances, tracking configuration and artifact connections |
| REG | `platform-model-registry` | `components/model-registry/instance` | Central model registry with its database, access and registered models |
| EVAL | `platform-evaluation` | `components/evalhub/instance` | EvalHub with its database, evaluation project, tools and collections |
| INFER | `platform-inference-services` | `cluster-configs/hardware-profiles/instance` | Hardware profiles, runtime settings and checks that the inference gateway enforces authentication |
| QWEN | `platform-model-qwen3-8-27b` | `models/qwen3-8-27b/instance` | First private model, deployed with llm-d |

### Models-as-a-Service

| Key | Component ID | Path | Responsibility |
| --- | --- | --- | --- |
| DB | `platform-maas-database` | `components/models-as-a-service` | PostgreSQL for MaaS key management and retained data |
| MAAS | `platform-maas` | `components/models-as-a-service` | MaaS access, keys, shared policies, quotas, rate limits and usage controls |
| PUB | `platform-model-publication` | `models/model-publication` | Publication of approved private models to their audience through MaaS |
| EXT | `platform-external-models` | `models/external-models` | Approved external providers and models, their credentials and their publication through MaaS |

## Shared resource ownership

| Sole GitOps owner | Scope |
| --- | --- |
| `platform-rhoai-core` | `DSCInitialization` including shared telemetry settings, `DataScienceCluster` including Kueue integration, serving, MLflow Operator, OGX Operator, AI Gateway and MaaS enablement, and `OdhDashboardConfig` including dashboard flags. Also OpenShift AI’s other platform-wide settings, such as `Auth`, if they are ever set. Also the permission that lets OpenShift AI write its monitoring resources in `redhat-ods-monitoring`. |
| `platform-mlflow` | MLflow instance resources and references to tracking and artifact stores |
| `platform-maas-operators` | Connectivity Link installation, Kuadrant configuration, gateway infrastructure and TLS prerequisites |
| `platform-model-qwen3-8-27b` | Its `LLMInferenceService`, including the gateway that it uses. Each further private model gets its own component. |
| `platform-maas` | Tenant access configuration, database connection binding and shared policies on the MaaS gateway |
| `platform-model-publication` | MaaS references, access policies and subscriptions for private models |
| `platform-external-models` | External providers and models, with their MaaS references, access policies and subscriptions |

Other Applications and scripts may read these shared resources. They must never render, patch or take ownership of them. A capability that needs a change to the shared OpenShift AI resources makes it inside Core. The MaaS profile will select an [overlay of Core](../README.md#change-a-component-in-a-later-stage) that turns on MaaS, and `platform-maas` never changes `DataScienceCluster`. Leave controller-generated resources and status with their controllers.

OpenShift AI creates `DSCInitialization/default-dsci` and `OdhDashboardConfig/odh-dashboard-config` itself. Core may take over exactly these two in place, after a person names the resource and only while nothing else owns it. No component may adopt any other existing resource.

A Playground belongs to its project, and a person creates it in the dashboard. OpenShift AI then adds an `OGXServer` and a PostgreSQL to that project. Neither is in Git or has a GitOps owner. Deleting the Playground removes both.

Consumers own their ObjectBucketClaims on the shared object storage. Ordinary volumes use the cluster’s EBS storage class `gp3-csi`. MLflow, the model registry, EvalHub and MaaS each own a separate PostgreSQL instance, so one can be recovered without the others.

## Private model serving

Private models use `LLMInferenceService` (llm-d) from the first deployment, so the same deployment serves both profiles.

1. **Foundation.** The model uses the gateway `openshift-ai-inference`, which is reachable only inside the cluster. Connectivity Link checks each token and requires permission to read that one `LLMInferenceService`. Administrators and a dedicated service account for automated checks have it. Developers do not. The Playground uses the same gateway with the token of the person who is signed in, so it adds no route, no shared credential and no permission. Administrators use it to verify operation, within the exception of [ADR 0003](../../docs/decisions/0003-governed-model-access.md#decision).
2. **Models-as-a-Service.** After MaaS passes its checks, the model’s gateway reference changes to `maas-default-gateway`. `platform-model-publication` then publishes it to the approved audience. The model is not redeployed and the first gateway no longer reaches it. An authorized developer creates a Playground in `demo-sandbox` and uses it through a subscription.

All consumers use MaaS. The first gateway is never a consumer route.

**Validation follows the active route.** From this change on, the functional test of a model must use the gateway that its `LLMInferenceService` names. It must then show governed access through MaaS, and that the first gateway no longer answers for this model, not even the account that it admitted before. Both profiles must stay verifiable before, during and after the change, and also after a return to the first gateway.

## Dependency graph

Arrows run from prerequisite to consumer. Each solid arrow is a direct dependency. This graph explains to people why the [stages](#deployment-stages) have their order. Whoever changes a stage or a dependency compares the two, because no command reads this graph. Seven components need only the bootstrap. Gen AI Studio is no component. It is the part of Core that stage 07 turns on, shown apart because it needs more than Core does. Dotted arrows show environment checks, profile milestones and release gates. Independent branches may share a stage. Consumer modules independently select the approved models they need.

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
        STUDIO["Gen AI Studio and OGX Operator · Core in stage 07"]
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
    CORE --> STUDIO
    NVIDIA --> STUDIO
    STORE --> STUDIO
    ML --> STUDIO
    QUOTAS --> INFER
    INFER --> QWEN
    REG --> QWEN
    READY{"Foundation ready · consumer access closed"}
    QWEN -.-> READY
    OBS -.-> READY
    EVAL -.-> READY
    STUDIO -.-> READY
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

1. **Before Core.** Check configured cert-manager as a cluster prerequisite for Kueue. Stop if it is unavailable. Verify that the Red Hat build of Kueue Operator is installed and serves its APIs, without requiring a Kueue instance. Verify Connectivity Link, one ready Kuadrant instance with Authorino TLS and a programmed inference gateway without routes. The model controllers then find authentication in place when Core starts them. Red Hat requires restarting them if they start before Kuadrant, and this order avoids that. Keep consumer traffic closed.
2. **Core.** Reconcile the shared resources, including `spec.components.kueue.managementState: Unmanaged` and `autoCreateQueues: false` on the DSC. Verify integration, dashboard and serving controllers. GPU quotas need this integration. Do not wait here for downstream policies, a published model or a test request.
3. **GPU quotas.** Verify the Kueue instance, webhook and admission APIs. Combine them with allocatable NVIDIA capacity before relying on resource flavors and queues. Verify usable quota and single queue ownership.
4. **Inference access.** Before the first model, require the gateway’s authentication policy to report `Enforced=True` over TLS. Connectivity Link accepts every request if it started without its dependencies, so a missing policy or failed check blocks the model.
5. **Foundation ready.** A GPU is running. All 17 components pass their read-only checks. An authorized administrator and the automated check receive an answer from the private model. The administrator finds it under AI asset endpoints and gets an answer in a Playground. A developer opens Gen AI Studio and finds no private model. Requests without a token, with an invalid token and from a developer are denied. The [mandatory functional tests](#deployment-stages) and the [walkthrough](../../demos/enterprise-ai-platform/README.md#foundation-acceptance) show this. Neither a missing or skipped test nor a deployment with paused capacity can certify the profile. The owner starts the MaaS profile only after this gate.
6. **MaaS.** Verify the MaaS gateway, observability, access and PostgreSQL before configuring MaaS. Require its policies to exist and report `Enforced=True`. A missing dependency, missing policy or failed check blocks access.
7. **Candidate ready for evaluation.** Restrict MaaS access to evaluators. Verify permitted evaluator requests, denial of ordinary users and missing or invalid credentials, throttling and usage attribution. Block direct access outside the governed route.
8. **Approved for consumption.** Follow the [model lifecycle](models/README.md#model-lifecycle). Require passing evidence and explicit human approval for the tested revision, configuration and audience. Verify access for the intended consumers and denial for others. If any check fails, keep access closed. Model rejection does not invalidate a healthy Foundation.

GPU capacity can be paused. Everything before the first private model can then still be **deployed** without paying for a GPU, because the check between stages accepts paused capacity. Components that need a GPU report pending, and the profile is neither **ready** nor **validated**.

An Operator can keep reporting a dependency as missing after it was supplied. Detect that and follow Red Hat’s recovery procedure under the [approval rules](../../PROJECT.md#who-decides). Never restart anything from a read-only check. Repeat the readiness and enforcement tests after a clean installation and after an upgrade.

If a selected build cannot satisfy this order, stop and review the evidence with the owner. Never bypass health checks, disable authentication or add another writer to resolve a cycle.
