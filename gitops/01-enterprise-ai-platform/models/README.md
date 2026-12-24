# Model deployments

Each model has its own component here. It names the exact artifact, its runtime settings and who may use it. The artifact must be registered in [`demo-registry`](../model-services/model-registry/README.md) first.

| Model | Purpose | Access |
| --- | --- | --- |
| [Qwen3.8 27B](qwen3-8-27b/README.md) | First private model | Administrators and automated checks, until Task 006 publishes it |

Every model follows the [promotion process](../model-lifecycle/README.md). Publication and external providers belong to [governance](../governance/). External providers need an explicit review of what leaves the cluster. Follow the [component contract](../../../docs/decisions/0012-modular-component-and-deployment-contract.md) for a new model.
