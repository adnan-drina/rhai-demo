# OpenShift AI Core

Turns on the parts of OpenShift AI that the platform uses and keeps their settings in one place.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[Argo CD](application.yaml) owns the three shared resources, and no other component writes to them: `DSCInitialization`, `DataScienceCluster` and `OdhDashboardConfig`. [manifests/](manifests/) holds a small base. Each capability adds its own settings, so it can be reviewed and removed alone:

| Feature | Turns on |
| --- | --- |
| [telemetry](manifests/features/telemetry/) | Metrics and traces with their storage |
| [scheduling](manifests/features/scheduling/) | Integration with the separate Kueue Operator |
| [serving](manifests/features/serving/) | KServe and llm-d |
| [experiment-tracking](manifests/features/experiment-tracking/) | The MLflow Operator |
| [catalog-and-registry](manifests/features/catalog-and-registry/) | The Model Catalog and registries |
| [evaluation](manifests/features/evaluation/) | TrustyAI and EvalHub |

Task 006 adds Models-as-a-Service as another feature. Other components configure the services themselves.

**Permission for monitoring resources** — Since [1.5.7](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/whats_new-coo_rel_notes_157) the Cluster Observability Operator accepts writes only from accounts with an additional permission. OpenShift AI 3.6.0 does not bring it, so KServe and telemetry stay blocked. One Role in `redhat-ods-monitoring` gives it to two service accounts of OpenShift AI, without the right to delete.

**Handoff** — The OpenShift AI Operator already created `default-dsci` with its defaults, and only one may exist. Argo CD takes over that resource in place. The plan lists every field that changes, also one that Git sets to `false`, and `deploy.sh` does nothing until you name the resource with `--take-over`. The script permits this for `default-dsci` and `odh-dashboard-config` only, and only while nothing else owns them.

## Dependencies

The [OpenShift AI Operator](../operator/README.md), the [observability Operators](../../../observability/operators/README.md), [Connectivity Link](../../../governance/maas-operators/README.md) and [Kueue](../../compute/kueue/README.md). Bootstrap needs the permissions and the health rule for `DataScienceCluster` from the same commit, so rerun it first.

## Deploy

Review the plan, then deploy. [Deployment](../../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-rhoai-core --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-rhoai-core --take-over default-dsci
```

If a first run stops after OpenShift AI has created `odh-dashboard-config`, the next plan offers the same handoff for it.

## Verify

```bash
./deployment/scripts/validate.sh --component platform-rhoai-core
```

[validate.sh](validate.sh) compares its resources with Git, then checks the state of OpenShift AI, the APIs of its components, that one Kueue instance exists and that the dashboard runs. Telemetry is checked by [platform observability](../../../observability/monitoring/README.md).

## Operations

- **Restart** — Run the verification. Several controllers can need ten minutes.
- **Change a feature** — Edit its directory. Setting a component to `Removed` can delete its workloads, so review the data first.
- **Upgrade** — Follow [ADR 0015](../../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). OpenShift AI keeps the previous selection, so compare new and removed fields. Check whether it brings its own permission for monitoring resources, then remove ours.

## Recovery and removal

An interrupted deployment continues with the same command. To return `default-dsci` to its earlier state, restore the values that the plan listed.

Argo CD never prunes or deletes the three resources. Removing them uninstalls OpenShift AI’s components, so it needs owner approval and a decision about every consumer’s data.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

Core is the sole GitOps owner of `DSCInitialization`, `DataScienceCluster` (DSC) and `OdhDashboardConfig`. Keep feature activation here and service configuration with the consumers. [platform-rhoai-core ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../../docs/decisions/0013-protected-platform-architecture.md)

[ADR 0013](../../../../../docs/decisions/0013-protected-platform-architecture.md) gates Core on the Connectivity Link and Kueue Operators. Verify controller integration here and perform final Kuadrant and enforcement checks on the MaaS path.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Kueue activation | [Management states](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | After the external Operator is available, set `spec.components.kueue.managementState` to `Unmanaged` and `autoCreateQueues` to `false`. | Verify integration and a single Kueue instance before admitting queued work. | Pending |
| DSC API | [Component mapping, v2 to v3](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Prefer `datasciencecluster.opendatahub.io/v3` for new 3.6 GitOps configuration. Review `dashboard.standard`, `aiHub` and changed status conditions. v2 remains served but deprecated. | The manifests match the schema of the installed 3.6.0 build. Compare again after the rollout. | Pending |
| Installation | [Component installation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_openshift_ai_components_using_cli) | The CLI example uses v2. Reconcile examples with the release notes before adopting them. | Verify the DSC Ready phase and component conditions independently of dashboard availability. | Pending |
| MaaS migration | [MaaS configuration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_enable_mass) | Use `aigateway.modelsAsAService` for fresh 3.5+ installations. On upgrades, review legacy `kserve.modelsAsService` before removal. After setting the legacy state to `Removed`, that path cannot be re-enabled. | Check API version and enabled components before and after the migration. | Pending |
| Serving | [llm-d prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) | For the documented deployment path check OpenShift 4.20+, Gateway API and absence of Service Mesh v2. Check multi-node requirements against the actual topology. | Verify gateway readiness and authentication support before deploying a restricted candidate. | Pending |
| Leader Worker Set | [Component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) | Not installed. The requirements list includes it, and the deployment chapter needs it only when one model server spans more than 8 accelerators. Our model uses one GPU, so the owner [deferred it](../../../../../BACKLOG.md#platform-ordering) in Task 005. | Confirm that serving reports no missing requirement. | Pending |
| Upgrade | [Post-upgrade component status](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-updating_installation_status_of_openshift_ai_components_using_web_console) | Upgrades retain the prior component selection. Review new and removed fields explicitly. | Compare enabled components and observed versions with the intended Git revision. | Pending |

## Limitations

- `odh-dashboard-config` is created by OpenShift AI and then managed by Argo CD. OpenShift AI marks it as unmanaged and leaves changes alone, which still needs live evidence.
