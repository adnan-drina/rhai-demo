# 0013 · Protect the Platform architecture and shared resource ownership

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-26. The owner approved adding the product capability adoption decisions. On 2026-12-24 the owner approved making the Platform architecture the only source for the inventory, owners, Operator order, dependency graph and readiness gates, and its place in `gitops/platform/`.

## Context

Several components use the same OpenShift AI resources, and multiple writers can overwrite each other’s settings. Installation order also matters. An Operator can cache a missing dependency that is supplied later, and a gateway can accept traffic before its policies take effect. A small change in one component can therefore break or expose others.

## Decision

The [Platform architecture](../../gitops/platform/ARCHITECTURE.md) is the single, protected source for:

- the inventory of mandatory components and their profiles
- the owner of each shared resource
- the order of Operators and the dependency graph
- the readiness gates, including those before consumer access
- product capability adoption decisions and their architectural rationale

It must satisfy these requirements:

- One component declares the complete platform-wide configuration of OpenShift AI. Other components never write to it.
- Prerequisites are in place before the component that would otherwise cache their absence.
- Authentication is enforced before the first model, and all access policies before any consumer. A missing dependency or failed check blocks access.
- Taking over a resource that a product created is limited to the ones named there. It is no general permission to adopt resources.

The inventory covers the complete Platform with its [integrated model inference](0021-enterprise-ai-platform-and-capability-modules.md). A solution reuses the shared resources and never becomes a second owner of one.

Any change to that file needs explicit owner approval under [ADR 0007](0007-architectural-authority.md).

## Consequences

The governance check protects every file named `ARCHITECTURE.md`, wherever it is. Routine evidence stays in the [Platform guide](../../gitops/platform/README.md#review-status) and component READMEs, so it can change without a review of the architecture. Verify exact builds and supporting Operators against the pins in Git under [ADR 0015](0015-product-version-management-and-controlled-upgrades.md) and [ADR 0011](0011-red-hat-product-alignment-and-lifecycle-management.md). Repeat the readiness and enforcement tests after a clean installation and after an upgrade.

[Current decisions and approval process](../../PROJECT.md)
