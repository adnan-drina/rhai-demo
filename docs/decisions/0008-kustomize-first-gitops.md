# 0008 · Kustomize-first GitOps delivery

**Status** — Accepted by the project owner on 2026-12-23 in the request to implement the day-one harness and ADRs 0008–0010.

## Context

Multiple profiles need reproducible, inspectable desired state and clear ownership. A second release manager can compete with Argo CD.

## Decision

Follow the documented installation and lifecycle procedure for the selected release. Prefer a supported Red Hat Operator and its custom resources where available. Otherwise use native YAML. Render both through Kustomize and reconcile managed components through Argo CD.

When an upstream chart is necessary, justify the choice, pin its source and render it offline. Review and commit the YAML, inputs and reproduction instructions. A runtime Helm dependency, a separate Helm release or another delivery method needs explicit owner approval.

## Consequences

Avoid placeholder layers. Add overlays for real variants. Check the rendered result for ownership and drift. If a product requires a different supported procedure, pause and present the trade-off to the owner. Never describe a custom render as a supported installation without supporting documentation.

[Current decisions and approval process](../../PROJECT.md)
