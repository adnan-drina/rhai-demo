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

**Permission for monitoring resources** — Since [1.5.7](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/whats_new-coo_rel_notes_157) the Cluster Observability Operator accepts writes only from accounts with an additional permission. OpenShift AI 3.6.0 does not bring it, so KServe, telemetry and the observability pages of the dashboard stayed blocked. One Role in `redhat-ods-monitoring` gives it to the service accounts of KServe, of the dashboard module, `dashboard-operator`, and of the monitoring module, `odh-observability`, without the right to delete. It follows the [correction that Red Hat merged for 3.6](https://github.com/red-hat-data-services/odh-observability/pull/127) after this build. Ours differs from it in two ways:

- It leaves out the right to delete. If OpenShift AI must remove a monitor, for example when telemetry is turned off, an administrator has to do it.
- The three accounts share the Role, so KServe and the dashboard module also get the permission for monitors that read a token file. They do not need it, and it has no effect, because they may not write monitors at all.

KServe became ready with our Role on 2026-12-25. Telemetry was still refused then, because the first version named the account of the main Operator.

**Handoff** — The OpenShift AI Operator already created `default-dsci` with its defaults, and only one may exist. Argo CD takes over that resource in place. The plan names every field that changes, also one that Git sets to `false`, but not its current value. `deploy.sh` does nothing until you name the resource with `--take-over`. The script permits this for `default-dsci` and `odh-dashboard-config` only, and only while nothing else owns them.

**`--take-over` does not hold back Argo CD.** Once the Application exists, it synchronizes `main` by itself. As soon as `DataScienceCluster` is ready, it applies the values in Git to `odh-dashboard-config` without asking. The owner therefore approves the dashboard values before the Application is registered or a change is published.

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

OpenShift AI creates `odh-dashboard-config` during the first run, and Argo CD usually takes it over in that run. If the run stops in between, the next plan offers the handoff. [Compare the values](#before-a-takeover) before you continue.

## Verify

```bash
./deployment/scripts/validate.sh --component platform-rhoai-core
```

[validate.sh](validate.sh) compares its resources with Git, then checks the state of OpenShift AI, the APIs of its components, that one Kueue instance exists and that the dashboard runs. Telemetry is checked by [platform observability](../../../observability/monitoring/README.md).

## Operations

- **Restart** — Run the verification. Several controllers can need ten minutes.
- **Change a feature** — Edit its directory. Setting a component to `Removed` can delete its workloads, so review the data first.
- **Upgrade** — Follow [ADR 0015](../../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). OpenShift AI keeps the previous selection, so compare new and removed fields. Check whether it brings its own permission for monitoring resources, for the monitoring module and for KServe. Remove ours only for the accounts that it covers.

## Recovery and removal

An interrupted deployment continues with the same command.

### Before a takeover

Save both resources outside Git, because neither the plan nor Argo CD records the previous values. Each run creates its own directory, so earlier copies stay.

```bash
source deployment/scripts/lib.sh && load_env && check_oc_logged_in && (umask 077 && copy="$HOME/rhai-demo-private/$(date -u +%Y%m%dT%H%M%SZ)" && mkdir -p "$copy" && oc get odhdashboardconfig odh-dashboard-config -n redhat-ods-applications -o json >"$copy/dashboard.json" && oc get dscinitialization default-dsci -o json >"$copy/dsci.json" && jq .spec "$copy/dashboard.json" "$copy/dsci.json")
```

Compare the dashboard settings with [dashboard-config.yaml](manifests/dashboard-config.yaml) and the [features](manifests/features/). Note which ones are missing on the cluster. They have the [default of the product](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference). Settings that Git does not name stay as they are.

### When a synchronization waits for `DataScienceCluster`

The running synchronization stays bound to its commit, so a published correction does not reach it. If `DataScienceCluster` becomes ready in the meantime, it continues and takes over the dashboard configuration.

1. Save and compare the values. The owner approves them, the publication and the end of the running synchronization. **Stop** if the copy is incomplete, the cluster differs from what was approved, or the Argo CD controller lacks a permission. For a permission, follow the [bootstrap rules](../../../../bootstrap/README.md#rules-for-component-applications) first.
2. Publish the correction. Refresh `platform-rhoai-core` in Argo CD. **Stop** if it does not compare with the new commit.
3. Select **Terminate** for the running synchronization. Argo CD is expected to start one for the new commit by itself, wait for `DataScienceCluster` and take over the dashboard configuration without asking again. Verify the commit of the new synchronization.
4. **Stop** if none is running after five minutes, if it fails, or if `DataScienceCluster` is not ready after 20 minutes. Do not terminate again. Read the conditions of the Application and of `DataScienceCluster` to find the cause.
5. Run `deploy.sh` with `--plan`, then without it, and [verify](#verify). Add `--take-over odh-dashboard-config` only if the plan still offers it.

**Manual recovery** — If the cause is resolved and Argo CD still starts nothing, the owner can approve a manual **Sync** of the new commit. Select all resources and leave Prune, Force and Replace off. It takes over the dashboard configuration like the automatic one.

### Undo a takeover

Argo CD reverts a value that is changed only on the cluster, so undo it in Git, publish and let Argo CD synchronize. An earlier commit does not help if it holds the same values.

- **Setting in the copy** — Put the saved value into Git.
- **Setting missing in the copy** — Delete its line from Git, also in a feature. Argo CD then removes a setting that it applied itself, and the product default returns.

Compare the cluster with the copy afterwards. If a removed setting is still there, stop and find out what sets it.

### Removal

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
