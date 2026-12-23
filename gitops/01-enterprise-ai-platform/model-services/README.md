# Model services

Platform owns catalog and registry capabilities and the shared services for evaluation and experiment tracking. [MLflow](mlflow/README.md) is in the mandatory core. The `platform-model-lifecycle` profile selects catalog, registry and evaluation capabilities as needed after core and inference readiness. Their implementations are pending. Follow [product alignment](../../../CONTRIBUTING.md#platform-lifecycle) before selecting tools.

[MaaS](../governance/maas/README.md) owns the shared access policies. [Model lifecycle](../model-lifecycle/README.md) defines the evidence needed to promote individual models. Neither a catalog listing nor a registry entry grants access.
