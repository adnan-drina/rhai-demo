# 0014 · Order Platform Operators and readiness checks

**Status** — Accepted by the project owner on 2026-12-23 in the request to correct Connectivity Link and Kueue ordering. Local baseline acceptance remains with the owner.

## Context

[ADR 0013](0013-protected-platform-architecture.md) required Kuadrant readiness before Core. The [Connectivity Link review](../../gitops/01-enterprise-ai-platform/governance/maas-operators/README.md#product-alignment) documents a startup failure where Connectivity Link caches missing dependencies that DataScienceCluster reconciliation can supply later. The gateway may accept traffic while authentication or rate limits remain unenforced.

The original graph also placed Kueue after Core. The [Kueue installation and integration review](../../gitops/01-enterprise-ai-platform/infrastructure/compute/kueue/README.md#product-alignment) establishes the order. Configure cert-manager first, then verify the external Kueue Operator is running before Core activates integration.

## Decision

Use the [approved product targets](../../versions.yaml). Verify exact builds, channels, hardware and supporting Operators under [ADR 0011](0011-red-hat-product-alignment-and-lifecycle-management.md) before rollout.

Supersede only the installation order and readiness boundaries in ADR 0013 and its [Platform graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph). Retain the 15 components, existing owners and [ADR 0012](0012-modular-component-and-deployment-contract.md) dependency format.

1. **Before Core**, check cert-manager, then the Red Hat build of Kueue Operator and its API. In parallel verify Connectivity Link installation and its APIs. These checks must be possible before Core creates any operands. Keep consumer traffic closed.
2. **Core** reconciles the shared DataScienceCluster (DSC). Set Kueue integration to `Unmanaged` and leave automatic queue creation disabled. Core enables the shared serving controllers. The GPU quotas component waits for Core integration and NVIDIA capacity before configuring queues.
3. **After Core**, verify the single Kuadrant instance, controller dependencies, gateway and TLS before MaaS configures access. Check enforcement after policy creation. Test model-specific policies on a controlled route after publication and before opening access. Failure or missing evidence blocks access.

## Consequences

- A targeted Core operation includes both Operators. A targeted GPU quota operation includes Core. Neither requires a published model.
- Installation and service readiness use the existing component checks. No extra Application, resource writer or dependency type is introduced.
- Detect cached missing dependencies and follow the applicable Red Hat recovery procedure under project approval rules. Never restart from a read-only check. Repeat readiness and enforcement tests on clean installation and upgrade.
- [Operational evidence](../../gitops/01-enterprise-ai-platform/README.md#review-status) stays pending until verified on the target environment.

[Current decisions and approval process](../../PROJECT.md)
