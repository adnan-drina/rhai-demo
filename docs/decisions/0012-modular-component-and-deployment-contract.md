# 0012 · Modular component and deployment contract

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved that an assignment or an operating window authorizes a deployment and its GPU. The same day the owner approved shortening this record. Two more approvals date from that day. One successful result of the Platform tests opens the gate for every solution and demo that starts directly after it. The optional stages for a model candidate are gone. Git holds the earlier amendments.

## Context

Several profiles and demos share one cluster. Overlapping desired state causes competing reconciliation and accidental pruning. Contributors need one way to deploy a component once, verify it and maintain it without disrupting other consumers.

## Decision

Compose every deployment from independent components. This contract applies to the [Platform and every solution](0021-enterprise-ai-platform-and-capability-modules.md), here called modules, and to the components of a demo. [Bootstrap](0009-bash-first-automation.md) establishes GitOps first. It has its own lifecycle and stays outside the ApplicationSets that it enables. The [GitOps guide](../../gitops/README.md#place-a-component) describes how to write a component, the [deployment guide](../../deployment/README.md) how to deploy it.

### Components

- **Declarative and self-contained.** Manifests, a registration and a README make a complete component. It renders on its own and contains nothing that runs.
- **Clear boundary.** One component has one operational responsibility and one Argo CD Application. Installing an Operator and configuring its product are separate parts, so each can have its own gate where the product needs that.
- **Stable identity.** A globally unique ID names the Application and the validation result. It never depends on a directory, sequence number, release or environment.
- **No custom script by default.** Add a step only for a requirement that native capabilities and the shared checks cannot meet. It lives [under `deployment/`](0020-repository-layout-and-component-ownership.md), and the component README justifies it. [ADR 0024](0024-prefer-supported-native-capabilities.md) applies.

### Ownership

- **Every resource that Git manages has exactly one owner** across all stages, modules, demos and the bootstrap. API group, kind, namespace and name identify it. A profile reuses a component and never creates a second owner.
- **A shared resource has one component that declares all of its configuration.** A new capability changes it inside that component. The [Platform architecture](../../gitops/platform/ARCHITECTURE.md#shared-resource-ownership) assigns the shared resources.
- **What an Operator generates belongs to that Operator.** Git configures it through the Operator’s own resources.
- **Retirement, replacement and transfer of ownership are explicit lifecycle operations** with owner approval, a handoff and a way back.

Never change another component’s resource with a hook, a Job, a script or a second Application. Never ignore differences, because that hides drift. A field that an Operator or a documented Red Hat procedure must write at run time is a valid exception. Keep it narrow and [listed](../../deployment/README.md#what-the-scripts-add).

### Composition and profiles

Each module has one ApplicationSet. Kustomize overlays select its components in cumulative stages, and the ApplicationSet generates their Applications. Nobody writes an Application by hand.

- **One exception: Coolstore**, approved on 2026-12-28. The AI Development demo shows a team that delivers its own application, so Argo CD follows that team’s repository in GitLab. A deployment step applies this one Application from Git. Its [AppProject](../../deployment/bootstrap/README.md#the-project-of-coolstore) limits it to that repository, the namespace `coolstore-dev` and three kinds. The Platform owns the AppProject. Another such Application needs owner approval.
- **One exception: the order service of AI Ops**, approved on 2026-12-29. In this demo an assistant corrects an application after a person approved the change. So only the ApplicationSet `demo-ai-ops` may turn off self-healing. Argo CD still shows the difference, and its next synchronization restores Git. A lasting correction belongs in Git.
- **A stage keeps everything from the earlier ones.** It adds components or gives an earlier one another configuration, through ordinary Kustomize patches or overlays inside that component. The component keeps its Application, its resources and its owner. The change is intentional, visible in review and affects only clusters at that stage.
- **Applications and resources never disappear by accident.** Neither the ApplicationSet nor an Application deletes or prunes. Changing the sync policy, finalizer or generator that ensure this needs owner approval. Leaving something out never authorizes its removal.
- **A profile is complete at a named stage.** The two Platform profiles share one ApplicationSet.
- **A solution is selected by itself.** Its ApplicationSet arrives with its first component and never repeats a component of the Platform. No stage selects a component of another module.
- **Dependencies point one way.** Solutions build on the complete Platform with governed model access, and demos on both. The Platform never depends on a solution or a demo, and no module depends on a demo.

### Dependencies and readiness

The stages in Git express the order: each prerequisite of a component is in an earlier stage. The [Platform architecture](../../gitops/platform/ARCHITECTURE.md#dependency-graph) explains the dependencies to people and governs the review of a stage. Nothing executes it. A dependency between solutions needs [owner approval](0007-architectural-authority.md).

| Term | Means |
| --- | --- |
| **Deployed** | The intended configuration is applied, and everything runs that needs no GPU |
| **Ready** | Infrastructure, capacity and services are operational |
| **Validated** | The intended user outcome was demonstrated |

- **A stage starts only when the components of the earlier ones are deployed**, also when it is selected alone. An existing ApplicationSet does not show it. Only a stage that has already started may be repeated to repair it. The deployment command enforces this order.
- **Paused GPU capacity does not prevent the deployment of a stage, but it never counts as ready.** Capacity is paused only while nobody requests a GPU worker. A requested worker that is missing or unusable is a failure.
- **A profile, solution or demo starts for the first time only after what it builds on is ready and validated.** For Models-as-a-Service that is the Foundation, and for a solution or demo the complete Platform. This evidence needs a running GPU.
- **Between the two Platform profiles the deployment is the gate.** It runs the mandatory functional tests of the Foundation and stops if one fails or is missing.
- **Before a solution or a demo people are the gate.** Whoever starts it first needs a successful result of the functional tests of the Platform. One result, exit code 0, counts for every solution and demo started directly after it at the same published commit, as long as nothing of the Platform or its GPU has changed. In doubt, run the tests again.
- **The owner accepts both profiles at the end.**

Progressive syncs of ApplicationSets are a Technology Preview and not used.

### Validation

- **Validated needs evidence.** The Platform architecture names the mandatory functional tests of each profile. A profile, solution or demo counts as validated only if every one of them ran and showed its result. A missing, skipped or incomplete test is never a pass.
- **No result is stored.** Within one deployment run, a result stays valid for the same commit until a later stage affects what it tested. An explicit test of a profile runs everything.
- **Checks are mandatory and read-only.** They read what Argo CD, OLM and the products report, and never count an unknown state as a pass. Automation for one component is exceptional.
- **Functional tests are separate.** They demonstrate user outcomes and write test data, so they run only on request and once between the two Platform profiles. One that spends money at an external provider needs its component to be named.

### Deployment and lifecycle

- **Use one interface for every module.** People name the Platform, a solution, profile, stage or component, never a path. The commands separate reading from writing: preflight, plan, status and validation change nothing.
- **Follow one intended revision.** The ApplicationSet and every selected Application must target it and must have reconciled its commit. Only a checkout that matches that commit deploys. A solution follows the same revision as the Platform below it. [ADR 0017](0017-git-workflow-and-demo-releases.md) distinguishes a release from a temporary pin.
- **Plan and check before the first write.** Verify the cluster and user, prerequisites and existing owners.
- **An assignment or an operating window authorizes a deployment once**, with its repetitions and corrections. The revision is one that was [published with authorization](0017-git-workflow-and-demo-releases.md#who-may-publish).
- **The revision covers what it names**: the Operator builds that it pins and the [takeovers](../../gitops/platform/ARCHITECTURE.md#shared-resource-ownership) that the architecture names. Any other build or takeover stops the run. Subscriptions stay on manual approval. An upgrade or a removal needs an approval that names it.
- **GPU capacity follows the agreed limits.** Without `--gpu` a deployment starts none. With it, it starts one worker, whose cost the assignment or the [operating window](0016-demo-environment-ownership-and-lifecycle.md#operating-window) must cover. A second worker needs an approval that names it.
- **Deploy idempotently.** An interrupted deployment continues with the same command.
- **Three steps during an installation**, approved on 2026-12-28. The deployment may restart the OpenTelemetry Operator and Gen AI Studio, each at most once and only if the known symptom is there. It may create and remove one temporary route that shows whether the gateway enforces authentication. This is an exception from the rule against automated recovery. Validation never restarts anything. Reconsider a step when Red Hat fixes its cause.
- **One exception: the dependencies of OpenShift Data Foundation**, approved on 2026-12-25. The owner approves the build of `odf-operator` with the revision that pins it and reviews the builds of its dependencies as part of that approval. The product may then approve the InstallPlans of these required dependencies itself. Nothing intercepts or overrides that, and the Subscriptions that OLM generates keep their owner. The exception covers this product only. Its [component guide](../../gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies) holds the evidence, the limits, the check after an upgrade and the conditions for reconsidering it.
- **Every component records its [product alignment](0015-product-version-management-and-controlled-upgrades.md)** in its README and follows the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) from selection to retirement. A deviation needs owner approval first.

## Consequences

- A [light check](../../CONTRIBUTING.md#component-check) renders every stage and component and enforces the rules that Kustomize and Argo CD do not. People review whether a configuration is right. A successful render or a healthy Application does not establish product alignment.
- Before an approved removal, check all consumers and protect retained state.
- Changes to ownership, dependencies or lifecycle update the stages, the Platform architecture and the evidence together.

[Current decisions and approval process](../README.md)
