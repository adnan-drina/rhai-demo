# Observability Operators

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

Track the lifecycle of the prerequisite Operators independently of the OpenShift AI Operator. [platform-observability-operators ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0008](../../../../docs/decisions/0008-kustomize-first-gitops.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Dependencies | [Operator prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-manage_platform_observability) | Review Cluster Observability, OpenTelemetry, Tempo, Perses and cert-manager. Check Loki and Cluster Logging only for selected logging features. | Record each required Operator version, channel and API readiness. Reconcile any difference between overview and installation guidance. | Pending |
| Delivery | [Enable platform observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics) | Compare the documented installation with the Kustomize path in the overview. Preserve Core ownership of shared resources if evaluating chart output. | Check for duplicate owners and confirm supported installation and update steps for the selected release. | Pending |
