# OpenShift AI Core

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

Core is the sole GitOps owner of `DSCInitialization`, `DataScienceCluster` (DSC) and `OdhDashboardConfig`. Keep feature activation here and service configuration with the consumers. [platform-rhoai-core ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../../docs/decisions/0013-protected-platform-architecture.md)

[ADR 0014](../../../../../docs/decisions/0014-platform-operator-and-readiness-order.md) gates Core on the Connectivity Link and Kueue Operators. Verify controller integration here and perform final Kuadrant and enforcement checks on the MaaS path.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Kueue activation | [Management states](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | After the external Operator is available, set `spec.components.kueue.managementState` to `Unmanaged` and `autoCreateQueues` to `false`. | Verify integration and a single Kueue instance before admitting queued work. | Pending |
| DSC API | [Component mapping, v2 to v3](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Prefer `datasciencecluster.opendatahub.io/v3` for new 3.6 GitOps configuration. Review `dashboard.standard`, `aiHub` and changed status conditions. v2 remains served but deprecated. | Compare the render and readiness checks with the installed schema. | Pending |
| Installation | [Component installation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_openshift_ai_components_using_cli) | The CLI example uses v2. Reconcile examples with the release notes before adopting them. | Verify the DSC Ready phase and component conditions independently of dashboard availability. | Pending |
| MaaS migration | [MaaS configuration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_enable_mass) | Use `aigateway.modelsAsAService` for fresh 3.5+ installations. On upgrades, review legacy `kserve.modelsAsService` before removal. After setting the legacy state to `Removed`, that path cannot be re-enabled. | Check API version and enabled components before and after the migration. | Pending |
| Serving | [llm-d prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) | For the documented deployment path check OpenShift 4.20+, Gateway API and absence of Service Mesh v2. Check multi-node requirements against the actual topology. | Verify gateway readiness and authentication support before deploying a restricted candidate. | Pending |
| Leader Worker Set | [Component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) | The requirements list includes Leader Worker Set. The deployment chapter qualifies it by topology. Resolve applicability for the chosen model layout before rollout. No component owns this Operator yet. See the [open decision](../../../../../BACKLOG.md#platform-ordering). | Record topology, release and prerequisite owner. | Pending |
| Upgrade | [Post-upgrade component status](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-updating_installation_status_of_openshift_ai_components_using_web_console) | Upgrades retain the prior component selection. Review new and removed fields explicitly. | Compare enabled components and observed versions with the intended Git revision. | Pending |
