# 0012 · Modular component and deployment contract

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved that one successful result of the Platform tests opens the gate for every solution and demo that starts directly after it. The same day the owner approved removing the optional stages for a model candidate, which were added on 2026-12-29. On 2026-12-29 the owner approved that corrections in the AI Ops demo stay until the next synchronization. The same day the owner approved that one deployment of both Platform profiles does not repeat an unaffected functional test. On 2026-12-28 the owner approved a deployment that runs without a person on the way: an approved revision covers what it names, the functional tests decide between the two Platform profiles, and three narrow steps run during an installation. The same day the owner asked to clarify when a stage counts as deployed and what paused GPU capacity excuses. The same day the owner approved the exception for the Application of Coolstore. On 2026-12-25 the owner approved expressing deployment order only through the stages in Git, leaving permissions, reconciliation and API checks to the products, requiring functional tests of a profile as a gate that a person passes, and a narrow exception for the dependencies that OpenShift Data Foundation manages.

## Context

Several profiles and demos share one cluster. Overlapping desired state causes competing reconciliation and accidental pruning. People and agents need one way to deploy a component once, verify it and maintain it without disrupting other consumers.

## Decision

Compose every deployment from independent components. This contract applies to the [Platform and every solution](0021-enterprise-ai-platform-and-capability-modules.md), here called modules, and to the components of a demo. [Bootstrap](0009-bash-first-automation.md) establishes GitOps first. It has its own lifecycle and stays outside the ApplicationSets that it enables. The [GitOps guide](../../gitops/README.md#place-a-component) describes the layout and the manifests, the [deployment guide](../../deployment/README.md) the procedure.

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

- **One exception: Coolstore.** The AI Development demo shows a team that delivers its own application, so Argo CD follows that team’s repository in GitLab. A deployment step applies this one Application from Git. Its [AppProject](../../deployment/bootstrap/README.md#the-project-of-coolstore) limits it to that repository, the namespace `coolstore-dev` and three kinds. The Platform owns the AppProject. Another such Application needs owner approval.
- **One exception: the order service of AI Ops.** In this demo an assistant corrects an application after a person approved the change. So only the ApplicationSet `demo-ai-ops` may turn off self-healing. Argo CD still shows the difference, and its next synchronization restores Git. A lasting correction belongs in Git.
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

A stage starts only when the earlier ones are deployed. That means their components, and an existing ApplicationSet does not show it. The rule also holds for a stage that is selected alone. Only a stage that has already started may be repeated to repair it. Paused GPU capacity does not prevent a deployment, but it never counts as ready. Capacity is paused only while nobody requests a GPU worker. A requested worker that is missing or unusable is a failure. The deployment command enforces this order. Nothing of a next profile starts until the one before is ready and validated, and nothing of a solution or demo until the complete Platform is. Between the two Platform profiles, the deployment runs the mandatory functional tests of the first and stops if one fails or is missing. Before a solution or a demo, this is a gate for people: whoever starts it first needs a successful result of the functional tests of the Platform. One result, exit code 0, counts for every solution and demo started directly after it at the same published commit, as long as nothing of the Platform or its GPU has changed. It is not stored. In doubt, run the tests again. The owner accepts both profiles at the end. Progressive syncs of ApplicationSets are a Technology Preview and not used.

### Deployment and lifecycle

- **Use one interface for every module.** People name the Platform, a solution, profile, stage or component, never a path. `platform` stands for every stage of the Platform that Git has. The commands separate reading from writing: preflight, plan, status and validation change nothing. Deployment includes configuration and readiness checks. Functional tests write test data, so they run only on request and once between the two Platform profiles. One that spends money at an external provider needs its component to be named.
- **Validated needs evidence.** The Platform architecture names the mandatory functional tests of each profile. A profile, solution or demo counts as validated only if every one of them ran and showed its result. A missing, skipped or incomplete test is never a pass. Within one deployment run, a result stays valid for the same commit until a later stage affects what it tested. No result is stored, and an explicit test of a profile runs everything.
- **Plan and check before the first write.** Verify the cluster and user, prerequisites and existing owners. Starting a revision that the owner approved also approves the Operator builds that it pins and the [takeovers](../../gitops/platform/ARCHITECTURE.md#shared-resource-ownership) that the architecture names. With `--gpu` it approves the cost of one GPU worker, and without that option none. A second worker always needs its own approval. Any other build or takeover stops the run. Subscriptions stay on manual approval, and every upgrade and removal needs its own approval.
- **Three steps during an installation.** The deployment may restart the OpenTelemetry Operator and Gen AI Studio, each at most once and only if the known symptom is there. It may create and remove one temporary route that shows whether the gateway enforces authentication. This is an exception from the rule against automated recovery. Validation never restarts anything. Reconsider a step when Red Hat fixes its cause.
- **One exception: the dependencies of OpenShift Data Foundation.** The owner approves the build of `odf-operator` with the revision that pins it and reviews the builds of its dependencies as part of that approval. The product may then approve the InstallPlans of these required dependencies itself. Nothing intercepts or overrides that, and the Subscriptions that OLM generates keep their owner. After an upgrade, compare the installed versions and investigate any unexpected change. The exception covers this product only. Its [component guide](../../gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies) holds the evidence, the limits and the conditions for reconsidering it.
- **Deploy idempotently.** An interrupted deployment continues with the same command.
- **Follow one intended revision.** The ApplicationSet and every selected Application must target it and must have reconciled its commit. Only a checkout that matches that commit deploys. A solution follows the same revision as the Platform below it. [ADR 0017](0017-git-workflow-and-demo-releases.md) distinguishes a release from a temporary pin.
- **Validation is mandatory. Automation for one component is exceptional.** Checks are read-only, read what Argo CD, OLM and the products report, and never count an unknown state as a pass. Functional tests demonstrate user outcomes separately.
- **Every component records its [product alignment](0011-red-hat-product-alignment-and-lifecycle-management.md)** in its README and follows the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) from selection to retirement. A deviation needs owner approval first.

## Consequences

- A [light check](../../CONTRIBUTING.md#component-check) renders every stage and component and enforces the rules that Kustomize and Argo CD do not. People review whether a configuration is right. A successful render or a healthy Application does not establish product alignment.
- Adding a profile reuses the Applications and owners that exist. Before an approved removal, check all consumers and protect retained state.
- Changes to ownership, dependencies or lifecycle update the stages, the Platform architecture and the evidence together.

[Current decisions and approval process](../../PROJECT.md)
