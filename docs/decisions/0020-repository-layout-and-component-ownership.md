# 0020 · Repository layout and component ownership

**Status** — Accepted by the project owner on 2026-12-23 and revised at the owner’s request before baseline acceptance to centralize components under `gitops/`.

**Last amended** — 2026-12-24. The owner approved separating the repository layout from the current module inventory, and the explicit root layout and file placement.

## Context

A single GitOps directory makes desired state easy to find. Keeping each component’s documentation, checks and manifests together avoids maintaining a second tree of matching module paths.

## Decision

Use four visible root directories. Besides them the root holds only the existing guides, the version catalog, the environment template and hidden tooling. Any other root file or directory needs explicit owner approval. The harness holds the exact list.

| Directory | Responsibility |
| --- | --- |
| [gitops/](../../gitops/README.md) | Bootstrap, Applications, reusable modules and demo-specific components |
| [demos/](../../demos/README.md) | Walkthroughs, example source code and scenario fixtures |
| [deployment/](../../deployment/README.md) | Environment definitions, profile selections, the deployment and validation entry points and shared scripts |
| [docs/](../) | Decision records and supporting documentation |

Place reusable components directly under their owning [numbered GitOps modules](../../gitops/README.md#reusable-ai-modules). Numbers guide navigation only. Keep them out of component IDs, Application names and dependency declarations. The [Platform graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph) and direct `requires` entries determine deployment order. Enterprise AI Platform remains mandatory and independently deployable.

Keep [scenario-specific components](../../gitops/demos/README.md) under `gitops/demos/<scenario>/`. A reusable module must never depend on a demo. Keep each component’s README, `component.yaml` and operational checks beside its `manifests/` directory. Register one Application in `gitops/applications/<id>.yaml`. Set `spec.source.path` to that component’s `manifests/` directory or a selected overlay inside it. Exclude metadata, scripts and documentation from the render. Establish the reconciler separately under `gitops/bootstrap/`. [ADR 0009](0009-bash-first-automation.md) places the scripts.

Move a file rather than leaving a wrapper or alias at its old path. Keep a `.gitkeep` only in a directory that is intentionally empty.

## Consequences

The [module boundaries](0021-enterprise-ai-platform-and-capability-modules.md) can evolve without changing the root layout. Preserve [single ownership](0005-gitops-and-profiles.md), [Kustomize delivery](0008-kustomize-first-gitops.md), [Bash automation](0009-bash-first-automation.md) and the [component contract](0012-modular-component-and-deployment-contract.md). The governance check protects the Platform architecture and shared cluster guard.

[Current decisions and approval process](../../PROJECT.md)
