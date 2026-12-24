# 0020 · Repository layout and component ownership

**Status** — Accepted by the project owner on 2026-12-23 and revised at the owner’s request before baseline acceptance to centralize components under `gitops/`.

**Last amended** — 2026-12-24. The owner approved separating the repository layout from the current module inventory, the explicit root layout and file placement, and in Task 005 self-contained components.

## Context

A single GitOps directory makes reusable desired state easy to find. People and agents should be able to understand and maintain a component without searching unrelated directories. A central list of registrations would be a second tree to keep in step.

## Decision

Use four visible root directories. Besides them the root holds only the existing guides, the version catalog, the environment template and hidden tooling. Any other root file or directory needs explicit owner approval. The harness holds the exact list.

| Directory | Responsibility |
| --- | --- |
| [gitops/](../../gitops/README.md) | Bootstrap and the numbered reusable modules, nothing else |
| [demos/](../../demos/README.md) | One directory per scenario with its walkthrough, example source code, fixtures and demo-specific components |
| [deployment/](../../deployment/README.md) | Environment definitions, profile selections, the deployment and validation entry points and shared scripts |
| [docs/](../) | Decision records and supporting documentation |

Place reusable components directly under their owning [numbered GitOps modules](../../gitops/README.md#reusable-ai-modules). Numbers guide navigation only. Keep them out of component IDs, Application names and dependency declarations. The [Platform graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph) and direct `requires` entries determine deployment order. Enterprise AI Platform remains mandatory and independently deployable.

Keep [scenario-specific components](../../demos/README.md#deployable-examples) in `demos/<scenario>/gitops/<component>/`. A reusable module must never depend on a demo. Establish the reconciler separately under `gitops/bootstrap/`.

### A component is self-contained

**Everything required to understand, deploy, validate and operate a component belongs in its own directory.** The [component contract](0012-modular-component-and-deployment-contract.md#identity-and-layout) names the files.

- `application.yaml` beside `component.yaml` is the only registration. Its `spec.source.path` is the component’s `manifests/` directory or a selected overlay inside it. There is no second index, copy, wrapper or symbolic link.
- Keep the Application, metadata, scripts and documentation outside the Kustomize render.
- Shared libraries and the deployment and validation entry points stay in `deployment/scripts/`. [ADR 0009](0009-bash-first-automation.md) places the scripts.
- Create a directory together with its first component. Add no placeholders.

Move a file rather than leaving a wrapper or alias at its old path. Keep a `.gitkeep` only in a directory that is intentionally empty.

## Consequences

The [module boundaries](0021-enterprise-ai-platform-and-capability-modules.md) can evolve without changing the root layout. Preserve [single ownership](0005-gitops-and-profiles.md), [Kustomize delivery](0008-kustomize-first-gitops.md), [Bash automation](0009-bash-first-automation.md) and the [component contract](0012-modular-component-and-deployment-contract.md). The governance check protects the Platform architecture and shared cluster guard.

[Current decisions and approval process](../../PROJECT.md)
