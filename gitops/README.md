# OpenShift GitOps

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

| Directory | Holds |
| --- | --- |
| [platform/](platform/README.md) | **Enterprise AI Platform**, the mandatory foundation with integrated model inference |
| [solutions/](#solutions) | Enterprise AI capabilities that build on the Platform. Select each one by itself. |

These directories only declare the desired state. [One command](../deployment/README.md) deploys, checks and operates it, after the [bootstrap](../deployment/bootstrap/README.md) of OpenShift GitOps.

The Platform and every solution are laid out alike. `argocd/` holds an ApplicationSet with the deployment stages. The components are grouped into products, cluster settings and models. Start with the README of a component: it says why the component exists and how to deploy, check, operate and remove it. [Connectivity Link](platform/components/redhat-connectivity-link/README.md) is a complete example. To add or change one, start with [Place a component](#place-a-component).

## Platform

The Platform delivers the first solution itself: an approved model that authorized users call through Models-as-a-Service (MaaS). The [stages](platform/ARCHITECTURE.md#deployment-stages) of its two profiles lead there, and its [dependency graph](platform/ARCHITECTURE.md#dependency-graph) explains their order. The [review status](platform/README.md#review-status) shows what exists today. The matching walkthroughs are [Enterprise AI Platform](../demos/enterprise-ai-platform/README.md) and [Models-as-a-Service](../demos/models-as-a-service/README.md).

## Solutions

AI Development Platform and AI Ops are deployed, and the owner accepted them for the demonstration. Enterprise Data and Agentic AI are planned, with nothing to deploy yet.

| Solution | What it adds | Ready when | Demonstration |
| --- | --- | --- | --- |
| [AI Development Platform](solutions/ai-appdev/README.md) | Developer portal, workspaces, coding assistants, software delivery and modernization | A developer can make, test and submit a change | [Enterprise AI-assisted development](../demos/enterprise-development/README.md) |
| [Enterprise Data](solutions/ai-data/README.md) | Private data processing, enterprise knowledge, RAG, customization and advanced evaluation | An answer cites permitted evidence | [Enterprise RAG](../demos/enterprise-rag/README.md) |
| [Agentic AI](solutions/ai-agents/README.md) | Isolated agent execution, tool access, collaboration and AgentOps | Agent actions are traceable and unauthorized ones are denied | [Collaborative enterprise agents](../demos/enterprise-agents/README.md) |
| [AI Ops](solutions/ai-ops/README.md) | AI-assisted cluster operations, including OpenShift Lightspeed | An authorized operator gets an answer, MaaS attributes the request, and a user without access is denied | [AI Ops with OCP5](../demos/ai-ops/README.md) |

- **Every solution needs the complete and validated Platform**, because it reaches approved models through MaaS. [Run its functional tests](../deployment/README.md#commands) before you start one. It reuses an approved publication when the intended use and permissions match.
- **No solution needs another one.** The directory `solutions/` only groups them. It adds no order and no shared ApplicationSet. [ADR 0021](../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#solutions) says who owns what.
- **Each solution gets its own ApplicationSet with its first component** and is then a target of the deployment command.
- **Selecting a solution approves nothing**, and leaving one out never uninstalls it.

A component that serves one scenario belongs [with its demo](../demos/README.md#deployable-examples).

## Place a component

The [component contract](../docs/decisions/0012-modular-component-and-deployment-contract.md) says what a component must fulfil. The rest of this guide shows how. A light [component check](../CONTRIBUTING.md#component-check) enforces part of it.

| Component | Directory |
| --- | --- |
| Part of Enterprise AI Platform, including everything for model inference | `gitops/platform/<group>/<component>/` |
| Part of one [approved solution](../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#solutions) | `gitops/solutions/<solution>/<group>/<component>/` |
| Only for one scenario | `demos/<scenario>/gitops/<component>/`, with that demo’s ApplicationSet beside it in `argocd/` |

The Platform and each solution have the same groups. Create one only with its first content. A new solution, or a dependency between two of them, needs owner approval. The Platform never depends on a solution or a demo.

| Group | Holds |
| --- | --- |
| `argocd/` | The ApplicationSet of the Platform or solution in `base/` and its cumulative stages in `overlays/<NN-stage>/` |
| `components/` | Products, named after the Operator or product |
| `cluster-configs/` | Settings of the cluster that serve several products |
| `models/` | One directory per model, and the publication of models |

```text
<component>/
    README.md             required
    operator/             the namespace, OperatorGroup and Subscription of an Operator, nothing else
    instance/             configures something that is already installed
    aggregate/            only ../operator and ../instance, when one deployment covers both
    overlays/<name>/      another configuration for a later stage
```

Create only what the component needs, and at least one source. Add no placeholder. A setting or optional feature belongs to the source that owns the resource. If the Operator and its product need separate gates, each source is a component of its own with its own ID and Application. OpenShift AI is the only such case. A script does not belong here.

Register the component with one entry in a stage. This is the only registration. Never write an Application yourself, not even as an App of Apps.

```yaml
- op: add
  path: /spec/generators/0/list/elements/-
  value:
    name: platform-mlflow
    path: gitops/platform/components/mlflow/instance
```

The README has [eight sections](../CONTRIBUTING.md#component-documentation). Where a product needs something that Git cannot declare, it also justifies the [step](../deployment/README.md#add-a-component-step) under `deployment/`.

## Change a component in a later stage

A later capability can need other settings in a component that is already deployed. Give that component an overlay of its own source with ordinary patches, and let the later stage point the existing entry to it. The Application keeps its name and resources, so nothing changes owner. A stage may do only this and add no component. Clusters at the earlier stage stay as they are.

```yaml
# <component>/overlays/<name>/kustomization.yaml
resources:
  - ../../instance
patches:
  - path: <resource>.yaml
```

```yaml
# applications.yaml of the later stage
- op: test      # fails if the entry is another component
  path: /spec/generators/0/list/elements/7/name
  value: platform-rhoai-core
- op: replace
  path: /spec/generators/0/list/elements/7/path
  value: gitops/platform/components/openshift-ai/overlays/<name>
```

- The overlay may change and add. A resource that it no longer renders is a removal, which is a lifecycle operation of its own.
- `deploy.sh plan` names the live resources that the overlay would change.
- Choose a stage after everything that the new configuration needs. The owner reviews that order.

## Write the manifests

- Use one resource per YAML file, with an explicit namespace where it has one. Keep the files flat beside `kustomization.yaml` and reach every one from there. Use Kustomize components for optional features.
- Install an Operator through its documented installation resources, and configure the product through its custom resources. Keep what a controller generates out of Git.
- An Operator can install others with it. Only then its Subscription lists the accompanying builds in `rhai-demo/installs-with`, because OLM can put them into the same InstallPlan. A deployment refuses an InstallPlan with any other build. Data Foundation [approves its dependencies itself](platform/components/openshift-data-foundation/README.md#approval-of-dependencies), which is an approved exception for this product only.
- Keep Git cluster-neutral. Supply environment values through documented, scoped patches. Pin reviewed images and record their sources.
- Render a necessary Helm chart offline under [ADR 0008](../docs/decisions/0008-kustomize-first-gitops.md). Record its source, version, digest, tool version, values, patches and the steps to reproduce it. Review the generated resources and hooks.
- Choose a stable ID such as `platform-mlflow` that never depends on a directory, profile or stage. Put everything that the component depends on in an earlier stage.

## Own and change resources

- Every resource has [one owner](../docs/decisions/0012-modular-component-and-deployment-contract.md#ownership), which declares its complete configuration. Change a shared resource such as `DataScienceCluster` with a feature, patch or overlay in the component that owns it.
- Separate resources whose lifecycles differ, especially persistent data, Operators and content that changes often. Protect retained data from pruning and deletion. Document sync policy, readiness and retention in the README.
- Keep model changes independent of OpenShift AI Core, and follow the [model lifecycle](platform/models/README.md#model-lifecycle).
- Preserve tracking metadata. Avoid blanket sync overrides and destructive replacements.
- Before a rename, move, split or removal, compare the rendered identities and plan a reviewed handoff with a way back. Account for pruning, finalizers, cluster-specific patches and dependent profiles. Afterwards verify tracking and that the resources continued.
- **Before you take over an Operator or a namespace** that something else installed, such as another GitOps tool or a cluster manager:
  - Keep exactly one OperatorGroup in the namespace. With a second one, [OLM installs nothing there](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-olm_operatorgroups_troubleshooting), whatever its name is. The deployment finds a second Subscription of the same Operator, but not a second OperatorGroup, so look yourself: `oc get operatorgroups,subscriptions,csv -n <namespace>`.
  - Choose one owner for the namespace, the OperatorGroup and the Subscription. Two controllers with equal manifests still compete. `managedFields` and the tracking annotation show who writes today.
  - Stop the synchronization and the pruning of the previous owner first, and protect the three resources from its deletion. Leaving them out of its manifests hands nothing over and can delete them.
  - Remove a surplus OperatorGroup only after the one that stays exists. Then check that one is left, that the build is `Succeeded` and that the other does not come back.
  - Declare a namespace that several Operators share only once. `openshift-operators` and its OperatorGroup belong to OpenShift, so a component there brings only its Subscription.
- Argo CD applies the objects, and [the command](../deployment/README.md) applies the stages. `oc apply -k` on a component or stage would skip the guard, the ownership checks and the order of the stages.
