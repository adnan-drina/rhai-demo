# 0005 · Compose profiles from single-owner GitOps components

**Status** — Accepted by the project owner as part of the founding decisions.

## Context

Several profiles may share one cluster. Overlapping desired state can cause competing reconciliations or accidental pruning.

## Decision

Use one Argo CD Application per deployable component and one owner per managed resource. Keep desired state under each component’s `manifests/` directory as specified in [ADR 0020](0020-repository-layout-and-component-ownership.md). Profiles select components and their dependencies, including Platform, in dependency order.

## Consequences

Adding a second profile reuses shared Applications. Check for duplicate resource identities and dependency cycles. An ownership transfer requires an approved handoff and rollback plan.

[Current decisions and approval process](../../PROJECT.md)
