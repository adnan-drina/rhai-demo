# GPU quotas

Decides which work may use the GPU and how much CPU evaluations may take, so that models and evaluations do not compete.

> **Status, 2026-12-25** — Deployed on the reference cluster. Kueue admitted the first private model to the GPU queue. The refusal of excess work is unproven.

## Architecture

Argo CD owns the Kueue queues in [instance/](instance/).

| Project | Queue | Limit |
| --- | --- | --- |
| `private-models` | `gpu` | 1 GPU, 7 CPU, 56 GiB |
| `model-evaluation` | `default` | 8 CPU, 32 GiB, no GPU |

The GPU flavor adds the node selector and the toleration, so a model names only its queue. The GPU queue is deliberately not called `default`. Kueue would then send every pod in the project there, including helpers that need no GPU.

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

The [shared validation](../../../../deployment/README.md#validate) checks that every queue is active. Prove admission with the first model. Then request a second GPU and confirm that Kueue holds the work back.

## Operations

- **More capacity** — Change the quota together with the limit in [the GPU functions](../../../../deployment/lib/platform/gpu.sh). Both follow the approved number of GPUs.
- **Work waits** — Read the reason with `oc describe workloads.kueue.x-k8s.io -n private-models`.

## Recovery and removal

An interrupted deployment continues with the same command. The queues store no data. Work in a queue stops being admitted when the queue is removed, so removal comes after the models and evaluations and needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../README.md#review-status)

Use the project’s single-owner rule for resource flavors, ClusterQueues and LocalQueues. [platform-gpu-quotas ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

The [readiness gates](../../ARCHITECTURE.md#readiness-gates) require Core integration and NVIDIA capacity before queue configuration. Check that the Kueue admission service is usable before creating queues.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Queue creation | [Self-managed queues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | With GitOps ownership keep `autoCreateQueues` false through Core. This is the 3.6 default. Switching off automatic creation leaves existing queues behind. | Inventory existing queues and owners before reconciliation. | Pending |
| Dashboard | [Dashboard queue creation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Off, because [`disableKueue`](../../components/openshift-ai/README.md#dashboard-features) stays unset. If it is ever turned on, the dashboard puts each new project under Kueue and creates a LocalQueue there. Such a project then offers only hardware profiles with a queue. It would need a CPU queue and profile first, because our queues accept only their own projects. | None while it is off. | Not used |
| Admission | [Workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Match resource flavors to GPU nodes and link each LocalQueue to the intended ClusterQueue. | Check admitted GPU work, queue labels and the expected outcome when quota is exhausted. | Pending |

## Limitations

- The refusal of work beyond the GPU quota is unproven.
- OpenShift AI labels Kueue support for evaluation jobs a Technology Preview.
