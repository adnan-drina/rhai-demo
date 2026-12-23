# OpenShift AI Operator

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

The Operator supplies the APIs. Core owns the shared custom resources. [platform-rhoai-operator ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

**Target** — [versions.yaml](../../../../versions.yaml) selects OpenShift AI 3.6 on `stable-3.6`. On 2026-12-23 the reference cluster’s catalog offered 3.6.0. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-09-17 with no Extended Update Support. Next support deadline 2027-09-17. Nothing is installed or pinned yet.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Installation | [CLI installation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_the_openshift_ai_operator) | Check dynamically provisioned default storage, namespace, OperatorGroup and Subscription before installing. | Verify the installed CSV and API discovery before Core. | Pending |
| Upgrade policy | [Update channels](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-understanding_update_channels) | Select a supported channel and approval mode for the maintenance window. A starting CSV alone cannot define the upgrade policy. | Compare the installed CSV, available upgrade path and support deadline. | Pending |
| 3.5 → 3.6 | [Pre-upgrade assessment](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Run the documented `rhai-cli upgrade-readiness` assessment for this path. Resolve any remaining DSC v1 storage before upgrade. | Retain the assessment result and removal or migration evidence. | Pending |
| Version evidence | [Installed components](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-viewing_installed_components) | Capture the dashboard component inventory and its upstream versions separately from the Operator version. | Compare the reported versions with the supported product combination. | Pending |
| Retirement | [Uninstallation effects](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-understanding_the_uninstallation_process) | Inventory Operator-managed namespaces and workloads separately from user projects and retained CRDs. | Confirm backups, affected profiles and the approved retention plan before removal. | Pending |
| Removal | [Uninstall OpenShift AI](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-uninstalling_openshift_ai_self_managed) | Red Hat recommends the CLI for removal. Coordinate GitOps reconciliation and owner-approved data retention before following the procedure. | Check retained resources and other consumers afterward. | Pending |
