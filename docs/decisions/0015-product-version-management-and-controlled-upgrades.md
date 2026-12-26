# 0015 · Product version management and controlled upgrades

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-26. The owner required a comparison of capabilities in every release review. On 2026-12-24 the owner approved aligning upgrade reviews with the living ADR process.

## Context

A product upgrade can leave component ownership and dependency order unchanged. Repeating release numbers in the charter, diagrams and decisions makes routine upgrades harder to review and creates conflicting targets.

## Decision

Use the protected root [versions.yaml](../../versions.yaml) as the single source for approved product targets. Keep the charter, architecture and ADRs independent of product releases. Link to the component README for release-specific guidance.

- **Catalog.** Use one entry per independently selected product. Quote the version and any applicable update channel. A minor release selects a release line. Exact builds still need review. A missing selection or `null` means pending. Never infer a default or deploy an unresolved selection.
- **GitOps.** Manifests carry the actual deployment pins and settings. Compare them with the catalog before rollout. The catalog is project metadata and changing it alone deploys nothing.
- **Evidence.** Keep observed versions, exact Red Hat sections, support deadlines, configuration differences, deviations and validation results in each [component README](../../gitops/platform/README.md#components).

## Controlled upgrades

1. Propose the current and target releases and channels. Follow the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) for compatibility, intermediate steps, affected profiles, recovery and stop conditions. [Compare the capabilities](../../CONTRIBUTING.md#compare-capabilities) of the proposed release with the accepted architecture and the deployed configuration: maturity, defaults, dependencies, deprecations, and workarounds that can be retired.
2. Present the relevant differences with recommendations. Obtain explicit owner approval for the specific change before editing the catalog or implementing the upgrade. Approval of a version adopts no new capability. Include changes to automatic update behavior. Follow [ADR 0007](0007-architectural-authority.md) for architectural changes and exceptions.
3. Update the catalog, affected GitOps configuration and evidence together. Reopen affected checks and review existing deviations. Stop on unresolved prerequisites or conflicting pins.
4. Verify each supported upgrade step. Record the observed builds, service health, retained data and user outcomes. Recheck all affected profiles before marking them aligned.

## Consequences

Routine release changes require owner review and a refreshed [local governance baseline](../../PROJECT.md#changing-a-decision). If an upgrade changes the architecture, follow the [living ADR process](0007-architectural-authority.md) for the affected decision.

[Current decisions and approval process](../../PROJECT.md)
