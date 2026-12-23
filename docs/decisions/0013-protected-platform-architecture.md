# 0013 · Protect the Platform architecture and shared resource ownership

**Status** — Accepted by the project owner on 2026-12-23 in the request to address the three findings from the review of ADRs 0011 and 0012. Acceptance of the local governance baseline remains a separate owner action.

> [ADR 0021](0021-enterprise-ai-platform-and-capability-modules.md) updates ownership of model deployments and publication.

## Context

The mandatory graph shared a file with routine evidence, outside the local governance check. The original order placed Connectivity Link after Core and allowed MaaS to proceed before observability. MLflow and MaaS also depend on settings in the same OpenShift AI resources.

## Decision

Protect [Platform architecture](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md) under [owner authority](0007-architectural-authority.md). It replaces the inventory and graph location referenced in [ADR 0012](0012-modular-component-and-deployment-contract.md). Maintain [operations and release evidence](../../gitops/01-enterprise-ai-platform/README.md) separately under [ADR 0011](0011-red-hat-product-alignment-and-lifecycle-management.md).

Keep all 15 components. Platform supplies the shared prerequisites for authenticated on-cluster serving. Bring up Connectivity Link, Kuadrant and gateway prerequisites before Core. Gate MaaS on observability as well as gateway readiness, access and PostgreSQL. Inference owns individual model deployments and publication.

Assign `DSCInitialization`, `DataScienceCluster` and `OdhDashboardConfig` exclusively to `platform-rhoai-core`. Keep MLflow instances with `platform-mlflow` and MaaS policy and access resources with `platform-maas`.

## Consequences

- The local governance check covers the architecture file. Routine evidence updates remain independent. Exceptions and architectural changes still require explicit owner approval.
- A targeted Core operation now includes the serving prerequisites. A targeted MaaS operation also includes monitoring and its GPU dependencies.
- Verify release compatibility, ownership and installation order before rollout. The project graph describes the intended deployment. It does not certify a product combination.

[Current decisions and approval process](../../PROJECT.md)
