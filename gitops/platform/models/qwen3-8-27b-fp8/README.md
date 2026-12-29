# Qwen3.8 27B FP8, candidate

The same model as our [promoted one](../qwen3-8-27b/README.md), quantized to FP8 instead of NVFP4. It exists only to be compared with it. Only evaluators may call it.

> **Status, 2026-12-29** — Prepared in Git, never deployed. The owner approved the comparison on 2026-12-29: one second GPU worker for at most 8 hours or about $27, and evaluators only. Nothing here is measured yet.

## Architecture

Argo CD owns the model and its access in [instance/](instance/).

- **Artifact** — Red Hat’s ModelCar `3.0-1794238006` of November 9, 2026, fixed by its digest. The [support matrix](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) and the Model Catalog of our cluster name this build. A newer one exists, but neither names it. The license is Apache 2.0.
- **Equal conditions** — The resources, vLLM arguments, flow control and route are those of the promoted model. Keep them equal until the comparison is complete.
- **One difference besides the weights** — The NVFP4 artifact asks for an FP8 KV cache, and this one names none. So we expect vLLM to use BF16, which holds half as many tokens in the same memory. We estimate about 12 full requests of 65,536 tokens, more than the benchmarks need. The start of vLLM will show the real number.
- **Own GPU** — The queue `gpu-candidate` has a worker of its own. The candidate can never take the GPU of the promoted model.
- **Access** — [model-reference.yaml](instance/model-reference.yaml) publishes the model through Models-as-a-Service from the start. [restricted-access.yaml](instance/restricted-access.yaml) and [evaluators-subscription.yaml](instance/evaluators-subscription.yaml) admit administrators and the account `model-evaluator`. There is no other way in.
- **Left out** — The annotations of the hardware profile, because that profile names the queue of the promoted model. The tag **Tool calling** follows only after a test has shown it.

## Comparison

**Question** — Is FP8 enough better to replace NVFP4 for coding assistants and interactive demonstrations?

### Criteria

The owner approved these criteria on 2026-12-29, before any measurement. They stay unchanged while the results are reviewed. FP8 replaces NVFP4 only if **all** of them hold:

