# 0015 · Product version management and controlled upgrades

**Status** — Accepted by the project owner on 2026-12-23 in the request to protect the release catalog, correct [ADR 0014](0014-platform-operator-and-readiness-order.md) and establish the upgrade process.

## Context

A product upgrade can leave component ownership and dependency order unchanged. Repeating release numbers in the charter, diagrams and decisions makes routine upgrades harder to review and creates conflicting targets.

## Decision

Use the protected root [versions.yaml](../../versions.yaml) as the single source for approved product targets. Keep the charter, architecture and ADRs independent of product releases. Link to the component README for release-specific guidance.

- **Catalog.** Use one entry per independently selected product. Quote the version and any applicable update channel. A minor release selects a release line. Exact builds still need review. A missing selection or `null` means pending. Never infer a default or deploy an unresolved selection.
- **GitOps.** Manifests carry the actual deployment pins and settings. Compare them with the catalog before rollout. The catalog is project metadata and changing it alone deploys nothing.
- **Evidence.** Keep observed versions, exact Red Hat sections, support deadlines, configuration differences, deviations and validation results in each [component README](../../gitops/01-enterprise-ai-platform/README.md#component-index).

## Controlled upgrades

1. Propose the current and target releases and channels. Follow the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) for compatibility, intermediate steps, affected profiles, recovery and stop conditions.
2. Obtain explicit owner approval for the specific change before editing the catalog or implementing the upgrade. Include changes to automatic update behavior. Follow [ADR 0007](0007-architectural-authority.md) for architectural changes and exceptions.
3. Update the catalog, affected GitOps configuration and evidence together. Reopen affected checks and review existing deviations. Stop on unresolved prerequisites or conflicting pins.
4. Verify each supported upgrade step. Record the observed builds, service health, retained data and user outcomes. Recheck all affected profiles before marking them aligned.

## Consequences

Routine release changes require owner review and a refreshed [local governance baseline](../../PROJECT.md#changing-a-decision). Add an ADR only when the design changes. The owner authorized a one-time correction to ADR 0014 to move release details to the catalog and component evidence. Its dependency order and readiness gates remain unchanged.

[Current decisions and approval process](../../PROJECT.md)
