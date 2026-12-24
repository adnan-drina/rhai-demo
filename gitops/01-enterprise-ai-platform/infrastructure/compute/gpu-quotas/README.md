# GPU quotas

Decides which work may use the GPU and how much CPU evaluations may take, so that models and evaluations do not compete.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[Argo CD](application.yaml) owns the Kueue queues in [manifests/](manifests/).

| Project | Queue | Limit |
| --- | --- | --- |
| `private-models` | `gpu` | 1 GPU, 7 CPU, 56 GiB |
| `model-evaluation` | `default` | 8 CPU, 32 GiB, no GPU |

The GPU flavor adds the node selector and the toleration, so a model names only its queue. The GPU queue is deliberately not called `default`. Kueue would then send every pod in the project there, including helpers that need no GPU.

## Dependencies

[OpenShift AI Core](../../openshift-ai/core/README.md) creates the Kueue instance, [platform access](../../identity/access/README.md) the projects and the [NVIDIA GPU Operator](../nvidia-gpu-operator/README.md) the GPU resource.

## Deploy

Review the plan, then deploy. [Deployment](../../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-gpu-quotas --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-gpu-quotas
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-gpu-quotas
```

[validate.sh](validate.sh) checks that every queue is active and shows how much of the GPU quota is reserved. Prove admission with the first model. Then request a second GPU and confirm that Kueue holds the work back.

## Operations

- **More capacity** — Change the quota together with the limit in [gpu.sh](../../../../../deployment/scripts/gpu.sh). Both follow the approved number of GPUs.
- **Work waits** — Read the reason with `oc describe workloads.kueue.x-k8s.io -n private-models`.

## Recovery and removal

An interrupted deployment continues with the same command. The queues store no data. Work in a queue stops being admitted when the queue is removed, so removal comes after the models and evaluations and needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

Use the project’s single-owner rule for resource flavors, ClusterQueues and LocalQueues. [platform-gpu-quotas ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

[ADR 0013](../../../../../docs/decisions/0013-protected-platform-architecture.md) requires Core integration and NVIDIA capacity before queue configuration. Check that the Kueue admission service is usable before creating queues.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Queue creation | [Self-managed queues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | With GitOps ownership keep `autoCreateQueues` false through Core. This is the 3.6 default. Switching off automatic creation leaves existing queues behind. | Inventory existing queues and owners before reconciliation. | Pending |
| Dashboard | [Dashboard queue creation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Dashboard creation of a LocalQueue is independent of `autoCreateQueues`. Check new project namespaces for collisions. | Prove a newly created project has the intended queue and a single writer. | Pending |
| Admission | [Workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Match resource flavors to GPU nodes and link each LocalQueue to the intended ClusterQueue. | Check admitted GPU work, queue labels and the expected outcome when quota is exhausted. | Pending |

## Limitations

- Admission and the refusal of excess work need a running GPU and are unproven.
- OpenShift AI labels Kueue support for evaluation jobs a Technology Preview.
