# 0012 · Modular component and deployment contract

**Status** — Accepted by the project owner on 2026-12-23 in the component contract review and request to document the Platform inventory, dependencies and Red Hat alignment.

**Last amended** — 2026-12-24. The owner approved applying the component contract regardless of module count, direct Application registration with its synchronization defaults in Task 002, in Task 003 the wording that records which parts are implemented, the entry points in `deployment/scripts/`, and in Task 005 Operators that bring others along and registration inside the component directory.

## Context

Profiles share services on one cluster. Agents need a consistent way to discover dependencies, deploy a component once, verify it and maintain it without disrupting other consumers. Implementation must preserve [single ownership](0005-gitops-and-profiles.md) and [Red Hat lifecycle alignment](0011-red-hat-product-alignment-and-lifecycle-management.md).

## Decision

Use this contract for independently deployable components in every [reusable module](../../gitops/README.md) and in [demo-specific components](../../demos/README.md#deployable-examples). A component owns a distinct operational responsibility. The [Platform inventory and graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md) define the initial deployment. Bootstrap establishes GitOps before the first managed Application and has its own lifecycle.

### Identity and layout

Use a stable, globally unique `<module>-<component>` ID for the descriptor, Application name, dependency references, profile selections and validation output. Keep sequence numbers, releases and environments out of the ID. Each component has one Argo CD Application. Each managed resource has one owner.

The MLflow example uses the layout in [ADR 0020](0020-repository-layout-and-component-ownership.md). The module number is for navigation only.

```text
gitops/01-enterprise-ai-platform/model-services/mlflow/
    README.md             architecture, product alignment, operation
    component.yaml        identity and direct dependencies
    application.yaml      Argo CD registration
    manifests/            desired state
        kustomization.yaml
        <resource>.yaml
        features/         optional
    validate.sh
    preflight.sh          optional
    configure.sh          optional
    tests/functional.sh   optional
```

Keep desired state in `manifests/` and follow the [GitOps rules](../../gitops/AGENTS.md). Use one YAML file per resource. Add overlays only for real variants and Kustomize components only for optional features. Keep [operational automation](../../deployment/scripts/AGENTS.md) in the owning module.

### Dependencies and profiles

`component.yaml` is project metadata. Exclude it and `application.yaml` from the Kustomize render. The initial schema has exactly two required fields.

```yaml
name: platform-mlflow
requires:
  - platform-rhoai-core
  - platform-object-storage
```

List only direct component IDs that must be ready before deployment. Use `requires: []` for a root. Check environment prerequisites separately. Profiles select components and determine which are mandatory. Every complete deployment includes the `openshift-ai-foundation` selection. A targeted component operation does not certify the full Platform.

Resolve transitive dependencies once per ID. Reject missing or duplicate IDs, cycles and dependencies from reusable modules to demos. Platform must stand alone. New cross-module dependencies require [owner approval](0007-architectural-authority.md). An Operator can install others with it. Its Subscription then lists every accompanying build in the annotation `rhai-demo/installs-with`. Deployment shows the whole InstallPlan for review and refuses it if any build differs.

If an installation cannot wait for a dependency to be ready, review the contract before introducing a second dependency mechanism.

### Deployment and evidence

Use one shared Bash deployment entry point and one shared validation entry point. Components supply checks without individual deployment scripts. [deploy.sh](../../deployment/scripts/deploy.sh) and [validate.sh](../../deployment/scripts/validate.sh) implement the `--component` form. The `--profile` form is planned.

```bash
./deployment/scripts/deploy.sh --profile openshift-ai-foundation
./deployment/scripts/deploy.sh --component platform-mlflow
./deployment/scripts/deploy.sh --profile enterprise-rag --plan
./deployment/scripts/validate.sh --component platform-mlflow --readiness
./deployment/scripts/validate.sh --profile openshift-ai-foundation
```

1. **Plan.** Select a profile or component, resolve the graph and show the ordered plan without writes. Check rendered resource identities across the selection. Reuse shared Applications. Removing a selection never authorizes an uninstall.
2. **Preflight.** Verify the environment, ownership, permissions and lifecycle evidence. Run optional read-only component preflight checks before its first write. For live calls, enforce the project cluster and identity guard.
3. **Reconcile.** Find each Application through its component’s directory and register it directly, in dependency order. App of Apps and ApplicationSet are deferred. Applications synchronize and self-heal automatically and never prune by default. Removal is an explicit lifecycle operation. Let Argo CD apply Kustomize desired state. Keep deployment idempotent. Use an optional runtime configuration step only when the supported procedure requires it. Document its timing, side effects and safe rerun behavior. Never wait for a condition that this step must first establish.
4. **Gate dependents.** Verify the intended Git revision and sync state, then run the component's read-only `validate.sh --readiness`. Require usable APIs, services and backing resources. Retry pending checks within a bounded timeout. Failure or timeout blocks affected dependents.
5. **Validate.** Run each selected component's read-only `validate.sh` and the profile checks. Prove the intended user outcome separately where writes are necessary. Document test identity, side effects, cleanup and evidence. Verify shared components still serve existing profiles after changes.

Exit 0 means pass, 1 means failure and 2 means pending. Comprehensive validation may also report warnings with 2. Only readiness exit 0 releases dependents. Report reconciliation, readiness and functional evidence separately.

### Documentation and lifecycle

Every component README covers purpose, architecture, dependencies, product alignment, configuration, deployment, readiness and validation, operations and lifecycle, recovery and removal, known limitations and references.

Follow the [platform lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) from selection through retirement. Each component owner maintains a **Product alignment** section. Compare installation, configuration, operation, maintenance, upgrade, recovery and removal with the official Red Hat guidance for the installed and proposed releases. Use one row per applicable recommendation or requirement.

| Procedure or setting | Red Hat guidance and section link | Project choice and Git path | Evidence and review date | Alignment or deviation ID |
| --- | --- | --- | --- | --- |
| Example topic | Release-specific recommendation | Actual implementation | Check and result | Pending, aligned or deviation |

Record product and support status, Git version pin, channel and update strategy where applicable, observed version, compatibility, support deadline and review date. Recheck when versions, recommendations or behavior change. Keep previews and upstream integrations explicit. If guidance is missing or unclear, mark the item pending and pause the affected rollout.

**Document every deviation**, including departures from recommendations. In the component README record an ID, official source and recommendation, actual difference, rationale, affected profiles, risk and support impact, mitigation, validation, recovery, owner approval reference and date, and review or removal condition. Obtain explicit owner approval before implementing an exception. Link ongoing limitations from [BACKLOG.md](../../BACKLOG.md). Approval cannot confer vendor support.

## Consequences

- The offline check [validate-components.sh](../../deployment/scripts/validate-components.sh) must verify IDs, required files and README sections, Application names, paths and placement, graph validity, agreement of `requires` with the protected Platform graph, Bash syntax, Kustomize renders, manifest inclusion and unique resource ownership. Verification of profile references is planned with `--profile`.
- Human review evaluates the actual configuration and operational evidence. A successful render or healthy Application alone cannot establish product alignment.
- Changes to component ownership, dependencies or lifecycle must update the inventory, graph and affected evidence together. Protect retained state and check all consumers before an approved removal.

[Current decisions and approval process](../../PROJECT.md)
