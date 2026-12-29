# Monitoring

Collects metrics and traces from the platform and its GPUs and shows them in the web console and the OpenShift AI dashboard.

> **Status, 2026-12-25** — Deployed on the reference cluster. Metrics, alerts and rule results are on volumes, OpenShift AI collects the GPU metrics, and the functional test passed. Seven days of retention still need time to show.

## Architecture

Argo CD owns the settings in [instance/](instance/): seven days of cluster and project metrics, alert silences and rule results on volumes, and the console pages for dashboards and traces.

**Data source for charts** — The [data source](instance/console-data-source.yaml) `thanos-querier-datasource` lets charts in the web console read the metrics of the cluster, as [Red Hat describes](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/configure-coo_perses_dashboards_datasources_global_thanos). OpenShift Lightspeed needs it to draw a chart. The console asks Prometheus with the permissions of the signed-in user, so nobody sees more than before. Prepared on 2026-12-28, not deployed.

OpenShift AI runs its own metrics and trace storage. [Core](../../components/openshift-ai/instance/features/telemetry/) turns it on, and OpenShift AI collects the GPU metrics itself. This component checks the result and adds no second collector. Usage per consumer and gateway metrics follow with Models-as-a-Service in Task 006.

## Dependencies

[OpenShift AI Core](../../components/openshift-ai/README.md) and the [NVIDIA GPU Operator](../../components/gpu-operator-certified/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan projects-and-data-services
```

```bash
./deployment/deploy.sh apply projects-and-data-services
```

The first deployment restarts the monitoring pods one by one, because they move to volumes. Metrics collected before are lost.

## Verify

```bash
./deployment/deploy.sh validate --component platform-observability
```

The settings are ConfigMaps, which report no result, and OpenShift AI creates the telemetry itself. A [step of its own](../../../../deployment/lib/platform/services.sh) therefore checks the outcome: Prometheus, Alertmanager and Thanos Ruler keep their data on volumes. The functional test below shows the GPU metrics. The telemetry of OpenShift AI is part of the ready `DSCInitialization`, which the validation of [Core](../../components/openshift-ai/README.md) checks. It also warns once the exception OBS-1 has ended. While a GPU runs, open the GPU dashboard as `ai-admin` and confirm that it shows values.

The [functional test](../../../../deployment/tests/functional/platform-observability.sh) sends a synthetic trace through the collector, and reads it back from Tempo by its ID. Then it asks Prometheus for a sample of the GPU utilization that is less than two minutes old and comes from the current GPU worker. That shows the whole way of a metric, from the exporter on the node to Prometheus. Without a running GPU this part is pending.

```bash
./deployment/deploy.sh test --component platform-observability
```

## Operations

- **Storage** — For each of two replicas: Prometheus has 40 GiB for the cluster and 20 GiB for projects, Alertmanager 2 GiB and Thanos Ruler 5 GiB. Red Hat [requires volumes](https://docs.redhat.com/en/documentation/monitoring_stack_for_red_hat_openshift/5.0/configure-monitoring_configuring_persistent_storage) for all three in clusters with several nodes. Volumes can grow but not shrink. Watch them before extending the retention or adding many rules.
- **Traces** — Send only synthetic data while [exception OBS-1](../../components/observability-operators/README.md#support) is in force. After 2027-01-24 the verification warns, but stops no deployment. The owner then has to [decide](../../components/observability-operators/README.md#support).

## Recovery and removal

An interrupted deployment continues with the same command. Metrics and traces are not backed up. Removing the settings returns monitoring to temporary storage. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23

Core owns `DSCInitialization`. Check the reconciled monitoring resource without introducing another writer. [platform-observability ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Monitoring | [Monitoring resource](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics) | Review `spec.monitoring` and the controller-managed singleton `default-monitoring`. Confirm metrics storage and retention. | Live, 2026-12-25. Platform and GPU metrics arrive. On 2026-12-28 `ai-admin` saw data in the console dashboards for the GPU, the cluster and model serving. The dashboards as `ai-developer` are still open. | Pending |
| Migration | [User workload monitoring migration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-enabling_the_observability_stack_and_metrics) | Map existing queries and alerts before changing collectors. Enabling the stack does not automatically replace user workload monitoring. | Compare coverage and duplicate collection before retiring any existing path. | Pending |
| Data source for charts | [Global data source for Thanos Querier](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/configure-coo_perses_dashboards_datasources_global_thanos) | The page also names a Secret with credentials. We create none, because a shared credential would show everyone the same data. An existing data source of the Operator works without one. | After the deployment, open a chart as `ai-admin`, and as an account without access to metrics | `Available` on 2026-12-28. The charts are pending. |
| MaaS | [Platform prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Confirm the metrics path before accepting MaaS. Separate platform metrics from usage evidence for a published model. | Live, 2026-12-26. The [functional test](../../components/models-as-a-service/README.md#verify) compares the counters with its own authenticated requests, and it passed. | Aligned |

## Limitations

- OpenShift owns `cluster-monitoring-config` only by name. If another tool writes to it, the deployment stops instead of taking it over.
- The trace store ran out of memory in an earlier project at the default 256 MiB. Watch it after the rollout. No setting was changed in advance.
- Alerts, logs and usage reports are not part of this milestone.
