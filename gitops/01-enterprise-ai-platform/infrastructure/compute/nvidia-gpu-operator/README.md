# NVIDIA GPU Operator

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

Platform provides allocatable GPUs. Platform manages model-specific placement under [inference services](../../../inference-services/README.md). [platform-nvidia-gpu-operator ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0002](../../../../../docs/decisions/0002-mandatory-gpu-infrastructure.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Driver stack | [Enable NVIDIA GPUs](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-header_set_up_hardware_profiles_and_accelerators) | Verify the discovery instance and the NVIDIA `ClusterPolicy`. Check the documented Kernel Module Management prerequisite against the chosen driver stack. | Verify the policy, drivers and device plugin on each intended GPU node. | Pending |
| GPU availability | [Accelerator checks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-enabling_accelerators) | Recheck compatibility when the worker OS, driver or Operator changes. | Compare GPU capacity and allocatable `nvidia.com/gpu` with the worker inventory. Check telemetry separately. | Pending |
