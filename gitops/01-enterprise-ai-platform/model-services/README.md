# Model services

Platform owns the catalog and registry, and the shared services for evaluation and experiment tracking. [MLflow](mlflow/README.md), the [model registry](model-registry/README.md) and [evaluation](evaluation/README.md) are part of the `openshift-ai-foundation` profile. Each has its own PostgreSQL instance.

[MaaS](../governance/maas/README.md) owns the shared access policies. [Model lifecycle](../model-lifecycle/README.md) defines the evidence needed to promote individual models. Neither a catalog listing nor a registry entry grants access.
