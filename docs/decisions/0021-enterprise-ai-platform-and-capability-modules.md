# 0021 · Enterprise AI Platform and capability modules

**Status** — Accepted by the project owner on 2026-12-23 in the request to group model lifecycle under Platform and give AI Development its own module. The owner approved the three Platform layers on 2026-12-23. Local baseline acceptance remains separate.

## Context

Every team needs governed models. A model can change more often than the cluster that serves it. The developer portal, workspaces and coding assistants can serve several projects, while the example order service belongs to one walkthrough.

## Decision

Keep the four-directory layout from [0020](0020-repository-layout-and-component-ownership.md). Organize the [four reusable modules](../../gitops/README.md) by ownership.

| Module | Owns | Evidence of success |
| --- | --- | --- |
| 01 Enterprise AI Platform | Hardware, AI infrastructure, inference and model services, governance, observability and the model lifecycle | An approved model serves authorized requests through MaaS. Unauthorized calls fail. |
| 02 AI Development Platform | Developer portal, workspaces, coding assistants, templates and delivery integrations | A developer can make, test and submit a change for review. |
| 03 Enterprise Data | Authorized ingestion, retrieval, customization, application guardrails and RAG evaluation | An answer cites permitted evidence and respects revocation. |
| 04 Agentic AI | Isolated runtimes, identities, tool access, collaboration and agent evaluation | Delegated actions are traceable and unauthorized actions are denied. |

### Three deployment layers within Enterprise AI Platform

Each layer has a [deployment profile](../../deployment/profiles/README.md). These profiles select components within module 01 and share the existing GitOps owners.

1. **`platform-core`** establishes the [15-component foundation](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph), including GPUs, object storage, MLflow and MaaS. It can pass readiness without a serving runtime, model or consumer workload.
2. **`platform-inference`** requires core readiness. It prepares the selected serving runtimes, model hardware profiles, scaling and optimization capabilities. Verify the serving prerequisites without requiring a deployed model.
3. **`platform-model-lifecycle`** requires both core and inference readiness. It uses shared services such as storage, MLflow and MaaS directly, and the serving capabilities from inference. It covers catalog and registry integration, onboarding, deployment, evaluation, benchmarking, tuning, publication and retirement of selected models.

Keep the [component contract](0012-modular-component-and-deployment-contract.md). A layer name selects a profile. Only direct component IDs belong in `requires`. Changes to a model can proceed independently of core installation.

Apply the same [promotion process](../../gitops/01-enterprise-ai-platform/model-lifecycle/README.md) to private and external models. Limit candidates to authorized evaluators through MaaS. Test capability, performance, cost, security and safety against agreed criteria. Record evidence and explicit human approval for the intended use, exact model revision and serving configuration before granting consumer access. Missing or failed checks block promotion. Reassess changes before switching consumers and retain a recovery path.

## Consequences

The three consumer profiles reuse model publications approved for their intended use. Development, Data and Agents can each run without the other two. Keep scenario code, fixtures and walkthroughs in [demos](../../demos/README.md). Only scenario-specific desired state belongs in [gitops/demos](../../gitops/demos/README.md).

This decision supersedes the earlier assignment of Inference and developer tooling in [0001](0001-platform-and-capability-areas.md), [0002](0002-mandatory-gpu-infrastructure.md), [0003](0003-governed-model-access.md) and [0004](0004-separation-of-demos-and-capabilities.md). It updates the module and profile examples in [0012](0012-modular-component-and-deployment-contract.md), model ownership in [0013](0013-protected-platform-architecture.md) and [0016](0016-demo-environment-ownership-and-lifecycle.md), and module placement under [0020](0020-repository-layout-and-component-ownership.md). Preserve existing core IDs, resource writers and [Operator order](0014-platform-operator-and-readiness-order.md). No new Operator or product version is selected here.

[Current decisions and approval process](../../PROJECT.md)
