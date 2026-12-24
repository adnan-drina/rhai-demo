# 0013 · Protect the Platform architecture and shared resource ownership

**Status** — Accepted by the project owner on 2026-12-23 in the request to address the three findings from the review of ADRs 0011 and 0012. Acceptance of the local governance baseline remains a separate owner action.

**Last amended** — 2026-12-24. The owner approved bringing the inference gateway and its authentication forward in Task 005.

## Context

Several components use the same OpenShift AI resources. Multiple writers can overwrite each other’s settings. Installation order also matters. [Connectivity Link](../../gitops/01-enterprise-ai-platform/governance/maas-operators/README.md#product-alignment) can cache missing dependencies that Core supplies later. A gateway can accept traffic before its policies take effect. [Kueue](../../gitops/01-enterprise-ai-platform/infrastructure/compute/kueue/README.md#product-alignment) needs its external Operator before Core activates integration.

## Decision

Protect the [Platform inventory, shared owners and dependency graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md) under [owner authority](0007-architectural-authority.md). Keep [release evidence](../../gitops/01-enterprise-ai-platform/README.md#review-status) separate. Verify exact builds, channels, hardware and supporting Operators against [approved targets](../../versions.yaml) under [ADR 0011](0011-red-hat-product-alignment-and-lifecycle-management.md).

### Shared resources

Only `platform-rhoai-core` (Core) manages `DSCInitialization`, `DataScienceCluster` (DSC) and `OdhDashboardConfig`. Keep MLflow instances with `platform-mlflow`, gateway infrastructure with `platform-maas-operators` and shared MaaS access policies with `platform-maas`. Each private model has its own component. `platform-model-publication` and `platform-external-models` own what MaaS publishes. PostgreSQL instances are separate for each service, so each can be recovered independently.

### Operator order and readiness

1. **Before Core**, verify cert-manager, then the Red Hat build of Kueue Operator and its API. In parallel verify Connectivity Link, its single Kuadrant instance with Authorino TLS, and the inference gateway without routes. Red Hat requires a restart of the model controllers when they start before Kuadrant, and this order avoids it. Keep consumer traffic closed.
2. **Core** reconciles the shared DSC and serving controllers. Set Kueue integration to `Unmanaged` and disable automatic queue creation. GPU quotas require Core integration and allocatable NVIDIA capacity.
3. **Before the first private model**, verify that the inference gateway enforces authentication over TLS.
4. **Before MaaS**, require observability, access and PostgreSQL before configuring MaaS. Verify policy enforcement and test model-specific controls on a restricted route before opening access. Failure or missing evidence blocks access.

## Consequences

- A targeted Core operation includes the Kueue and Connectivity Link Operators. A targeted GPU quota operation includes Core. A targeted MaaS operation includes monitoring and its GPU dependencies. These checks do not require a published model.
- The Operator created `default-dsci` before Core existed. Core takes over that one resource in place, once and by name. This is no general permission to adopt resources.
- Use the existing [component checks](0012-modular-component-and-deployment-contract.md) for installation and service readiness. Keep the same resource owner across both checks.
- Detect cached missing dependencies and follow the applicable Red Hat recovery procedure under project approval rules. Never restart from a read-only check. Repeat readiness and enforcement tests on clean installation and upgrade.
- The governance check covers the architecture file. Routine evidence updates remain independent. Verify support before rollout and collect [operational evidence](../../gitops/01-enterprise-ai-platform/README.md#review-status) on the target environment before declaring readiness.

[Current decisions and approval process](../../PROJECT.md)
