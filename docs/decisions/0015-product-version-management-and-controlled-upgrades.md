# 0015 · Product lifecycle and version management through GitOps

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-28. The owner retired the separate version catalog, so that the manifests are the only source of deployed versions. On 2026-12-26 the owner required a comparison of capabilities in every release review. On 2026-12-24 the owner approved aligning upgrade reviews with the living ADR process.

## Context

A product upgrade can leave component ownership and dependency order unchanged. Repeating release numbers in the charter, diagrams and decisions makes routine upgrades harder to review and creates conflicting targets. A catalog beside the manifests repeated what the manifests already pin. It needed custom checks to keep both equal, and every solution had to change the same shared file.

## Decision

GitOps is the authoritative source of deployed product versions. Keep the charter, architecture and ADRs independent of product releases, and add no catalog, generated inventory or lockfile.

| Information | Authoritative source |
| --- | --- |
| Expected OpenShift release | [environment.yaml](../../deployment/environments/rhdp-aws/environment.yaml) of the environment |
| Operator versions and channels | The Subscriptions in Git |
| Exact Operator builds | `startingCSV` in the Subscription |
| Container versions | Pinned image digests |
| Compatibility and support | The [README of the component](../../CONTRIBUTING.md#component-documentation) |
| Adoption of capabilities | [Platform architecture](../../gitops/platform/ARCHITECTURE.md#product-capabilities) |
| Upgrade history | Git history and release tags |

- **Explicit selection.** Every Subscription names its channel, pins an exact build and uses manual approval. Never infer a default, and never deploy a product that the owner has not selected.
- **Ownership.** The Platform and each solution own the manifests of their products and the lifecycle documentation beside them.
- **Evidence.** Keep observed versions, exact Red Hat sections, support deadlines, configuration differences, deviations and validation results in the README of the component.

## Controlled upgrades

1. Propose the current and target releases and channels. Follow the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) for compatibility, intermediate steps, affected profiles, recovery and stop conditions. [Compare the capabilities](../../CONTRIBUTING.md#compare-capabilities) of the proposed release with the accepted architecture and the deployed configuration: maturity, defaults, dependencies, deprecations, and workarounds that can be retired.
2. Present the relevant differences with recommendations. Obtain explicit owner approval for the specific change before editing a manifest or implementing the upgrade. This also covers a new product and changes to automatic update behavior. Approval of a version adopts no new capability. Follow [ADR 0007](0007-architectural-authority.md) for architectural changes and exceptions.
3. Update the manifests and the evidence together. Reopen affected checks and review existing deviations. Stop on unresolved prerequisites or conflicting pins.
4. Verify each supported upgrade step. Record the observed builds, service health, retained data and user outcomes. Recheck all affected profiles before marking them aligned.

## Consequences

A routine release change needs owner approval, but no new ADR and no refreshed governance baseline, because manifests are not protected files. The review of the change and its publication is where a version change becomes visible. If an upgrade changes the architecture, follow the [living ADR process](0007-architectural-authority.md) for the affected decision.

[Current decisions and approval process](../../PROJECT.md)
