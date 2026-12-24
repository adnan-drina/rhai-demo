# Deployment profiles

[ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) defines the Platform profiles and independent consumers. The directories reserve profile names. Runnable selections are pending. Deploy [individual components](../README.md#deploy-a-component) until a profile is complete.

## Platform profiles

| Profile | Requires | Ready when |
| --- | --- | --- |
| [`openshift-ai-foundation`](openshift-ai-foundation/) | Environment preflight and GitOps bootstrap | All [17 components](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#openshift-ai-foundation) pass, including the first private model. Consumers have no access to it. |
| [`models-as-a-service`](models-as-a-service/) | `openshift-ai-foundation` | All [MaaS components](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#models-as-a-service) pass, and each published model has passed [qualification and approval](../../gitops/01-enterprise-ai-platform/model-lifecycle/README.md) for its intended use. |

A rejected candidate leaves the Foundation healthy.

## Consumer profiles

Each profile requires the approved models it uses from `models-as-a-service`. None requires another consumer profile.

| Profile | Selection |
| --- | --- |
| [`ai-development`](ai-development/) | Approved coding model and [developer tooling](../../gitops/02-ai-development-platform/README.md) |
| [`enterprise-rag`](enterprise-rag/) | Approved models for embedding, reranking and generation with [authorized retrieval](../../gitops/03-enterprise-data/README.md) |
| [`agentic-ai`](agentic-ai/) | Approved models and [controlled agent execution](../../gitops/04-agentic-ai/README.md) |
| [`ai-ops`](ai-ops/README.md) | Approved model for cluster operations and [OpenShift Lightspeed](../../gitops/05-ai-ops/README.md) |

Use the [dependency graph](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph) to plan selections. Under the [component contract](../../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-profiles), `requires` lists direct component IDs only. Resolve dependencies once per ID. Reuse an approved publication when its intended use and permissions match. Selecting a profile never grants approval. Removing a selection never authorizes an uninstall.
