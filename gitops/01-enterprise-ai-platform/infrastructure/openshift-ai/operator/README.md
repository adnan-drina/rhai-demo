# OpenShift AI Operator

This Operator provides the OpenShift AI APIs. This component installs the Operator and leaves the platform’s configuration to [Core](../core/README.md).

> **Status, 2026-12-24** — Operator installed on the reference cluster. Validation passes and a rerun changed nothing. Restart and upgrade still need live evidence.

## Architecture

[manifests/](manifests/) holds the `redhat-ods-operator` namespace, an OperatorGroup and the Subscription. [Argo CD](../../../../applications/platform-rhoai-operator.yaml) owns all three.

**DSCInitialization** — The [Operator source for 3.6](https://github.com/red-hat-data-services/rhods-operator/blob/rhoai-3.6/config/rhoai/manager/manager.yaml) sets `DISABLE_DSC_CONFIG` to `false`, so the Operator creates a `DSCInitialization` with default settings when it starts. On the reference cluster it is named `default-dsci`, with monitoring and the trusted CA bundle managed, in `redhat-ods-applications` and `redhat-ods-monitoring`. No page in the 3.6 documentation describes this. The default object is the Operator’s, not a second GitOps owner. Core must then manage the existing object under its name instead of adding another.

**Gateway** — From the default object the Operator also creates a `GatewayConfig`, the GatewayClass `data-science-gateway-class`, the gateway `data-science-gateway`, a login proxy and a public OpenShift Route. It uses the existing router and no new load balancer. Without a dashboard the Route answered 404 on the paths tested.

**Access** — The default `Auth` object allows every authenticated OpenShift user and names `rhods-admins` as the administrator group. [Access](../../identity/access/README.md) decides the final groups.

## Dependencies

No other component. [preflight.sh](preflight.sh) stops the deployment without a single default storage class that provisions volumes, or if Open Data Hub is installed.

## Deploy

Review the plan, deploy, then approve the build. [Deployment](../../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-rhoai-operator --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-rhoai-operator --approve-install-plan rhods-operator.3.6.0
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-rhoai-operator
```

[validate.sh](validate.sh) checks that the pinned build is installed and available and that the `DataScienceCluster` and `DSCInitialization` APIs are served. This is the readiness that Core needs. No dashboard or model serving exists at this point.

## Operations

- **Restart** — Run the verification. Exit code 2 usually means that pods are still starting.
- **Upgrade** — Follow [ADR 0015](../../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md) and the rows below. Change `startingCSV` in [subscription.yaml](manifests/subscription.yaml), publish it, then deploy with approval for the new build.

## Recovery and removal

An interrupted deployment continues with the same command. If the build fails, inspect its CSV and InstallPlan before changing anything.

Removal needs owner approval. Follow Red Hat’s procedure in the rows below. Deleting the Application leaves the Operator running, because Applications have no finalizer.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

The Operator supplies the APIs. Core owns the shared custom resources. [platform-rhoai-operator ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

**Target** — [versions.yaml](../../../../../versions.yaml) selects OpenShift AI 3.6 on `stable-3.6`. On 2026-12-23 the reference cluster’s catalog offered 3.6.0. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-09-17 with no Extended Update Support. Next support deadline 2027-09-17. Git pins `rhods-operator.3.6.0`, with manual approval of each build. The reference cluster runs that build.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Installation | [CLI installation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_the_openshift_ai_operator) | Check dynamically provisioned default storage, namespace, OperatorGroup and Subscription before installing. | Live, 2026-12-24. The CSV succeeded, three Operator pods run and both APIs are served. | Aligned |
| Upgrade policy | [Update channels](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-understanding_update_channels) | Select a supported channel and approval mode for the maintenance window. A starting CSV alone cannot define the upgrade policy. | Compare the installed CSV, available upgrade path and support deadline. | Pending |
| 3.5 → 3.6 | [Pre-upgrade assessment](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Run the documented `rhai-cli upgrade-readiness` assessment for this path. Resolve any remaining DSC v1 storage before upgrade. | Retain the assessment result and removal or migration evidence. | Pending |
| Version evidence | [Installed components](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-viewing_installed_components) | Capture the dashboard component inventory and its upstream versions separately from the Operator version. | Compare the reported versions with the supported product combination. | Pending |
| Retirement | [Uninstallation effects](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-understanding_the_uninstallation_process) | Inventory Operator-managed namespaces and workloads separately from user projects and retained CRDs. | Confirm backups, affected profiles and the approved retention plan before removal. | Pending |
| Removal | [Uninstall OpenShift AI](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-uninstalling_openshift_ai_self_managed) | Red Hat recommends the CLI for removal. Coordinate GitOps reconciliation and owner-approved data retention before following the procedure. | Check retained resources and other consumers afterward. | Pending |

## Limitations

- Git does not describe the objects that the Operator creates by itself. Core takes over `default-dsci`.
- The checks cover installation only.
