# 0008 · Kustomize-first GitOps delivery

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved limiting this record to the delivery method, keeping GitOps directories declarative and moving the bootstrap manifests to `deployment/`.

## Context

Multiple profiles need reproducible, inspectable desired state and clear ownership. A second release manager can compete with Argo CD.

## Decision

Follow the documented installation and lifecycle procedure for the selected release. Prefer a supported Red Hat Operator and its custom resources where available. Otherwise use native YAML. Render both through Kustomize and reconcile managed components through Argo CD.

GitOps directories hold desired state and its documentation. Nothing in them runs, so an OpenShift administrator reads ordinary manifests. [ADR 0020](0020-repository-layout-and-component-ownership.md) places operational automation elsewhere.

Bootstrap is the one exception to reconciliation. It uses the same kind of manifests, but a [command applies them](0009-bash-first-automation.md), because Argo CD does not exist yet.

When an upstream chart is necessary, justify the choice, pin its source and render it offline. Review and commit the YAML, inputs and reproduction instructions. A runtime Helm dependency, a separate Helm release or another delivery method needs explicit owner approval.

[ADR 0012](0012-modular-component-and-deployment-contract.md) defines how components are composed and registered.

## Consequences

Add no layer without a use. Check the rendered result for ownership and drift. If a product requires a different supported procedure, pause and present the trade-off to the owner. Never describe a custom render as a supported installation without supporting documentation.

[Current decisions and approval process](../../PROJECT.md)
