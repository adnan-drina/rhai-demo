# 0013 · Protect the Platform architecture and shared resource ownership

**Status** — Accepted by the project owner on 2026-12-23 in the request to address the three findings from the review of ADRs 0011 and 0012. Acceptance of the local governance baseline remains a separate owner action.

**Last amended** — 2026-12-24. The owner approved consolidating Platform ownership and Operator readiness in this record.

## Context

Several components use the same OpenShift AI resources. Multiple writers can overwrite each other’s settings. Installation order also matters. [Connectivity Link](../../gitops/01-enterprise-ai-platform/governance/maas-operators/README.md#product-alignment) can cache missing dependencies that Core supplies later. A gateway can accept traffic before its policies take effect. [Kueue](../../gitops/01-enterprise-ai-platform/infrastructure/compute/kueue/README.md#product-alignment) needs its external Operator before Core activates integration.

## Decision

Protect the [Platform inventory, shared owners and dependency graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md) under [owner authority](0007-architectural-authority.md). Keep [release evidence](../../gitops/01-enterprise-ai-platform/README.md#review-status) separate. Verify exact builds, channels, hardware and supporting Operators against [approved targets](../../versions.yaml) under [ADR 0011](0011-red-hat-product-alignment-and-lifecycle-management.md).

### Shared resources

Only `platform-rhoai-core` (Core) manages `DSCInitialization`, `DataScienceCluster` (DSC) and `OdhDashboardConfig`. Keep MLflow instances with `platform-mlflow`, gateway infrastructure with `platform-maas-operators` and shared MaaS access policies with `platform-maas`. Platform owns individual model deployments and publication through [model lifecycle](0021-enterprise-ai-platform-and-capability-modules.md).

### Operator order and readiness

1. **Before Core**, verify cert-manager, then the Red Hat build of Kueue Operator and its API. In parallel verify Connectivity Link installation and its APIs. Do not wait for operands that depend on Core. Keep consumer traffic closed.
2. **Core** reconciles the shared DSC and serving controllers. Set Kueue integration to `Unmanaged` and disable automatic queue creation. GPU quotas require Core integration and allocatable NVIDIA capacity.
3. **After Core**, verify the single Kuadrant instance, controller dependencies, gateway and TLS. Require observability, access and PostgreSQL before configuring MaaS. Verify policy enforcement and test model-specific controls on a restricted route before opening access. Failure or missing evidence blocks access.

## Consequences

- A targeted Core operation includes the Kueue and Connectivity Link Operators. A targeted GPU quota operation includes Core. A targeted MaaS operation includes monitoring and its GPU dependencies. These checks do not require a published model.
- Use the existing [component checks](0012-modular-component-and-deployment-contract.md) for installation and service readiness. Keep the same resource owner across both checks.
- Detect cached missing dependencies and follow the applicable Red Hat recovery procedure under project approval rules. Never restart from a read-only check. Repeat readiness and enforcement tests on clean installation and upgrade.
- The governance check covers the architecture file. Routine evidence updates remain independent. Verify support before rollout and collect [operational evidence](../../gitops/01-enterprise-ai-platform/README.md#review-status) on the target environment before declaring readiness.

[Current decisions and approval process](../../PROJECT.md)
