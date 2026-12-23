# Kueue

## Product alignment

**OpenShift 5.0 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

The Red Hat build of Kueue supplies the scheduler integration. Core owns the DSC fields. Only the quotas component manages project-defined queues. [platform-kueue ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

[ADR 0014](../../../../../docs/decisions/0014-platform-operator-and-readiness-order.md) places this Operator before Core. Kueue instance and webhook readiness follow DSC activation. See [validation still required](../../../../../BACKLOG.md#platform-ordering).

**Target** — [versions.yaml](../../../../../versions.yaml) selects the Red Hat build of Kueue 1.5 on `stable-v1.5`. On 2026-12-23 the reference cluster’s catalog offered 1.5.1. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-02-27 and maintenance until 2027-03-31. Next support deadline 2027-02-27. Nothing is installed or pinned yet.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Cluster prerequisite | [cert-manager verification](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-cert_manager_install_cli) | Check the configured cert-manager installation before Kueue. RHDP supplies it on the [reference environment](../../../../../deployment/environments/rhdp-aws/README.md#observed-state). Confirm the owner before any change. | Verify the Operator and serving webhooks. Stop on a missing prerequisite. | Pending |
| Operator | [OpenShift 5.0 installation](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-kueue_install_kueue_operator) | Enable cluster monitoring on `openshift-kueue-operator`. | Verify the running Operator, API discovery and namespace monitoring label before Core. | Pending |
| Installation order | [Configure workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Verify cert-manager and install the Red Hat build of Kueue Operator before Core enables integration. | Confirm the Operator is running before activation, then check admission readiness. | Pending |
| Integration | [Management states](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | For this Operator, use `Unmanaged` for the DSC integration. The deprecated embedded `Managed` mode conflicts with it. | After activation, verify a single instance and the admission webhook. Check for an instance created by OpenShift AI before defining one. | Pending |
| Migration | [Migrate to the Red Hat build](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Existing workloads need a migration plan. Do not mix the embedded and external installations. | Compare workload admission, queue assignment and existing workloads after migration. | Pending |
