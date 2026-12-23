# MLflow

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

Core enables the MLflow Operator. This component configures the shared tracking service. Keep metadata recovery independent of the MaaS database. [platform-mlflow ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Scope | [MLflow and MLflowConfig](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | Use the cluster-scoped `MLflow` named `mlflow`. A project override uses a namespaced `MLflowConfig` named `mlflow`. | Check the singleton and verify access boundaries between projects. | Pending |
| Metadata | [Deploy MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | For the production-oriented option, evaluate PostgreSQL and `spec.backendStoreUriFrom`. Select the provider and recovery owner before rollout. | Verify the connection and restore a test run with its metric. | Pending |
| Artifacts | [Workspace-aware artifact serving](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | Check S3 credentials, storage destinations and workspace isolation. When proxying artifacts, avoid a direct S3 URI as the default artifact root. | Write and retrieve a test artifact and verify denial from an unrelated project. | Pending |
