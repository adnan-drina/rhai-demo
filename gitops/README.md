# OpenShift GitOps

[Bootstrap OpenShift GitOps](bootstrap/README.md) before you deploy a component. Each component is [self-contained](../docs/decisions/0020-repository-layout-and-component-ownership.md#a-component-is-self-contained). Its `application.yaml` follows the [rules for component Applications](bootstrap/README.md#rules-for-component-applications) and targets the `manifests/` directory beside it, or an overlay inside that directory. [Deploy a component](../deployment/README.md#deploy-a-component) with one command.

## Reusable AI modules

Start with the [two deployment profiles](01-enterprise-ai-platform/ARCHITECTURE.md#deployment-profiles) of Enterprise AI Platform. Follow [ADR 0021](../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) and the [profile selections](../deployment/profiles/README.md). Select other modules for the use case. Numbers guide navigation. [Dependencies](01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph) govern deployment.

| Module | What to find here | Related walkthrough |
| --- | --- | --- |
| [01 · Enterprise AI Platform](01-enterprise-ai-platform/README.md) | Infrastructure, serving, evaluation and governed model publication | [From token consumer to token provider](../demos/README.md#offer-a-model) |
| [02 · AI Development Platform](02-ai-development-platform/README.md) | Portal, workspaces, coding assistants, templates and CI/CD | [Enterprise development](../demos/enterprise-development/README.md) |
| [03 · Enterprise Data](03-enterprise-data/README.md) | Private knowledge, retrieval and evaluation | [Enterprise RAG](../demos/enterprise-rag/README.md) |
| [04 · Agentic AI](04-agentic-ai/README.md) | Isolated agent execution, tool access and collaboration | [Enterprise Agents](../demos/enterprise-agents/README.md) |
| [05 · AI Ops](05-ai-ops/README.md) | Optional OpenShift Lightspeed and planned AI-assisted cluster operations | [AI Ops with OCP5](../demos/ai-ops/README.md) |

A component that serves one scenario belongs [with its demo](../demos/README.md#deployable-examples). For a complete reusable component, see [MLflow](01-enterprise-ai-platform/model-services/mlflow/README.md).

See the [component contract](../PROJECT.md#component-contract) and [deployment layout](../deployment/README.md).
