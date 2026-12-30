# Observability Operators

These three Operators provide the building blocks for metrics, traces and dashboards in OpenShift AI. The Foundation installs only the Operators, and nothing is collected until Core turns monitoring on. [Stage 07](#architecture) adds the Loki Operator.

> **Status, 2026-12-24** — All three Operators installed on the reference cluster in under three minutes. Validation passes and a rerun changed nothing. [Red Hat support for OpenTelemetry and Tempo is unconfirmed](#support). An upgrade still needs live evidence. Since 2026-12-25 OpenShift AI runs its telemetry with them. A synthetic trace came back from Tempo, and Prometheus returned current metrics. The Loki Operator of stage 07 was installed on 2026-12-26 on the reference cluster, and on 2026-12-28 on a fresh one.

## Architecture

[operator/](operator/) holds a namespace, an OperatorGroup and a Subscription for each Operator. One Application, `platform-observability-operators`, owns all nine resources.

Stage 07 selects [overlays/usage-logs/](overlays/usage-logs/), which adds the Loki Operator and the bucket for the [usage logs](../openshift-ai/README.md#usage-dashboards) of Models-as-a-Service. The Foundation needs neither.

| Operator | Used by OpenShift AI for | Namespace |
| --- | --- | --- |
| Cluster Observability | Prometheus, Alertmanager, Thanos and Perses dashboards | `openshift-cluster-observability-operator` |
| Red Hat build of OpenTelemetry | The collector that receives and forwards metrics and traces | `openshift-opentelemetry-operator` |
| Tempo | Trace storage | `openshift-tempo-operator` |
| Loki, from stage 07 on | Storage of usage logs | `openshift-operators-redhat` |

[Core](../openshift-ai/README.md) selects metrics, traces, storage and retention through `DSCInitialization`. The OpenShift AI Operator then creates the instances. As soon as these APIs exist, it also adds a test `PodMonitor` in `odh-observability-webhook-probe` and alert rules in `redhat-ods-monitoring`. Neither collects anything without a monitoring stack.

## Dependencies

Stage 07 also needs [object storage](../openshift-data-foundation/README.md) and Core. Until then no other component. The monitoring stack that Core turns on also needs cert-manager, which RHDP supplies.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes. The stage installs other Operators as well, and the plan lists their builds.

```bash
./deployment/deploy.sh plan operators-and-infrastructure
```

```bash
./deployment/deploy.sh apply operators-and-infrastructure
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-observability-operators
```

In stage 07 a [step of its own](../../../../deployment/lib/platform/services.sh) creates the Secret `maas-usage-logs-storage` in `redhat-ods-monitoring` from what the bucket claim generated. It never changes an existing one, and the validation compares the two.

The [shared validation](../../../../deployment/README.md#validate) checks that OLM reports each pinned build as `Succeeded`, which includes the APIs that the build declares. This is what Core needs. Whether OpenShift AI finds everything it uses shows after Core: `DSCInitialization` becomes ready only with its telemetry, and the validation of [Core](../openshift-ai/README.md#verify) checks the Perses dashboards. A [functional test](../../cluster-configs/monitoring/README.md) covers metrics and traces.

## Operations

- **Restart** — Run the verification. Exit code 2 usually means that pods are still starting.
- **Upgrade** — OpenTelemetry and Tempo are [rolling releases](#support). Only the latest version stays supported, and Red Hat estimates a new one every three months. The verification names any newer build that waits for approval. Check it before each demo and at least monthly. Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md): change `startingCSV` in the Subscription, publish it, then deploy. A new minor release also needs owner approval.
- **Known issue** — Keep automatic creation of RBAC resources off in the OpenTelemetry Operator. In this build it can [grant permissions that the creator of a collector lacks](https://docs.redhat.com/en/documentation/red_hat_build_of_opentelemetry/3.11/whats_new-otel_rn_3_11_8). Check this when Core creates the first collector.
- **`cert-manager is not available`, although it runs** — The OpenTelemetry Operator checks only at its start whether cert-manager exists and whether it may use it. OpenShift AI grants that permission only once it finds the running Operator, so no installation order avoids this. Until a restart, the Operator then refuses the collector of OpenShift AI and `DSCInitialization` stays not ready. The message in the status of `default-monitoring` names this cause. The deployment of stage 02 therefore [restarts the Operator once](../../../../deployment/lib/platform/services.sh). It deletes its three pods one after the other, but only if this message is there and a pod is older than `default-monitoring`. The owner approved this exception on 2026-12-28. OpenShift AI then tries again by itself, after up to 17 minutes. Both clusters so far needed the restart, and a person did it by hand. The step itself runs first on the next fresh cluster.
- **Expected alerts** — `GoogleCloudExporterDeprecationWarning` fires as long as OpenTelemetry 0.158 is installed, even without a collector. It announces that release 3.12 removes this exporter, so never configure it in Core. `InstallPlanStepAppliedWithWarnings` appears for a few minutes after an installation or upgrade. On 2026-12-24 its events named only older API versions that the Operators still serve beside the current ones.

## Recovery and removal

An interrupted deployment continues with the same command. The three Operators install independently, so one that fails does not affect the others. Inspect its CSV and InstallPlan before changing anything. The validation names each Operator that is missing or not `Succeeded`.

A build that lost its Subscription stops the deployment before the first write, because deploying could take over an installation that this project did not create. Find out who owns it first. How OLM treats such a build has not been tested.

Removal needs owner approval. First turn monitoring off in Core and confirm that its instances are gone, because they stop being managed without their Operator. Decide whether to keep stored metrics and traces. Deleting the Application leaves the Operators running, because Applications have no finalizer. Red Hat documents the removal of [Cluster Observability](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/install-uninstall_coo).

## Product alignment

**OpenShift 5.0 and OpenShift AI 3.6** · Documentation reviewed 2026-12-24

Track the lifecycle of these Operators independently of the OpenShift AI Operator. [platform-observability-operators ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0008](../../../../docs/decisions/0008-kustomize-first-gitops.md)

### Support

Git selects the release line of each product and pins its build, with manual approval. These were the newest builds in the reference cluster’s catalog on 2026-12-24. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 for all three.

| Operator | Pinned build | Full support listed until |
| --- | --- | --- |
| Cluster Observability 1.5 | 1.5.8 | 2030-03-31 |
| OpenTelemetry 0.158 | 0.158.0-202612181007, which is [release 3.11.8](https://docs.redhat.com/en/documentation/red_hat_build_of_opentelemetry/3.11/whats_new-otel_rn_3_11_8) | 2026-12-18, already passed |
| Tempo 0.22 | 0.22.0-7, which is [distributed tracing 3.11.6](https://docs.redhat.com/en/documentation/red_hat_openshift_distributed_tracing_platform/3.11/whats_new-distr_tracing_rn) | 2026-12-18, already passed |

Loki 6.7.2 is the newest build of Red Hat’s catalog on 2026-12-26. It belongs to [OpenShift Logging 6.7](https://docs.redhat.com/en/documentation/red_hat_openshift_logging/6.7/install-install_the_loki_operator), which Red Hat supports on OpenShift 5.0 with full support until 2027-04-04. The community catalog has a package with the same name.

**Support for OpenTelemetry and Tempo is unconfirmed.** Red Hat’s sources disagree, checked last on 2026-12-30, twelve days after the date:

- The life cycle data ends full support of both releases on 2026-12-18 and lists no later phase. It still labels them “Full Support”. The policy page also ends maintenance of OpenTelemetry that day, and gives no version or date for Tempo.
- [Red Hat’s policy](https://access.redhat.com/support/policy/updates/openshift_operators) requires the latest release of a rolling Operator. These are the latest. The life cycle data, the release notes and the `stable` channel offer nothing newer.
- Other rolling Operators, such as Trustee and sandboxed containers, ended full support the day before their next release. The date may therefore be an estimate of that release. This is our inference, not a Red Hat statement.
- OpenShift AI 3.6 [requires both Operators](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-manage_platform_observability) and names no version.

**Deviation OBS-1, approved by the owner on 2026-12-24 in Task 005** — The demo uses both builds for metrics and tracing without confirmed support.

- **Limit** — Synthetic demonstration data only. The exception ends on 2027-01-24 or when a supported release is available, whichever comes first.
- **Risk** — Red Hat may decline a support case, and fixes come only with the next release.
- **Reassess** when a newer build appears in the channel, when Red Hat’s dates change, when Red Hat Support confirms the status, or before any use of real data.
- **Preferred resolution** — Upgrade to a supported release, or get a clarification from Red Hat Support that these builds are supported.
- **Otherwise** — The owner reviews the exception explicitly before it ends. Without a new decision, turn tracing off in [OpenShift AI Core](../openshift-ai/README.md). After that date the [verification](../../cluster-configs/monitoring/README.md#verify) only warns, as the owner decided on 2026-12-28. It blocks neither a deployment nor an acceptance, and it does not extend the exception. Both Operators can stay installed without use.

### Settings

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Dependencies | [Operator prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-manage_platform_observability) | The overview also lists a Perses Operator. The catalog has none, and the Cluster Observability build includes the Perses APIs. Stage 07 adds Loki. Cluster Logging stays out, because only the forwarding of application logs needs it. | Live, 2026-12-24. The Perses Operator runs and its APIs are served. OpenShift AI expects Cluster Observability 1.5.x. The [upstream controller](https://github.com/opendatahub-io/odh-observability) checks this only once metrics storage is configured, so `COOVersionCompatible` stays `False` until Core. It stays `False` for a supported build, a [known fault](../../../../BACKLOG.md#known-limitations) without effect. | Aligned |
| Cluster Observability | [Web console installation](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/install-monitoring_installing_cluster_observability_operator_using_the_web_console) | Same namespace, channel and monitoring label. The guide describes the web console, so the OperatorGroup and Subscription are the equivalent resources. | Live, 2026-12-24. All pods run, the APIs are served and the namespace carries the monitoring label. | Aligned |
| OpenTelemetry | [Command-line installation](https://docs.redhat.com/en/documentation/red_hat_build_of_opentelemetry/3.11/install-otel_installing) | Same resources, except for manual approval and the pinned build. | Live, 2026-12-24. All pods run, the APIs are served and the namespace carries the monitoring label. | Aligned |
| Tempo | [Web console installation](https://docs.redhat.com/en/documentation/red_hat_openshift_distributed_tracing_platform/3.11/install-distr_tracing_tempo_install_web_console) | Same namespace, channel and monitoring label. The guide asks for object storage first. OpenShift AI can also [store traces on a volume](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics), so Core makes that choice. | Live, 2026-12-24. The pod runs, the API is served and the namespace carries the monitoring label. | Aligned |
| Loki | [Command-line installation](https://docs.redhat.com/en/documentation/red_hat_openshift_logging/6.7/install-install_the_loki_operator) | Same resources, except for manual approval and the pinned build. The guide still names channel `stable-6.6`. The catalog offers `stable-6.7` for this release. | Live, 2026-12-26. Build 6.7.2 runs since stage 07, and the usage logs [arrive](../openshift-ai/README.md#usage-dashboards). | Aligned |
| Delivery | [Enable platform observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics) | The guide uses a Helm chart that also installs OpenShift AI and its shared resources. Kustomize avoids a second owner for them. Names and channels match Red Hat’s reference repository, branch `rhoai-3.6`. | Live, 2026-12-24. One Application owns all nine resources, and a rerun changed none of them. | Aligned |

## Limitations

- The checks of this component cover the installation. The [functional test of observability](../../cluster-configs/monitoring/README.md#verify) proves that metrics and traces arrive.
- Red Hat support for the pinned OpenTelemetry and Tempo builds is [unconfirmed](#support).
