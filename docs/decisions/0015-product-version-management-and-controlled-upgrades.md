# 0015 · Product alignment, version management and lifecycle

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved consolidating ADR 0011 on product alignment and lifecycle management here. No decision changed. Git holds the earlier amendments.

## Context

A profile combines OpenShift, OpenShift AI, supporting Operators and hardware. A component upgrade can affect every profile that shares it. A successful deployment alone cannot establish whether Red Hat supports the combination or the next upgrade. A release also adds, changes and removes capabilities, and a default can turn one on that nobody chose.

An upgrade can leave component ownership and dependency order unchanged. Repeating release numbers in the charter, diagrams, decisions or a catalog makes routine upgrades harder to review and creates conflicting targets.

## Decision

### Follow Red Hat

Follow Red Hat’s official guidance and terminology for the installed and proposed releases throughout installation, operation, maintenance, upgrades, recovery and retirement. [ADR 0024](0024-prefer-supported-native-capabilities.md) sets the order of preference where that guidance leaves a choice. Verify configuration against the documentation of the target release.

- **Compatibility and support** — Verify compatibility, support windows and the documented upgrade path, including intermediate steps. Only Red Hat determines vendor support.
- **Lifecycle review** — Apply the [platform lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) to each component and every affected profile.
- **Say what is what** — Distinguish supported configurations, preview features, upstream experiments, project preferences and capabilities validated here.

### Versions live in the manifests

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

### Capabilities are chosen

> **Every significant product capability should be consciously adopted, deferred or excluded. Product upgrades should systematically reopen relevant decisions as capabilities mature and product behavior evolves.**

The [Platform architecture](../../gitops/platform/ARCHITECTURE.md#product-capabilities) is the authoritative source of these decisions. Each is **Adopt**, **Review**, **Defer** or **Exclude**, and names no release. Release-specific maturity, configuration and evidence stay in the component README.

- **Only the owner adopts a capability.** A product default, a running feature, general availability or a recommendation never authorizes adoption. General availability is a reason to reconsider.
- **Approval of a version adopts no new capability.**

### Controlled upgrades

1. **Propose** the current and target releases and channels. Follow the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) for compatibility, intermediate steps, affected profiles, recovery and stop conditions. [Compare the capabilities](../../CONTRIBUTING.md#compare-capabilities) of the proposed release with the accepted architecture and the deployed configuration.
2. **Obtain explicit owner approval** for the specific change before editing a manifest or implementing the upgrade. Present the relevant differences with recommendations. An assignment that names the target versions gives this approval and covers its steps. This also covers a new product and changes to automatic update behavior. Follow [ADR 0007](0007-architectural-authority.md) for architectural changes and exceptions.
3. **Update the manifests and the evidence together.** Reopen affected checks and review existing deviations. Stop on unresolved prerequisites or conflicting pins.
4. **Verify each supported upgrade step.** Record the observed builds, service health, retained data and user outcomes. Recheck all affected profiles before marking them aligned.

**Maintenance** — Recheck advisories, patch availability and support deadlines during maintenance planning and before changes.

**Disruptive work and retirement** — Before disruptive work, confirm backups, a recovery procedure and stop conditions. Verify user-visible behavior and retained data after each step. Before removal, identify remaining consumers and agree on data retention with the owner.

### Evidence, deviations and exceptions

- **Evidence** — Record it in the README of the component and in the review of the change. It includes the exact Red Hat sections of the release, the Git pins, observed versions and the next support deadline. It also includes configuration differences, deviations and validation results.
- **Deviations** — Every deviation from the official guidance needs explicit owner approval first, under [ADR 0007](0007-architectural-authority.md).
- **Missing evidence** — If support or the procedure is unclear, stop the affected rollout and present the missing evidence and documented options.

## Consequences

- A routine release change needs owner approval, but no new ADR and no refreshed governance baseline, because manifests are not protected files. The review of the change and its publication is where a version change becomes visible.
- If an upgrade changes the architecture, follow the [living ADR process](0007-architectural-authority.md) for the affected decision.
- A comprehensive feature inventory is made only when a release justifies it. It is evidence of one point in time and stays outside Git.

[Current decisions and approval process](../README.md)
