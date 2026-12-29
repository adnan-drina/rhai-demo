# GPU quotas

Decides which work may use the GPU and how much CPU evaluations may take, so that models and evaluations do not compete.

> **Status, 2026-12-25** — Deployed on the reference cluster. Kueue admitted the first private model to the GPU queue.

## Architecture

Argo CD owns the Kueue queues in [instance/](instance/).

| Project | Queue | Limit |
| --- | --- | --- |
| `private-models` | `gpu` | 1 GPU, 7 CPU, 56 GiB |
| `model-evaluation` | `default` | 8 CPU, 32 GiB, no GPU |
| `private-models`, only in the stage [prepare-candidate](../../../../deployment/README.md#compare-a-candidate) | [`gpu-candidate`](overlays/candidate/candidate-queue.yaml) | 1 GPU, 7 CPU, 56 GiB on the second worker |

The GPU flavor adds the node selector and the toleration, so a model names only its queue. The GPU queue is deliberately not called `default`. Kueue would then send every pod in the project there, including helpers that need no GPU.

### GPU showback

Showback tells how much of the GPU each project held and how much of that it used. [Red Hat’s approach](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) is a Technology Preview: Kueue measures the allocation, and the DCGM exporter of NVIDIA the utilization. Both already arrive in the metrics of the cluster, so this adds no component and no collector.

- **In the dashboard** — **Observe & monitor → Infrastructure → Cluster queue utilization** shows the quota and its use now. `ai-admin` may read the queues. The page has not been opened yet.
- **Over time** — Run these queries in the OpenShift console under **Observe → Metrics** as a cluster administrator. They cover the seven days that the cluster [keeps](../monitoring/README.md#architecture).

| Question | Query | Result on 2026-12-26 |
| --- | --- | --- |
| How many GPU hours were allocated? | `sum by (cluster_queue) (sum_over_time(kueue_cluster_queue_resource_usage{resource="nvidia.com/gpu", replica_role="leader"}[7d:1m])) / 60` | 10.4 for `nvidia-rtxpro6000` |
| How busy was the GPU, in percent? | `sum by (exported_namespace) (sum_over_time(DCGM_FI_DEV_GPU_UTIL{exported_namespace!=""}[7d])) / sum by (exported_namespace) (count_over_time(DCGM_FI_DEV_GPU_UTIL{exported_namespace!=""}[7d]))` | 10 for `private-models` |
| How much of its memory was used at most, in GiB? | `max by (exported_namespace) (max_over_time(DCGM_FI_DEV_FB_USED{exported_namespace!=""}[7d])) / 1024` | 94 for `private-models` |

**Reading it** — The project held the GPU for 10.4 hours and kept it busy for a tenth of that. The samples of DCGM gave the same 10.4 hours. Hours times the [price of the machine](../gpu-workers/README.md#operations) estimate the cost. The time in which the machine starts or waits without a model is missing, and the numbers are not for billing.

**Why no tenant labels** — [Red Hat’s example](https://access.redhat.com/articles/7150978) adds `customLabels` to the `Kueue` resource, so that metrics carry the name of a team. Here each queue serves exactly one project, so its name already says who used the GPU. The example is also written for partitions of a GPU through DRA, which we do not use. The labels become necessary once several teams share a queue. OpenShift AI created the `Kueue` resource, so changing it from Git then needs approval.

**Usage of the model** — Kueue knows only the project that runs a model. Which team used its tokens is the subject of the [usage dashboards](../../components/openshift-ai/README.md#usage-dashboards).

## Dependencies

[OpenShift AI Core](../../components/openshift-ai/README.md) creates the Kueue instance, [platform access](../users-and-projects/README.md) the projects and the [NVIDIA GPU Operator](../../components/gpu-operator-certified/README.md) the GPU resource.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan platform-services
```

```bash
./deployment/deploy.sh apply platform-services
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-gpu-quotas
```

The [shared validation](../../../../deployment/README.md#validate) checks that every queue is active. Kueue itself reports that, so its instance and webhook need no check of their own. The resource flavors report nothing, but a queue without its flavor is not active. The [first model](../../models/qwen3-8-27b/README.md) shows admission: its validation requires that the GPU queue has admitted it.

**Optional exercise** — Request a second GPU and watch Kueue hold the work back. Nothing depends on it.

## Operations

- **A candidate** — It has a queue, a flavor and a worker of its own instead of a larger shared quota. With a shared one, a waiting candidate could take the only GPU while the promoted model restarts.
- **More capacity** — Change the quota together with the limit in [the GPU functions](../../../../deployment/lib/platform/gpu.sh). Both follow the approved number of GPUs.
- **Work waits** — Read the reason with `oc describe workloads.kueue.x-k8s.io -n private-models`.

## Recovery and removal

An interrupted deployment continues with the same command. The queues store no data. Work in a queue stops being admitted when the queue is removed, so removal comes after the models and evaluations and needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23

Use the project’s single-owner rule for resource flavors, ClusterQueues and LocalQueues. [platform-gpu-quotas ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

The [second readiness gate](../../ARCHITECTURE.md#readiness-gates) asks for active queues. No separate check comes before them. While Kueue does not answer, the cluster refuses them, and Argo CD tries again.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Queue creation | [Self-managed queues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | With GitOps ownership keep `autoCreateQueues` false through Core. This is the 3.6 default. Switching off automatic creation leaves existing queues behind. | Inventory existing queues and owners before reconciliation. | Pending |
| Dashboard | [Dashboard queue creation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Off, because [`disableKueue`](../../components/openshift-ai/README.md#dashboard-features) stays unset. If it is ever turned on, the dashboard puts each new project under Kueue and creates a LocalQueue there. Such a project then offers only hardware profiles with a queue. It would need a CPU queue and profile first, because our queues accept only their own projects. | None while it is off. | Not used |
| Showback | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) and [example](https://access.redhat.com/articles/7150978) | Native metrics of Kueue and DCGM, without the tenant labels of the example | Live, 2026-12-26. The [queries](#gpu-showback) returned the use of the previous day. Open the dashboard page as `ai-admin`. | Pending in the browser |
| Admission | [Workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Match resource flavors to GPU nodes and link each LocalQueue to the intended ClusterQueue. | Live, 2026-12-25. Kueue admitted the first model to the GPU queue. | Aligned |

## Limitations

- Nobody has tried work beyond the GPU quota. That is an [optional exercise](#verify).
- OpenShift AI labels Kueue support for evaluation jobs a Technology Preview.
