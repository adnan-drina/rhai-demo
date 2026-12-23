# 0020 · Repository layout and component ownership

**Status** — Accepted by the project owner on 2026-12-23 and revised at the owner’s request before baseline acceptance to centralize components under `gitops/`.

> [ADR 0021](0021-enterprise-ai-platform-and-capability-modules.md) updates the module layout within GitOps.

## Context

A single GitOps directory makes desired state easy to find. Keeping each component’s documentation, checks and manifests together avoids maintaining a second tree of matching module paths.

## Decision

Use four visible root directories. Keep the existing root guides, version catalog, environment template and hidden agent tooling.

| Directory | Responsibility |
| --- | --- |
| [gitops/](../../gitops/README.md) | Bootstrap, Applications, reusable modules and demo-specific components |
| [demos/](../../demos/README.md) | Walkthroughs, example source code and scenario fixtures |
| [deployment/](../../deployment/README.md) | Environment definitions, profile selections and shared scripts |
| [docs/](../) | Decision records and supporting documentation |

Place reusable components directly under the four numbered modules in `gitops/`. Numbers guide navigation only. Keep them out of component IDs, Application names and dependency declarations. The [Platform graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph) and direct `requires` entries determine deployment order. Enterprise AI Platform remains mandatory and independently deployable.

Keep [scenario-specific components](../../gitops/demos/README.md) under `gitops/demos/<scenario>/`. A reusable module must never depend on a demo. Keep each component’s README, `component.yaml` and operational checks beside its `manifests/` directory. Register one Application in `gitops/applications/<id>.yaml`. Set `spec.source.path` to that component’s `manifests/` directory or a selected overlay inside it. Exclude metadata, scripts and documentation from the render. Establish the reconciler separately under `gitops/bootstrap/`.

## Consequences

This supersedes only the path conventions in [0005](0005-gitops-and-profiles.md), [0009](0009-bash-first-automation.md) and [0012](0012-modular-component-and-deployment-contract.md). The [Kustomize delivery model](0008-kustomize-first-gitops.md), component owners, readiness gates and revision policy are unchanged. Protection follows [Platform architecture](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md) and the [cluster guard](../../deployment/scripts/lib.sh) to their new locations. No existing Application needs to change its source.

[Current decisions and approval process](../../PROJECT.md)
