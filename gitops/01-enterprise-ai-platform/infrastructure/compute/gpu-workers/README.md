# GPU workers

## Product alignment

**OpenShift 5.0** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

GPU capacity is mandatory. AWS is the initial example. Platform manages model hardware profiles under [inference services](../../../inference-services/README.md). [platform-gpu-workers ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0002](../../../../../docs/decisions/0002-mandatory-gpu-infrastructure.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Machine selection | [AWS GPU nodes](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-nvidia_gpu_aws_adding_a_gpu_node) | Use a cluster-specific compute MachineSet as the reference. Check accelerator support, availability zone and cloud quota. | Compare the intended instance type and placement with provisioned machines. | Pending |
| Capacity | [Create a compute MachineSet](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/deploy-shared_machineset_creating_aws) | Keep cluster-specific infrastructure values in the environment configuration. | Compare desired, current, ready and available counts. Confirm worker nodes are Ready before checking the GPU driver. | Pending |
