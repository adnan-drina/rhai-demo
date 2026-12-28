# NVIDIA GPU Operator

Installs the driver on GPU workers, offers their GPUs to OpenShift and publishes GPU metrics.

> **Status, 2026-12-25** — Deployed on the reference cluster. The driver loads on the GPU worker, the node offers one GPU, and the functional test passed. The same on a fresh cluster on 2026-12-28. A restart and an upgrade still need live evidence.

## Architecture

[operator/](operator/) holds the `nvidia-gpu-operator` namespace, an OperatorGroup and the Subscription. [instance/](instance/) holds one `ClusterPolicy`, its list of GPU metrics and a dashboard. Argo CD owns all six and creates the policy after the Operator runs.

The policy pins the driver to 595.112.07 instead of the Operator’s default. Our nodes run RHCOS 10.2 with kernel 6.12, and [NVIDIA’s known issues](https://docs.nvidia.com/datacenter/cloud-native/openshift/latest/known-issues.html) list the default and other drivers as failing there.

The OpenShift web console shows GPU temperature, power, clock, utilization and memory under **Observe → Dashboards → NVIDIA DCGM Exporter Dashboard**. [NVIDIA’s procedure](https://docs.nvidia.com/datacenter/cloud-native/openshift/latest/enable-gpu-monitoring-dashboard.html) creates it as a ConfigMap, which Git [declares](instance/kustomization.yaml). The [file](instance/dashboard/dcgm-exporter-dashboard.json) comes from [release 4.9.0](https://github.com/NVIDIA/dcgm-exporter/blob/4.9.0/grafana/dcgm-exporter-dashboard.json), the version of our exporter. Only temperature and power differ, because our exporter publishes them under their older names. We leave out the community plugin for the **Overview** page, because Red Hat does not support it. On 2026-12-25 the queries of all eight charts returned data on the reference cluster. The owner opened the page the same day. `ai-admin` has to [select the project](#operations) first, so the ConfigMap also carries the label that NVIDIA lists as optional.

## Dependencies

[GPU workers](../../cluster-configs/gpu-workers/README.md) and [Node Feature Discovery](../nfd/README.md).

## Deploy

Review the plan, then deploy, then approve the build. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan gpu-operator
```

```bash
./deployment/deploy.sh apply gpu-operator --approve-install-plan gpu-operator-certified.v26.7.3
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-nvidia-gpu-operator
```

The [shared validation](../../../../deployment/README.md#validate) checks the Operator and the policy. A [step of its own](../../../../deployment/lib/platform/gpu.sh) adds that every GPU worker offers its GPU. The policy can report `ready` without that, because the Operator serves only nodes that Node Feature Discovery labelled. Without a GPU worker the component can be deployed, but it is not ready.

With a running GPU, the [functional test](../../../../deployment/tests/functional/platform-nvidia-gpu-operator.sh) confirms the GPU type, the result of the CUDA workload that the Operator runs on each new node and live values from the metrics exporter.

```bash
./deployment/deploy.sh test --component platform-nvidia-gpu-operator
```

## Operations

- **Resume** — A new GPU worker needs up to 15 minutes until its driver is ready. On 2026-12-28 it took 7.5.
- **Dashboard shows `Bad Request`** — Select the project `nvidia-gpu-operator` in the list at the top of the page, then the dashboard. A project in the address of the page is not enough. With **All Projects** this affects every dashboard on that page for `ai-admin`, not only NVIDIA’s. Found on 2026-12-28 with OpenShift 5.0.6 and Cluster Observability Operator 1.5.8:
  - The page asks whether the user may read the metrics API in all namespaces. `ai-admin` may do so only in `openshift-monitoring`, through a [narrow role](../../cluster-configs/users-and-projects/README.md#architecture). That is enough for Thanos itself, so direct queries work.
  - The page then uses the address of Thanos for single projects. That one needs the name of a project and answers HTTP 400 without it.
  - With the project `nvidia-gpu-operator`, the queries of all eight charts returned HTTP 200 and data at that address, sent as `ai-admin`. The data and its permission are therefore fine, and what the page sends decides.
  - Once a project is selected, the page lists only dashboards with the label `console.openshift.io/odc-dashboard`. Ours lacked it, so selecting the project hid the dashboard. Git sets the label since commit `3b08914`, and six of the eight charts then showed data for `ai-admin`.
  - **GPU Avg. Temp** and **GPU Power Total** still show `Bad Request`. For panels with a single value, the page sends the project only if the dashboard has a variable named `namespace`, and NVIDIA’s has none. The owner approved the [role](../../cluster-configs/users-and-projects/README.md#architecture) that lets the page ask for all projects. With one GPU, the charts **GPU Temperature** and **GPU Power Usage** show the same values.
- **Upgrade** — Change the Operator, the driver and the RHCOS release only after comparing them with NVIDIA’s supported combinations. Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md).

## Recovery and removal

An interrupted deployment continues with the same command. If the driver fails, read the log of its pod in `nvidia-gpu-operator` and pause the GPU until it is solved. Nothing here stores data. Removal needs owner approval and comes after the models and queues.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23

Platform provides allocatable GPUs. Platform manages model-specific placement under [inference services](../../cluster-configs/hardware-profiles/README.md). [platform-nvidia-gpu-operator ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0002](../../../../docs/decisions/0002-mandatory-gpu-infrastructure.md)

**Target** — [versions.yaml](../../../../versions.yaml) selects 26.7 on `v26.7`. Git pins `gpu-operator-certified.v26.7.3`, with manual approval of each build.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Driver stack | [Enable NVIDIA GPUs](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-header_set_up_hardware_profiles_and_accelerators) | Verify the discovery instance and the NVIDIA `ClusterPolicy`. Check the documented Kernel Module Management prerequisite against the chosen driver stack. | Live, 2026-12-25. The `ClusterPolicy` is ready and the driver and device plugin run on the GPU worker. | Aligned |
| GPU availability | [Accelerator checks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-enabling_accelerators) | Recheck compatibility when the worker OS, driver or Operator changes. | Live, 2026-12-25. The one worker offers one `nvidia.com/gpu`. OpenShift AI collects its metrics. | Aligned |

## Limitations

- **GPU metrics** — This Operator [renamed the metrics](https://docs.nvidia.com/datacenter/cloud-native/gpu-operator/latest/release-notes.html) of its exporter, but OpenShift AI 3.6 still collects nine of them under their older names. [gpu-metrics.yaml](instance/gpu-metrics.yaml) publishes those as well. Compare the list with the exporter’s default at each upgrade, and take the dashboard of the same release. Once OpenShift AI collects the new names, remove the list and use NVIDIA’s dashboard unchanged.
- **GPU-2, approved by the owner on 2026-12-24 in Task 005** — The driver differs from the Operator’s default because of the known issue above. It affects the Foundation profile. The risk is a combination that NVIDIA tests less. Return to the default once NVIDIA fixes it for kernel 6.12.
- See also [GPU-1](../../cluster-configs/gpu-workers/README.md#limitations) about the instance type.
