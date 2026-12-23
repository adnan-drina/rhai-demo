# GPU quotas

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

Use the project’s single-owner rule for resource flavors, ClusterQueues and LocalQueues. [platform-gpu-quotas ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

[ADR 0014](../../../../docs/decisions/0014-platform-operator-and-readiness-order.md) requires Core integration and NVIDIA capacity before queue configuration. Check that the Kueue admission service is usable before creating queues.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Queue creation | [Self-managed queues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | With GitOps ownership keep `autoCreateQueues` false through Core. This is the 3.6 default. Switching off automatic creation leaves existing queues behind. | Inventory existing queues and owners before reconciliation. | Pending |
| Dashboard | [Dashboard queue creation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Dashboard creation of a LocalQueue is independent of `autoCreateQueues`. Check new project namespaces for collisions. | Prove a newly created project has the intended queue and a single writer. | Pending |
| Admission | [Workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | Match resource flavors to GPU nodes and link each LocalQueue to the intended ClusterQueue. | Check admitted GPU work, queue labels and the expected outcome when quota is exhausted. | Pending |
