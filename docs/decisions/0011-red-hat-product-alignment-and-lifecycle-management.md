# 0011 · Red Hat product alignment and lifecycle management

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-26. The owner made the governance of product capabilities part of lifecycle management. On 2026-12-24 the owner approved the order of preference in ADR 0024.

## Context

A profile combines OpenShift, OpenShift AI, supporting Operators and hardware. A component upgrade can affect every profile that shares it. A successful deployment alone cannot establish whether Red Hat supports the combination or the next upgrade. A release also adds, changes and removes capabilities, and a default can turn one on that nobody chose.

## Decision

Follow Red Hat’s official guidance for the installed and proposed releases throughout installation, operation, maintenance, upgrades, recovery and retirement. [ADR 0024](0024-prefer-supported-native-capabilities.md) sets the order of preference where that guidance leaves a choice. Apply the [platform lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) to each component and every affected profile.

Verify compatibility, support windows and the documented upgrade path, including intermediate steps. Record the release-specific sources, Git pins, observed versions and next support deadline in the component README and change review. Distinguish supported configurations, preview features, upstream experiments and project preferences.

> **Every significant product capability should be consciously adopted, deferred or excluded. Product upgrades should systematically reopen relevant decisions as capabilities mature and product behavior evolves.**

The [Platform architecture](../../gitops/platform/ARCHITECTURE.md#product-capabilities) is the authoritative source of these decisions. Each is **Adopt**, **Review**, **Defer** or **Exclude**, and names no release. Release-specific maturity, configuration and evidence stay in the component README. A product default, a running feature, general availability or an agent’s recommendation never authorizes adoption. General availability is a reason to reconsider.

## Consequences

- A release review [compares capabilities](../../CONTRIBUTING.md#compare-capabilities). A comprehensive feature inventory is made only when a release justifies it. It is evidence of one point in time and stays outside Git.
- Recheck advisories, patch availability and support deadlines during maintenance planning and before changes.
- Before disruptive work, confirm backups, a recovery procedure and stop conditions. Verify user-visible behavior and retained data after each step. Before removal, identify remaining consumers and agree on data retention with the owner.
- If support or the procedure is unclear, stop the affected rollout and present the missing evidence and documented options. Any deviation requires explicit owner approval under [0007](0007-architectural-authority.md). Only Red Hat determines vendor support.

[Current decisions and approval process](../../PROJECT.md)
