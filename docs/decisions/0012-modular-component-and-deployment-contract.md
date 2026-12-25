# 0012 · Modular component and deployment contract

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved refocusing this record on the enduring contract, consolidating ADR 0005 on GitOps profiles into it, and the refinements of Task 005.1 on composition, readiness, revisions, the unified deployment interface and independently selected solutions. After the independent review it also requires the complete Platform below every solution, mandatory functional tests and published inputs.

## Context

Several profiles and demos share one cluster. Overlapping desired state causes competing reconciliation and accidental pruning. People and agents need one way to deploy a component once, verify it and maintain it without disrupting other consumers.

## Decision

Compose every deployment from independent components. This contract applies to the [Platform and every solution](0021-enterprise-ai-platform-and-capability-modules.md), here called modules, and to the components of a demo. [Bootstrap](0009-bash-first-automation.md) establishes GitOps first. It has its own lifecycle and stays outside the ApplicationSets that it enables. The [GitOps guide](../../gitops/README.md#place-a-component) describes the layout and the manifests, the [deployment guide](../../deployment/README.md) the procedure.

### Components

- **Declarative and self-contained.** Manifests, a registration and a README make a complete component. It renders on its own, every manifest in it is reachable, and it contains nothing that runs.
- **Clear boundary.** One component has one operational responsibility and one Argo CD Application. Installing an Operator and configuring its product are separate parts, so each can have its own gate where the product needs that.
- **Stable identity.** A globally unique ID names the Application, the entry in the dependency graph and the validation result. It never depends on a directory, sequence number, release or environment.
- **No custom script by default.** Add a step only for a requirement that native capabilities and the shared checks cannot meet. It lives [under `deployment/`](0020-repository-layout-and-component-ownership.md), and the component README justifies it. [ADR 0024](0024-prefer-supported-native-capabilities.md) applies.

### Ownership

- **Every resource that Git manages has exactly one owner** across all stages, modules, demos and the bootstrap. API group, kind, namespace and name identify it. A profile reuses a component and never creates a second owner.
- **A shared resource has one component that declares all of its configuration.** A new capability changes it inside that component. The [Platform architecture](../../gitops/platform/ARCHITECTURE.md#shared-resource-ownership) assigns the shared resources.
- **What an Operator generates belongs to that Operator.** Git configures it through the Operator’s own resources.
- **Retirement, replacement and transfer of ownership are explicit lifecycle operations** with owner approval, a handoff and a way back.

Never change another component’s resource with a hook, a Job, a script or a second Application. Never ignore differences, because that hides drift. A field that an Operator or a documented Red Hat procedure must write at run time is a valid exception. Keep it narrow and [listed](../../deployment/README.md#what-the-scripts-add).

### Composition and profiles

Each module has one ApplicationSet. Kustomize overlays select its components in cumulative stages, and the ApplicationSet generates their Applications. Nobody writes an Application by hand.

- **A stage keeps everything from the earlier ones.** It adds components or gives an earlier one another configuration, through ordinary Kustomize patches or overlays inside that component. The component keeps its Application, its resources and its owner. The change is intentional, visible in review and affects only clusters at that stage.
- **Applications and resources never disappear by accident.** Neither the ApplicationSet nor an Application deletes or prunes. Changing the sync policy, finalizer or generator that ensure this needs owner approval. Leaving something out never authorizes its removal.
- **A profile is complete at a named stage.** The two Platform profiles share one ApplicationSet.
- **A solution is selected by itself.** Its ApplicationSet arrives with its first component and never repeats a component of the Platform. No stage selects a component of another module.
- **Dependencies point one way.** Solutions build on the complete Platform with governed model access, and demos on both. The Platform never depends on a solution or a demo, and no module depends on a demo.

### Dependencies and readiness

A protected graph is the only place that lists dependencies between components. Each prerequisite is in an earlier stage. A dependency between solutions needs [owner approval](0007-architectural-authority.md).

| Term | Means |
| --- | --- |
| **Deployed** | The intended configuration is applied, and everything runs that needs no GPU |
| **Ready** | Infrastructure, capacity and services are operational |
| **Validated** | The intended user outcome was demonstrated |

A stage starts only when the earlier ones are deployed. Paused GPU capacity does not prevent that, but it never counts as ready. Nothing of a next profile starts until the one before is ready and validated, and nothing of a solution or demo until the complete Platform is. This also holds when an existing Application is adopted and when an interrupted deployment continues. The order in which Applications are created proves none of this, and progressive syncs of ApplicationSets are a Technology Preview and not used.

### Deployment and lifecycle

- **Use one interface for every module.** People name the Platform, a solution, profile, stage or component, never a path. `platform` stands for the complete Platform. As long as Git cannot deploy a part of it, the command names that part and does not report completion. The commands separate reading from writing: preflight, plan, status and validation change nothing. Deployment includes configuration and readiness checks. Functional tests write test data, so they run only on request.
- **Validated needs evidence.** The Platform architecture names the mandatory functional tests of each profile. A profile, solution or demo counts as validated only if every one of them ran and showed its result. A missing, skipped or incomplete test is never a pass, and a stage or component alone validates nothing.
- **Plan and check before the first write.** Verify the cluster and user, prerequisites, permissions and existing owners. A person approves each Operator build, takeover, removal and GPU expenditure by name. Starting a deployment approves none of them.
- **Deploy idempotently.** An interrupted deployment continues with the same command.
- **Follow one intended revision.** The ApplicationSet and every selected Application must target it and must have reconciled its commit. Mixed revisions never pass. Everything that decides about a deployment, including new files and the automation, must match that commit. Only a read-only plan accepts unpublished work. A solution follows the same revision as the Platform below it. [ADR 0017](0017-git-workflow-and-demo-releases.md) distinguishes a release from a temporary pin.
- **Validation is mandatory. Automation for one component is exceptional.** Checks are read-only, and a state that they do not know is never a pass. They verify the APIs that the platform requires, independently of what an installed build declares. Functional tests demonstrate user outcomes separately.
- **Every component records its [product alignment](0011-red-hat-product-alignment-and-lifecycle-management.md)** in its README and follows the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) from selection to retirement. A deviation needs owner approval first.

## Consequences

- An [offline check](../../CONTRIBUTING.md#component-check) enforces the contract. It cannot judge whether a configuration is right, so people review that. A successful render or a healthy Application does not establish product alignment.
- Adding a profile reuses the Applications and owners that exist. Before an approved removal, check all consumers and protect retained state.
- Changes to ownership, dependencies or lifecycle update the inventory, graph, stages and evidence together.

[Current decisions and approval process](../../PROJECT.md)
