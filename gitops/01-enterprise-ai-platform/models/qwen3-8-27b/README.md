# Qwen3.8 27B

Our first private model. It runs on our own GPU, and prompts never leave the cluster. Until Models-as-a-Service is ready, only administrators and automated checks may use it.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[Argo CD](application.yaml) owns the model and its access in [manifests/](manifests/).

- **Artifact** — Red Hat’s ModelCar of December 8, 2026, quantized to NVFP4, fixed by its image digest. The same digest is registered in [`demo-registry`](../../model-services/model-registry/README.md).
- **Serving** — `LLMInferenceService` with OpenShift AI’s own vLLM image, command and probes. We set only the context length, the reasoning and tool parsers and the resources.
- **Admission** — Through the [GPU queue](../../infrastructure/compute/gpu-quotas/README.md). Without a GPU the model waits.
- **Access** — The internal gateway asks OpenShift whether the caller may read this one resource. [access-role.yaml](manifests/access-role.yaml) grants that to administrators and to the service account `model-checks`. There is no public address.

[configure.sh](configure.sh) links the model to its registered version, so the dashboard shows both together. The registry assigns those numbers, so they are not in Git. The script stops if the deployed artifact is not registered.

**Next step** — In Task 006 the model moves to the gateway of Models-as-a-Service by changing one reference in [model.yaml](manifests/model.yaml). The deployment stays the same.

## Dependencies

[Inference services](../../inference-services/README.md) and the [registry](../../model-services/model-registry/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-model-qwen3-8-27b --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-model-qwen3-8-27b
```

This registers the model but starts no GPU. Resume [GPU capacity](../../infrastructure/compute/gpu-workers/README.md#operations) after its cost is approved.

## Verify

```bash
./deployment/scripts/validate.sh --component platform-model-qwen3-8-27b
```

[validate.sh](validate.sh) checks the artifact, whether the registry link names the entry with that artifact, the gateway, who has access, the admission and the health of the model. Paused capacity is reported as pending. Once the model runs, the functional test proves that callers without permission are refused and that the model answers.

```bash
./gitops/01-enterprise-ai-platform/models/qwen3-8-27b/tests/functional.sh
```

## Operations

- **Pause and resume** — Use [gpu.sh](../../../../deployment/scripts/gpu.sh). It stops the model before it removes the machine.
- **Start** — Allow up to 30 minutes on a new machine, which first pulls about 25 GB.
- **Change the artifact** — Register a new version first, then change the digest here. Never replace the model silently.

## Recovery and removal

An interrupted deployment continues with the same command. The model stores nothing, so a rebuild needs only Git, the registry and access to `registry.redhat.io`. To go back, restore the earlier digest in Git.

Removal needs owner approval. Delete the Application and the model, then keep the registry entry as a record.

## Product alignment

**OpenShift AI 3.6** · Reviewed 2026-12-24 · [Release and evidence status](../../README.md#review-status)

[platform-model-qwen3-8-27b ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Artifact | [Red Hat catalog](https://catalog.redhat.com/) | `rhai/modelcar-redhatai-qwen3-8-27b-nvfp4`, published 2026-12-08 under Apache 2.0. Needs OpenShift AI 3.5 or later and vLLM 0.24 or later. | Find it in the Model Catalog and pull it. | Pending |
| Hardware | Red Hat’s model card | **Deviation QWEN-1.** Validated on A100, H100, H200 and MI300X, not on the RTX PRO 6000. | Run the model and the functional test. | Deviation |
| Serving | [Distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) | The supported runtime without a custom image. | Compare the logged vLLM version with the minimum. | Pending |

## Limitations

- **QWEN-1, approved by the owner on 2026-12-24 in Task 005** — The GPU is not on Red Hat’s validated list for this model. It affects the Foundation profile. Speed and quality may differ, and support may ask for a validated GPU. Task 006 measures both. Review it when the model card adds this GPU, or if the model fails.
- The context is limited to 65,536 tokens, a cautious start. The model supports more. Task 006 measures what this GPU can serve.
- The cache and memory settings from the earlier project were left out. Each one returns only if a measurement shows a need.
- Registry labels link the model for people. OpenShift AI does not yet enforce the link for llm-d.
