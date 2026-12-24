# 0021 · Enterprise AI Platform and capability modules

**Status** — Accepted by the project owner on 2026-12-23 in the request to group model lifecycle under Platform and give AI Development its own module. Local baseline acceptance remains separate.

**Last amended** — 2026-12-24. The owner approved two Platform profiles in place of three layers, and the boundary between baseline qualification and advanced evaluation, in Task 005.

## Context

Every team needs governed models. Cluster operators need to investigate issues independently of the tools used to build applications or run application agents. A model can change more often than the cluster that serves it. The developer portal, workspaces and coding assistants can serve several projects, while the example order service belongs to one walkthrough.

## Decision

Follow the [repository layout](0020-repository-layout-and-component-ownership.md). Organize [reusable modules](../../gitops/README.md) by ownership. Enterprise AI Platform supplies shared services. Each optional module addresses a distinct user need.

| Module | Owns | Evidence of success |
| --- | --- | --- |
| 01 Enterprise AI Platform | Hardware, AI infrastructure, inference and model services, governance, observability and the model lifecycle | An approved model serves authorized requests through MaaS. Unauthorized calls fail. |
| 02 AI Development Platform | Developer portal, workspaces, coding assistants, templates and delivery integrations | A developer can make, test and submit a change for review. |
| 03 Enterprise Data | Authorized ingestion, retrieval, customization, application guardrails and advanced evaluation, including RAG, custom datasets and adversarial tests | An answer cites permitted evidence and respects revocation. |
| 04 Agentic AI | Isolated runtimes, identities, tool access, collaboration and agent evaluation | Delegated actions are traceable and unauthorized actions are denied. |
| [05 AI Ops](../../gitops/05-ai-ops/README.md) | AI-assisted cluster operations, including OpenShift Lightspeed installation, configuration, upgrades, recovery and removal | An authorized operator receives an answer, MaaS attributes the request and a user without access is denied. |

### Two deployment profiles within Enterprise AI Platform

These [profiles](../../deployment/profiles/README.md) select components within module 01 and share the existing GitOps owners. The [Platform architecture](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#deployment-profiles) lists them.

1. **`openshift-ai-foundation`** establishes an operational AI platform, from GPU infrastructure to the first privately hosted model. It includes scheduling, storage, identity, MLflow, observability, the model catalog and registry, inference services and evaluation. Consumer access stays closed.
2. **`models-as-a-service`** requires the Foundation. It adds governed access to private and external models, baseline qualification and controlled publication.

Platform owns the shared evaluation service and baseline qualification, meaning standard benchmarks and performance tests. Enterprise Data owns advanced evaluation workflows and reuses that service.

Keep the [component contract](0012-modular-component-and-deployment-contract.md). Only direct component IDs belong in `requires`. Changes to a model can proceed independently of the shared services.

Apply the same [promotion process](../../gitops/01-enterprise-ai-platform/model-lifecycle/README.md) to private and external models. Limit candidates to authorized evaluators through MaaS. Test capability, performance, cost, security and safety against agreed criteria. Record evidence and explicit human approval for the intended use, exact model revision and serving configuration before granting consumer access. Missing or failed checks block promotion. Reassess changes before switching consumers and retain a recovery path.

## Consequences

Each [consumer profile](../../deployment/profiles/README.md#consumer-profiles) runs independently of other consumers. Reuse shared Platform services and model publications approved for the intended use and audience. Keep walkthroughs, fixtures and scenario-specific components in [demos](../../demos/README.md).

The optional [AI Ops profile](../../deployment/profiles/ai-ops/README.md) uses Platform identity, monitoring and gateway services. Lightspeed needs a model approved for cluster operations and a verified MaaS route before user access. Its installation is outside the [RHDP prerequisites](0016-demo-environment-ownership-and-lifecycle.md) and its readiness is independent of Platform readiness. Future tool integrations require review of shared ownership and access boundaries before implementation.

[Current decisions and approval process](../../PROJECT.md)
