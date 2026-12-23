# Platform observability

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

Core owns `DSCInitialization`. Check the reconciled monitoring resource without introducing another writer. [platform-observability ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Monitoring | [Monitoring resource](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics) | Review `spec.monitoring` and the controller-managed singleton `default-monitoring`. Confirm metrics storage and retention. | Verify current platform and GPU metrics and appropriate dashboard access. | Pending |
| Migration | [User workload monitoring migration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics) | Map existing queries and alerts before changing collectors. Enabling the stack does not automatically replace user workload monitoring. | Compare coverage and duplicate collection before retiring any existing path. | Pending |
| MaaS | [Platform prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Confirm the metrics path before accepting MaaS. Separate platform metrics from usage evidence for a published model. | Verify collection first, then compare usage with a known authenticated request. | Pending |