1. It meets the [promotion criteria](../qwen3-8-27b/README.md#promotion-criteria).
2. The time to the first visible text and the time between tokens are at most 10% longer than with NVFP4.
3. The functional test for streaming and tool calling passes 20 times out of 20.
4. Its quality is better, with 95% intervals that do not overlap.

If the results are similar or inconclusive, NVFP4 stays. A person decides, and only for the exact artifact and configuration that were measured.

### Runs

[EvalHub](../../components/evalhub/README.md) runs the benchmarks and MLflow keeps the results.

| Run | NVFP4 | FP8 |
| --- | --- | --- |
| Speed with 1, 8 and 16 requests at a time | Repeat | Run |
| [Long context](../../components/evalhub/benchmarks/long-context.json) with 1 and [8](../../components/evalhub/benchmarks/long-context-concurrency.json) requests at a time: 16,000 tokens in, of which 12,000 repeat an earlier request, and 512 out | Run | Run |
| Functional test, 20 times | Run | Run |
| MATH-500, 100 problems | Reuse the [result of 2026-12-28](../qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28) | Run |
| LiveCodeBench, 50 problems | Reuse the [result of 2026-12-28](../qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) | Run |
| Cold and warm start, GPU use and memory | Read | Read |

### Rules for a fair reading

- **One model at a time** — In a quiet window that is agreed with the other users of the platform.
- **Prefix cache** — GuideLLM sends the same prompts in every run, because EvalHub sets no other seed. A later run can find them in the cache and look faster. Keep the same order for both models, and read the cache counters of vLLM in Prometheus for each run. Compare only runs with a similar share of hits. Do not restart the promoted model for this without approval.
- **Same prompts for both** — The files of the tokenizer and the chat template are identical in both repositories, checked on 2026-12-29.
- **Five minutes for each answer** — EvalHub [ends an answer](../../components/evalhub/README.md#limitations) after 300 seconds. An answer of 11,000 tokens fits only below about 27 ms for each token. Read the speed with 8 requests first. If FP8 is slower than that, both models need the coding run again, with the same lower limit.
- **Cut answers** — Report them apart from wrong ones. With NVFP4 an estimated 22 of 50 coding problems were cut, so expect the coding comparison to be inconclusive.
- **Small samples** — 100 problems show only a large difference. If FP8 meets the first three criteria, run all 500 for both models.

## Dependencies

[GPU workers](../../cluster-configs/gpu-workers/README.md), [GPU quotas](../../cluster-configs/gpu-quotas/README.md) and the [registry](../../components/model-registry/README.md), each with its settings for candidates, [EvalHub](../../components/evalhub/README.md), and [model publication](../model-publication/README.md), which lets Argo CD create the policies.

## Deploy

The candidate belongs to a stage of its own after all others, `model-candidate`. The normal deployment never includes it. Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan model-candidate
```

```bash
./deployment/deploy.sh apply model-candidate
```

This starts no GPU. The worker for candidates starts with a command of its own, and AWS bills it from then on.

## Verify

```bash
./deployment/deploy.sh validate --component platform-model-qwen3-8-27b-fp8
```

Before the first benchmark, also check in the log of vLLM:

- the kernel for FP8 and the size and type of the KV cache
- that the pod did not restart

## Operations

- **Measure** — Name the model and the runs. The results go to the experiment `qwen3-8-27b-fp8-qualification` in MLflow.

  ```bash
  ./deployment/deploy.sh qualify --model qwen3-8-27b-fp8 latency concurrency throughput
  ```

- **Cost** — The second worker costs about $3.36 an hour, without its disk. Pause it as soon as the runs end. The approved limit is 8 hours in total.
- **First start** — A new machine pulls about 31 GB. The 25 GB of NVFP4 took about 20 minutes. Kueue starts the pod again if everything takes more than 30 minutes, which can happen here.
- **If vLLM crashes while it warms up** — In an earlier project FP8 crashed on this GPU with vLLM 0.24 and `Unknown recipe` from DeepGEMM. The source of 0.31 suggests that this no longer happens. If it does, set `VLLM_USE_DEEP_GEMM=0`, which solved it there, and record it.

## Recovery and removal

The candidate stores nothing, and nothing depends on it. Pausing its GPU stops it, and the promoted model keeps running. After the decision, remove the Application, the model and its three resources of Models-as-a-Service. Keep the registry entry and the MLflow runs as a record. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Reviewed 2026-12-29

[Component ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion)

| Setting | Source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Artifact | [Support matrix](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) | Listed as validated. Needs OpenShift AI 3.5 or later and vLLM 0.24 or later. The cluster runs vLLM 0.31.0. | The cluster pulls the pinned digest, and the registry names it. | Pending |
| Hardware | [Support matrix](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) | **Deviation QWEN-2.** Listed only with two or more A100, H100 or H200, not with one GPU and not with the RTX PRO 6000. | The model starts, answers and passes its functional test. | Deviation |
| Serving, flow control and route | As for the [promoted model](../qwen3-8-27b/README.md#product-alignment), with MAAS-1 | The same configuration. | The functional test through Models-as-a-Service. | Pending |

## Limitations

- **QWEN-2, approved by the owner on 2026-12-29 in Task 008** — One RTX PRO 6000 is not on Red Hat’s list for this artifact.
  - **Why** — It is the GPU of our platform, and only the same GPU makes a fair comparison. An earlier project ran an FP8 version of this model on it, with 28 GiB of weights.
  - **Affects** — Only the stage `model-candidate`. Speed and quality may differ from published figures, and support may ask for a listed configuration.
  - **Way back and end** — Pause the worker and remove the candidate. It ends with the comparison. A promotion would need a new decision.
- **MAAS-1** — The candidate uses the same [own route rules](../qwen3-8-27b/README.md#limitations) as the promoted model, so that uncounted endpoints stay closed. They end together.
- Red Hat’s model card for FP8 names no evaluation scores, so there is no published reference for its quality.
