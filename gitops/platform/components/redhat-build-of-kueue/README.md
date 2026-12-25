# Red Hat build of Kueue

Kueue decides which GPU workloads may start and which wait for quota. This component installs only its Operator.

> **Status, 2026-12-24** — Operator installed on the reference cluster in under a minute. Validation passes and a rerun changed nothing. Restart, upgrade and admission still need live evidence.

## Architecture

[operator/](operator/) holds the `openshift-kueue-operator` namespace, an OperatorGroup and the Subscription. Argo CD owns all three. Core later activates the integration, and [platform-gpu-quotas](../../cluster-configs/gpu-quotas/README.md) owns queues and quotas.

## Dependencies

No other component. The Operator needs cert-manager, which RHDP supplies. A [check of its own](../../../../deployment/lib/platform/operators.sh) stops the deployment before its first write if the cert-manager controller, webhook or CA injector is unavailable. OLM does not know this requirement, so it would install the Operator anyway.

## Deploy

Review the plan, deploy, then approve the build. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes. The stage installs other Operators as well, and the plan lists their builds.

```bash
./deployment/deploy.sh plan operators
```

```bash
./deployment/deploy.sh apply operators --approve-install-plan kueue-operator.v1.5.1
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-kueue
```

The [shared validation](../../../../deployment/README.md#validate) checks that the pinned build is installed and available and that the cluster serves `kueues.kueue.openshift.io`. The [Subscription](operator/subscription.yaml) names that API, so a build that stops bringing it is noticed. This is what Core needs. Admission and quotas are tested after Core.

## Operations

- **Restart** — Run the verification. Exit code 2 usually means that pods are still starting.
- **Upgrade** — Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Change `startingCSV` in [subscription.yaml](operator/subscription.yaml), publish it, then deploy with approval for the new build.

## Recovery and removal

An interrupted deployment continues with the same command. If the build fails, inspect its CSV and InstallPlan before changing anything.

Removal needs owner approval and must follow the removal of Core’s Kueue integration and all queues. Deleting the Application leaves the Operator running, because Applications have no finalizer. No removal procedure for OpenShift 5.0 was found in Red Hat’s documentation, so review one before the first removal.

## Product alignment

**OpenShift 5.0 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../README.md#review-status)

The Red Hat build of Kueue supplies the scheduler integration. Core owns the DSC fields. Only the quotas component manages project-defined queues. [platform-kueue ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

The [readiness gates](../../ARCHITECTURE.md#readiness-gates) place this Operator before Core. Kueue instance and webhook readiness follow DSC activation. See [validation still required](../../../../BACKLOG.md#platform-ordering).

**Target** — [versions.yaml](../../../../versions.yaml) selects the Red Hat build of Kueue 1.5 on `stable-v1.5`. On 2026-12-23 the reference cluster’s catalog offered 1.5.1. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-02-27 and maintenance until 2027-03-31. Next support deadline 2027-02-27. Git pins `kueue-operator.v1.5.1`, with manual approval of each build. The reference cluster runs that build.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Cluster prerequisite | [cert-manager verification](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-cert_manager_install_cli) | Check the configured cert-manager installation before Kueue. RHDP supplies it on the [reference environment](../../../../deployment/environments/rhdp-aws/README.md#observed-state). Confirm the owner before any change. | Live, 2026-12-24. The controller, webhook and CA injector are available, and the deployment stops otherwise. | Aligned |
| Operator | [OpenShift 5.0 installation](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-kueue_install_kueue_operator) | Same namespace and monitoring label in [namespace.yaml](operator/namespace.yaml). The guide describes the web console, so the OperatorGroup and Subscription are the equivalent resources. | Live, 2026-12-24. Both Operator pods run, the API is served and the namespace carries the monitoring label. | Aligned |
| Installation order | [Configure workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Verify cert-manager and install the Red Hat build of Kueue Operator before Core enables integration. | The Operator runs before Core, with no Kueue instance yet. Admission readiness follows after Core. | Pending |
| Integration | [Management states](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | For this Operator, use `Unmanaged` for the DSC integration. The deprecated embedded `Managed` mode conflicts with it. | After activation, verify a single instance and the admission webhook. Check for an instance created by OpenShift AI before defining one. | Pending |
| Migration | [Migrate to the Red Hat build](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Existing workloads need a migration plan. Do not mix the embedded and external installations. | Compare workload admission, queue assignment and existing workloads after migration. | Pending |

## Limitations

- The checks cover installation only. Nothing here proves that a workload is queued or admitted.
