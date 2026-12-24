# Observability Operators

These three Operators provide the building blocks for metrics, traces and dashboards in OpenShift AI. This component installs only the Operators. Nothing is collected until Core turns monitoring on.

> **Status, 2026-12-24** — All three Operators installed on the reference cluster in under three minutes. Validation passes and a rerun changed nothing. Restart and upgrade still need live evidence. Metrics, traces and dashboards follow after Core.

## Architecture

[manifests/](manifests/) holds a namespace, an OperatorGroup and a Subscription for each Operator. [Argo CD](../../../applications/platform-observability-operators.yaml) owns all nine resources.

| Operator | Used by OpenShift AI for | Namespace |
| --- | --- | --- |
| Cluster Observability | Prometheus, Alertmanager, Thanos and Perses dashboards | `openshift-cluster-observability-operator` |
| Red Hat build of OpenTelemetry | The collector that receives and forwards metrics and traces | `openshift-opentelemetry-operator` |
| Tempo | Trace storage | `openshift-tempo-operator` |

[Core](../../infrastructure/openshift-ai/core/README.md) selects metrics, traces, storage and retention through `DSCInitialization`. The OpenShift AI Operator then creates the instances. As soon as these APIs exist, it also adds a test `PodMonitor` in `odh-observability-webhook-probe` and alert rules in `redhat-ods-monitoring`. Neither collects anything without a monitoring stack.

## Dependencies

No other component. The monitoring stack that Core turns on also needs cert-manager, which RHDP supplies.

## Deploy

Review the plan, deploy, then approve the three builds. [Deployment](../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deploy.sh --component platform-observability-operators --plan
```

```bash
./deploy.sh --component platform-observability-operators \
  --approve-install-plan cluster-observability-operator.v1.5.8 \
  --approve-install-plan opentelemetry-operator.v0.158.0-202612181007 \
  --approve-install-plan tempo-operator.v0.22.0-7
```

## Verify

```bash
./validate.sh --component platform-observability-operators
```

[validate.sh](validate.sh) checks that the pinned builds are installed and available and that the monitoring, Perses, OpenTelemetry and Tempo APIs are served. This is the readiness that Core needs. Metrics, traces and dashboards are tested after Core.

## Operations

- **Restart** — Run the verification. Exit code 2 usually means that pods are still starting.
- **Upgrade** — OpenTelemetry and Tempo are [rolling releases](#support). Only the latest version stays supported, and Red Hat estimates a new one every three months. The verification names any newer build that waits for approval. Check it before each demo and at least monthly. Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md): change `startingCSV` in the Subscription, publish it, then deploy with approval for the new build. A new minor release also needs an approved target in [versions.yaml](../../../../versions.yaml).
- **Expected alerts** — `GoogleCloudExporterDeprecationWarning` fires as long as OpenTelemetry 0.158 is installed, even without a collector. It announces that release 3.12 removes this exporter, so never configure it in Core. `InstallPlanStepAppliedWithWarnings` appears for a few minutes after an installation or upgrade. On 2026-12-24 its events named only older API versions that the Operators still serve beside the current ones.

## Recovery and removal

An interrupted deployment continues with the same command. The three Operators install independently, so one that fails does not affect the others. Inspect its CSV and InstallPlan before changing anything.

Removal needs owner approval. First turn monitoring off in Core and confirm that its instances are gone, because they stop being managed without their Operator. Decide whether to keep stored metrics and traces. Deleting the Application leaves the Operators running, because Applications have no finalizer. Red Hat documents the removal of [Cluster Observability](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/install-uninstall_coo).

## Product alignment

**OpenShift 5.0 and OpenShift AI 3.6** · Documentation reviewed 2026-12-24 · [Release and evidence status](../../README.md#review-status)

Track the lifecycle of these Operators independently of the OpenShift AI Operator. [platform-observability-operators ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0008](../../../../docs/decisions/0008-kustomize-first-gitops.md)

### Support

[versions.yaml](../../../../versions.yaml) selects the release lines. Git pins each build with manual approval. These were the newest builds in the reference cluster’s catalog on 2026-12-24. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 for all three.

| Operator | Pinned build | Full support listed until |
| --- | --- | --- |
| Cluster Observability 1.5 | 1.5.8 | 2030-03-31 |
| OpenTelemetry 0.158 | 0.158.0-202612181007 | 2026-12-18, already passed |
| Tempo 0.22 | 0.22.0-7, which is [distributed tracing 3.11.6](https://docs.redhat.com/en/documentation/red_hat_openshift_distributed_tracing_platform/3.11/whats_new-distr_tracing_rn) | 2026-12-18, already passed |

For OpenTelemetry and Tempo, Red Hat lists no newer release, and the catalog received builds in the same week as that date. [Red Hat’s policy](https://access.redhat.com/support/policy/updates/openshift_operators) asks for the latest version of a rolling release, so we treat these builds as current. Red Hat does not confirm this explicitly. Next check 2027-01-24.

### Settings

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Dependencies | [Operator prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-manage_platform_observability) | The overview also lists a Perses Operator. The catalog has none, and the Cluster Observability build includes the Perses APIs. Loki and Cluster Logging are left out because no logging feature is selected. | Live, 2026-12-24. The Perses Operator runs and its APIs are served. OpenShift AI expects Cluster Observability 1.5.x. The [upstream controller](https://github.com/opendatahub-io/odh-observability) checks this only once metrics storage is configured, so `COOVersionCompatible` stays `False` until Core. Verify it then. | Pending |
| Cluster Observability | [Web console installation](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/install-monitoring_installing_cluster_observability_operator_using_the_web_console) | Same namespace, channel and monitoring label. The guide describes the web console, so the OperatorGroup and Subscription are the equivalent resources. | Live, 2026-12-24. All pods run, the APIs are served and the namespace carries the monitoring label. | Aligned |
| OpenTelemetry | [Command-line installation](https://docs.redhat.com/en/documentation/red_hat_build_of_opentelemetry/3.11/install-otel_installing) | Same resources, except for manual approval and the pinned build. | Live, 2026-12-24. All pods run, the APIs are served and the namespace carries the monitoring label. | Aligned |
| Tempo | [Web console installation](https://docs.redhat.com/en/documentation/red_hat_openshift_distributed_tracing_platform/3.11/install-distr_tracing_tempo_install_web_console) | Same namespace, channel and monitoring label. The guide asks for object storage first. OpenShift AI can also [store traces on a volume](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics), so Core makes that choice. | Live, 2026-12-24. The pod runs, the API is served and the namespace carries the monitoring label. | Aligned |
| Delivery | [Enable platform observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics) | The guide uses a Helm chart that also installs OpenShift AI and its shared resources. Kustomize avoids a second owner for them. Names and channels match Red Hat’s reference repository, branch `rhoai-3.6`. | Live, 2026-12-24. One Application owns all nine resources, and a rerun changed none of them. | Aligned |

## Limitations

- The checks cover installation only. Nothing here proves that a metric or trace is collected.
- Support for the pinned OpenTelemetry and Tempo builds rests on our reading of the rolling-release policy.
