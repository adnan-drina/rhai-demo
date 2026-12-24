# Enterprise AI Platform

Use the [two Platform profiles](../../deployment/profiles/README.md#platform-profiles) to select how far to deploy.

1. `openshift-ai-foundation` brings up [infrastructure](infrastructure/), [observability](observability/), [model services](model-services/README.md), [inference services](inference-services/README.md) and the first [private model](models/README.md).
2. `models-as-a-service` adds [governed access](governance/), [qualification](model-lifecycle/README.md) and publication.

## Platform operations and Red Hat alignment

See the [protected inventory, ownership and dependency graph](ARCHITECTURE.md) for the architecture referenced by [ADR 0012](../../docs/decisions/0012-modular-component-and-deployment-contract.md). [ADR 0013](../../docs/decisions/0013-protected-platform-architecture.md) records the separation of architecture and operational evidence.

**Design status** — Use [versions.yaml](../../versions.yaml) for approved product targets and channels. All 17 components of `openshift-ai-foundation` have manifests, checks and a guide. The components of `models-as-a-service` contain documentation only. The table describes the evidence to collect. Routine updates here cannot change a dependency, owner or gate.

## Before the first Application

1. **Check the supplied environment.** Run [preflight](../../deployment/environments/rhdp-aws/README.md#preflight) and resolve what it reports. It covers the checks below except regional GPU quota and capacity, which need AWS or RHDP. Compare [RHDP inputs](../../deployment/environments/rhdp-aws/environment.yaml) with the actual cluster, base nodes and administrator. Discover identity providers and existing users. Pre-created demo users and an external identity provider are not assumed. Verify releases, subscriptions, catalog and registry access, network connectivity, DNS, ingress, default persistent storage and regional GPU capacity. Check cert-manager before installing Kueue.
2. **Bootstrap GitOps separately** with [its own scripts](../bootstrap/README.md#deploy). Establish OpenShift GitOps, Argo CD, resource tracking, the AppProject and permissions. Verify that the controller can read the repository and reconcile in the intended scope. Keep its lifecycle separate from the Applications it manages.

For a restart or replacement, follow the [RHDP lifecycle checks](../../deployment/environments/rhdp-aws/README.md#lifecycle). Verify the existing environment before resuming. Repeat preflight and bootstrap on a replacement cluster.

## Review status

**Reviewed 2026-12-23.** [Red Hat’s support matrix](https://access.redhat.com/kb/rhoai-supported-configs) includes OpenShift 5.0 for OpenShift AI 3.6. Verify the actual builds, platform architecture, accelerator stack and [Operator support windows](https://access.redhat.com/support/policy/updates/openshift_operators) before rollout. The targets for OpenShift GitOps, Connectivity Link, Kueue and the three observability Operators also list OpenShift 5.0. Their component READMEs record available builds and support dates. OpenShift Data Foundation, Node Feature Discovery and the NVIDIA GPU Operator were selected in Task 005 and have not been installed.

Four components are installed since 2026-12-24. `platform-kueue`, `platform-observability-operators` and `platform-rhoai-operator` pass their pre-Core readiness checks. `platform-maas-operators` is pending. Its Operator runs, but Task 005 added Kuadrant, Authorino TLS and the internal gateway to its checks, and those are not deployed yet. No other component is installed. Bootstrap is [installed and verified](../bootstrap/README.md). A read-only [environment review](../../deployment/environments/rhdp-aws/README.md#observed-state) on 2026-12-23 recorded the starting point. **Pending** means evidence is incomplete. **—** means deviations have yet to be assessed. [ADR 0013](../../docs/decisions/0013-protected-platform-architecture.md) settles the order. The [installation and upgrade checks](../../BACKLOG.md#platform-ordering) remain open.

## Component index

Open a component to see the Red Hat sections, design choices, version constraints and checks. Keep implementation details in the linked README beside the component’s `manifests/` directory.

| Component | Readiness evidence | Alignment | Deviations |
| --- | --- | --- | --- |
| [Bootstrap](../bootstrap/README.md#product-alignment) | Controller, tracking and permissions verified | Pending | — |
| [platform-rhoai-operator](infrastructure/openshift-ai/operator/README.md#product-alignment) | Operator available and required APIs served | Pending | — |
| [platform-observability-operators](observability/operators/README.md#product-alignment) | Monitoring controllers available and APIs served | Pending | [OBS-1](observability/operators/README.md#support) |
| [platform-maas-operators](governance/maas-operators/README.md#product-alignment) | Before Core, Connectivity Link, Kuadrant and the internal gateway ready | Pending | — |
| [platform-gpu-workers](infrastructure/compute/gpu-workers/README.md#product-alignment) | Requested GPU machines provisioned and nodes Ready | Pending | [GPU-1](infrastructure/compute/gpu-workers/README.md#limitations) |
| [platform-node-feature-discovery](infrastructure/compute/node-feature-discovery/README.md#product-alignment) | Discovery running and reporting hardware labels | Pending | — |
| [platform-object-storage](infrastructure/storage/object-storage/README.md#product-alignment) | S3 endpoint reachable and bucket provisioning available | Pending | — |
| [platform-rhoai-core](infrastructure/openshift-ai/core/README.md#product-alignment) | Shared resources reconciled, dashboard, Kueue integration and serving controllers available | Pending | — |
| [platform-nvidia-gpu-operator](infrastructure/compute/nvidia-gpu-operator/README.md#product-alignment) | Drivers and device plugin healthy, GPUs allocatable and telemetry available | Pending | [GPU-2](infrastructure/compute/nvidia-gpu-operator/README.md#limitations) |
| [platform-access](infrastructure/identity/access/README.md#product-alignment) | Demo logins work, supplied admin access is preserved and ai-admin and ai-developer permissions match policy | Pending | — |
| [platform-kueue](infrastructure/compute/kueue/README.md#product-alignment) | cert-manager verified, Kueue Operator running and APIs served before DSC activation | Pending | — |
| [platform-maas-database](governance/maas-database/README.md#product-alignment) | Persistent database ready and service identity can connect | Pending | — |
| [platform-mlflow](model-services/mlflow/README.md#product-alignment) | Authorized tracking query succeeds and metadata and artifact stores are accessible | Pending | — |
| [platform-observability](observability/monitoring/README.md#product-alignment) | Platform, user workload and GPU metrics available | Pending | — |
| [platform-gpu-quotas](infrastructure/compute/gpu-quotas/README.md#product-alignment) | After Core, admission works and GPU queues expose usable quota | Pending | — |
| [platform-model-registry](model-services/model-registry/README.md#product-alignment) | Catalog and registry available, approved models registered with their artifact | Pending | — |
| [platform-evaluation](model-services/evaluation/README.md#product-alignment) | EvalHub ready with its tools, collections and evaluation project | Pending | — |
| [platform-inference-services](inference-services/README.md#product-alignment) | Serving controllers and GPU profile available, gateway authenticated | Pending | — |
| [platform-model-qwen3-8-27b](models/qwen3-8-27b/README.md#product-alignment) | Approved artifact admitted, healthy and refused to callers without permission | Pending | [QWEN-1](models/qwen3-8-27b/README.md#limitations) |
| [platform-maas](governance/maas/README.md#product-alignment) | Kuadrant ready, gateway programmed, TLS and database binding verified, expected policies enforced | Pending | — |

## Updating a component

Use the existing **Product alignment** section in its component README. Follow [ADR 0012](../../docs/decisions/0012-modular-component-and-deployment-contract.md#documentation-and-lifecycle) and the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle).

1. **Check the catalog.** Follow [ADR 0015](../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md) for selections and upgrades. Link the product target from the component README and record the deployment pin, observed version, update strategy, support status and next deadline.
2. **Update the affected rows in the same change as the configuration.** Link the exact release and chapter, manifest and field. Explain significant choices briefly and link the approved ADR for architectural decisions. Replace planned checks with dated results and a safe evidence reference. Keep an unverified row **Pending**.
3. **Record exceptions once.** Mark the row **Deviation** and link its ID to a short note below the table. Include the difference from the cited guidance, reason, affected profiles, risk and support impact, mitigation, verification, recovery, owner approval reference and date, and review or removal trigger. Obtain approval before implementation. Link ongoing limitations from the [backlog](../../BACKLOG.md).
4. **On upgrade**, compare old and new guidance, release notes and defaults. Reopen affected rows, including dependencies and previous exceptions. Check recovery and retained data. After verification, update the index with the summary and any exception links. Use **Aligned** only when all applicable checks pass and no exception remains. Git history retains earlier decisions and evidence.

## Functional validation

Keep functional evidence separate. Demonstrate GPU workload admission, an authenticated object write, read and cleanup, an MLflow run with a metric and retrievable artifact, allowed and denied persona access, and MaaS authentication before publishing a model. Use isolated test resources and document cleanup for any writes.

Platform owns model hardware profiles and publication. Follow the [model lifecycle](model-lifecycle/README.md) before promotion. After restricted publication, verify missing and invalid credentials are denied, valid requests succeed and quotas, rate limits and usage work through MaaS before allowing consumers. AI Development, Data, Agents and AI Ops use the same governed path, including embedding, reranking and evaluation calls. Consumers own their experiments and datasets. They reuse the shared services. Additional distributed tracing, showback and advanced dashboards are outside the readiness gate.
