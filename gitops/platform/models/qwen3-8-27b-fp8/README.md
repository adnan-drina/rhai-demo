# Qwen3.8 27B FP8, candidate

The same model as our [promoted one](../qwen3-8-27b/README.md), quantized to FP8 instead of NVFP4. It exists only to be compared with it. Only evaluators may call it.

> **Status, 2026-12-30** — Not running. The cluster stopped at about 04:03 UTC, and AWS left the GPU machine stopped after the restart. The candidate ran for evaluators only. The [start](#start-2026-12-29), the [access](#access-2026-12-29) and the [effective configuration](#effective-configuration-2026-12-29) are recorded below. The owner approved the comparison on 2026-12-29: one second GPU worker for at most 16 hours or about $54 in total, and evaluators only. That covers steps 1 to 6 of the [plan](#plan). The [results](#results-2026-12-30) are complete except for NVFP4 with MTP and AIME on FP8 with MTP. Nobody has decided on a promotion.

## Architecture

Argo CD owns the model and its access in [instance/](instance/).

- **Artifact** — Red Hat’s ModelCar `3.0-1794238006` of November 9, 2026, fixed by its digest. The [support matrix](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) and the Model Catalog of our cluster name this build. The catalog also has `3.0-1797165330` of December 13, but neither names it yet. The license is Apache 2.0.
- **First start** — The resources, vLLM arguments, flow control and route are those of the promoted model, with one exception. vLLM may tune its FlashInfer kernels here, as it does by default. We turned that off for NVFP4, because tuning its FP4 kernels outlasted the startup probe. FP8 has no such kernels, so we expect it to be short.
- **Later starts** — The settings of the promoted model are a baseline, not a ceiling. The [plan](#plan) changes one at a time.
- **KV cache** — The NVFP4 artifact asks for an FP8 cache, and vLLM uses it, as its log showed on 2026-12-29. This artifact names none, so vLLM uses BF16, which holds about half as many tokens. With MTP and the full context it holds 788,724 tokens, or 3 full requests of 262,144. The promoted model holds 1,721,685 tokens, enough for 6.5 of them.
- **Own GPU** — The queue `gpu-candidate` has a worker of its own. The candidate can never take the GPU of the promoted model.
- **Access** — [model-reference.yaml](instance/model-reference.yaml) publishes the model through Models-as-a-Service from the start. [restricted-access.yaml](instance/restricted-access.yaml) and [evaluators-subscription.yaml](instance/evaluators-subscription.yaml) admit administrators and the account `model-evaluator`. There is no other way in.
- **Left out** — The annotations of the hardware profile, because that profile names the queue of the promoted model. The tag **Tool calling** follows only after a test has shown it.

## Comparison

**Questions** — What is the most that each quantization can do on our GPU? Which one, in which configuration, serves our demonstrations best: coding assistants, OpenShift Lightspeed, conversations in Gen AI Studio, agents with tools, and long contexts?

The owner set this method on 2026-12-29. The settings of the promoted model are the baseline, never the ceiling. First both models run under equal conditions. Then each is optimized on its own, one setting at a time, and the best configurations are compared. A setting stays only if it shows a benefit.

### Decision

**Minimum** — The [promotion criteria](../qwen3-8-27b/README.md#promotion-criteria) of the promoted model, with the same thresholds and the same run. In addition: reliable starts and restarts, no exhausted GPU memory or crash, working streaming and tool calls, a documented way back and the approval of a person.

**Meaningful improvement** — Meeting the minimum does not replace the promoted model. These changes count, measured against its [results of 2026-12-28](../qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28):

| Dimension | Improvement |
| --- | --- |
| Time to the first visible answer | At least 20% shorter |
| Time to finish a task of the coding assistant | At least 20% shorter |
| Sustained throughput | At least 15% higher |
| Cost per completed answer | At least 15% lower |
| Coding quality | At least three more problems solved, and confirmed. Three alone prove nothing. |
| Context | Clearly more that is shown to be usable |
| Operation | Reliable starts with fewer workarounds |

A replacement needs an improvement that is repeatable, matters for our use and costs nothing important elsewhere. **NVFP4 wins a tie**, and it stays if the comparison is inconclusive.

### What we know before the first run

From the model cards, the files of both artifacts, the log of the promoted model on 2026-12-29, the source of vLLM 0.31 and the records of an earlier project.

| Setting | Model card | Promoted model today | Why it differs, and until when |
| --- | --- | --- | --- |
| Context | 262,144 tokens | 262,144, the first start had 65,536 | Step 3 of the plan. It [works](#results-2026-12-30) and costs no speed. |
| Speculative decoding | MTP with 3 tokens, or the draft model DSpark with 7 | MTP with 3 tokens | Step 4 of the plan. It [works](#results-2026-12-30), also with tool calls in our functional test. Red Hat documents speculators only [with EAGLE-3, as a Technology Preview](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/optimize-about_speculators), and its 3.5 guide does not validate MTP with tool calls. |
| Kernel tuning | Not mentioned, on by default in vLLM | Off | It outlasted the startup probe with NVFP4. Ends when a start with tuning fits into it. |
| Reasoning effort | `xhigh` by default | `medium` | Chosen by the owner for shorter answers. A request can choose another. |
| Sampling with thinking | Temperature 1.0, `top_p` 0.95, `top_k` 20 | The same, from the artifact | No difference. The coding benchmark uses temperature 0, so that it stays comparable. |
| Sampling without thinking | 0.7, 0.80, 20, presence penalty 1.5 | Not set | A server has one set of defaults. A client that turns thinking off has to send these values. |
| Earlier thinking | Kept in the conversation | Kept | No difference. |
| KV cache | FP8 in the NVFP4 artifact | FP8, confirmed in the log | No difference. The FP8 artifact names none. |

vLLM decides the rest by default: prefix caching and chunked prefill are on, a batch takes 8,192 tokens, and 0.92 of the GPU memory is used.

**The earlier project** served the same NVFP4 model on the same type of GPU, with OpenShift 4.22, OpenShift AI 3.5 and vLLM 0.24. Its runs of 2026-10-13 were single ones, with prompts of 8,000 tokens.

- **Confirmed** — It had thinking switched off, so its first token was visible text. Ours thinks first, and visible text began after 4.1 to 6.7 seconds. It also used MTP, the full context, batches of 16,384 tokens and at most 16 sequences.
- **Likely, to be tested** — MTP explains its shorter time between tokens: 11 ms against our 20 ms. Its report says eight users, but its numbers fit only one, so we compare it with our run for one user. Its logs show about three tokens for each step. The throughput under load was the same, 303 against 308 tokens a second, so expect MTP to help single users most.
- **Unknown** — Why its NVFP4 started with kernel tuning on. No log of that start remains. Nothing points to the version of OpenShift.
- **FP8 there** — The same quality as NVFP4, but 17% less throughput. Applied to our baseline, that is about 254 tokens a second, just above the minimum of 250.
- **Long prompts there** — Both found one hidden fact in 248,000 tokens. The first token took 53 to 56 seconds, so a long context is usable for agents that reuse their prompt, and slow for a new one.

### Plan

| Step | Change | GPU hours | Status |
| --- | --- | --- | --- |
| 1. Start FP8 | As in Git: the settings of the promoted model, but with kernel tuning as vLLM does it by default. Measure the machine, the image, loading, tuning, memory and the first answer apart from each other. Then two restarts and one pause. | 1.5 | Done. A restart was measured, a pause not. |
| 2. Equal conditions | The [runs](#runs) with both models | 2.5 | Done |
| 3. FP8, native context | `--max-model-len=262144`, tested with about 60,000, 125,000 and 250,000 tokens, then the short runs again | 1 | Done |
| 4. FP8, faster | MTP. Then `--kv-cache-dtype=fp8`, only if the cache limits step 3. The artifact has no scales for it, and vLLM warns of lower accuracy. | 1.5 | MTP done, in Git since 2026-12-30. The FP8 cache was not needed. |
| 5. NVFP4, on the second GPU | A private test copy, so that the promoted model stays as it is. Kernel tuning with less GPU memory, 262,144 tokens, MTP, larger batches. | 4 | **Not done.** The copy was not ready in time. The test and its GPU time are approved, publishing and deploying it are not. |
| 6. Reasoning | `xhigh`, `low` and no thinking against `medium` | 2.5 | Done, mostly with NVFP4 |
| 7. Extended context | YaRN with 524,288, then 1,000,000 tokens | 1 | Not approved, experimental |

Steps 1 to 6 take about 13 hours, or $44 at $3.36 an hour. The rest of the 16 is for repeated runs and failed starts. Measured bottlenecks decide what comes next, so steps can fall away.

- **Kernels** — FP8 has no FP4 kernels to tune, and tuning took 24 milliseconds with the unquantized model in the earlier project. So we expect it to be harmless here.
- **Room for long contexts** — `--max-model-len` only limits a request and does not change the size of the cache. The promoted model holds 1,721,685 tokens, or 6.5 full requests of 262,144. For FP8 without an FP8 cache we estimate 780,000, or about 3.
- **1,000,000 tokens** — They fit once into the cache of NVFP4 and not into the one we expect for FP8. The model card warns that YaRN can worsen short texts. So it could only become a separate configuration, never the general one.
- **DSpark** — [Red Hat’s draft model](https://huggingface.co/RedHatAI/Qwen3.8-27B-speculator.dspark) is 4 GB under Apache 2.0. Its card reports more speed than MTP. It is not in the support matrix and would be a further artifact. The owner has not approved it.

### Runs

[EvalHub](../../components/evalhub/README.md) runs the benchmarks and MLflow keeps the results.

| Run | Tokens in and out | Users | NVFP4 | FP8 |
| --- | --- | --- | --- | --- |
| [Interactive](../../components/evalhub/benchmarks/latency.json) | 2,000 and 256 | 1 | Repeat | Run |
| [Qualification](../../components/evalhub/benchmarks/concurrency.json) | 2,000 and 256 | 8 | Repeat | Run |
| [Coding assistant](../../components/evalhub/benchmarks/coding-assistant.json) | 16,000 and 1,024 | 1 | Run | Run |
| [Long context](../../components/evalhub/benchmarks/long-context.json) | 32,000 and 1,024 | 1 | Run | Run |
| [Long context, shared](../../components/evalhub/benchmarks/long-context-concurrency.json), diagnostic | 32,000 and 1,024 | 4 | Run | Run |
| [Throughput](../../components/evalhub/benchmarks/throughput.json), diagnostic | 2,000 and 256 | 16 | Repeat | Run |
| [LiveCodeBench](../../components/evalhub/benchmarks/coding.json) | The same 50 problems | 8 | [Reuse](../qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) | Run |
| [MATH-500](../../components/evalhub/benchmarks/math500.json) | The same 100 problems | 8 | [Reuse](../qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28) | Run |
| Streaming and tool calls, functional test | — | 1 | Run | Run |
| One coding task in Coolstore, judged by a person | — | 1 | With AI Development | With AI Development |

**Facts in long prompts** — No tool that we use tests this, and the owner excluded new ones. So send a few requests by hand: one fact at the beginning, in the middle and at the end of a prompt for each length, with 8,000 tokens left for thinking and the answer. Record the answer, the tokens and the times here.

### Results, 2026-12-30

Measured on 2026-12-29 and 2026-12-30, all through Models-as-a-Service. MLflow keeps the runs in `qwen3-8-27b-qualification` and `qwen3-8-27b-fp8-qualification`.

**The short answer** — MTP makes the candidate much faster than the promoted model as it runs today. Under equal conditions NVFP4 was the faster one. It has not run with MTP, so these results do not show which quantization is better at its best. Quality is a tie.

**Speed**

| Run | NVFP4, promoted | FP8, equal conditions | FP8, full context | FP8, full context and MTP |
| --- | --- | --- | --- | --- |
| 1 user, 2,000 and 256 | 49 and 50 tokens/s | 45 | 45 | **81 and 79** |
| 8 users, 2,000 and 256 | 308 and 309 | 268 | 268 | **430 and 424** |
| 16 users, 2,000 and 256 | 507 | 403 | — | **612** |
| Coding assistant, 16,000 and 1,024 | 48 | 44 | 43 | **66 and 67** |
| 32,000 and 1,024, 1 user | 43 | 39 | 39 | **48** |
| 32,000 and 1,024, 4 users | 114 | 97 | 96 | **136** |
| Coding assistant, first visible text | 6.2 s | 6.3 s | 6.6 s | **4.3 s** |
| Coding assistant, whole answer, P95 | 21.9 s | 24.1 s | 24.9 s | **17.3 and 16.4 s** |

- **How MTP behaved** — vLLM accepted 58% of the guessed tokens, about 2.7 tokens for each step. GuideLLM sends synthetic text, so real text can gain more or less.
- **16 users** — FP8 without MTP ran before the gateway got four pods, and 25 of 128 requests failed. Do not compare that value closely.
- **Failed requests with MTP** — 7 of 453 in the first three short runs, none of 348 in the repeat. Five were the [limit of the gateway](../../components/redhat-connectivity-link/README.md#limitations), while other tests ran. Two were `Internal Server Error` from behind the gateway, and the log of vLLM shows nothing. The same answer appeared once on each model before MTP. The cause is unknown.

**Quality**, at `medium` unless named, and with at most 60,000 tokens for an answer. These are [direct runs](../../components/evalhub/README.md#limitations), not through EvalHub. FP8 already had its full context of 262,144 tokens here and NVFP4 had 65,536. The limit for an answer was the same.

| Test | NVFP4 | FP8 | FP8 with MTP |
| --- | --- | --- | --- |
| LiveCodeBench v6, 50 problems, as shipped | 30 | 30 | — |
| The same answers with the [repaired checker](../../components/evalhub/README.md#limitations) | 41 | 42 | — |
| BigCodeBench, sample of 100, two seeds | 68 and 70 | 68 and 66 | 68 |
| MATH-500, 100 problems, as shipped and [rescored](../../components/evalhub/README.md#limitations) | 86 and 98 | 86 and 98 | — |
| AIME 2025, 30 problems, two seeds | 26 and 25 | 28 and 28 | Lost, the cluster stopped answering |
| AIME 2025 at `xhigh` | 29 | 28 | — |

- **A tie** — FP8 leads AIME at `medium` by 5 of 60 and does not lead at `xhigh`. That can be chance.
- **Cut answers** — LiveCodeBench cut 4 answers of NVFP4 and 5 of FP8. They count as unsolved. NVFP4 also gave two empty answers without reaching the limit. Asked again, it solved both.

**Reasoning effort**, NVFP4

| Effort | BigCodeBench, two seeds | Tokens, first seed | LiveCodeBench, repaired | AIME 2025 |
| --- | --- | --- | --- | --- |
| Off, with the [sampling of the model card](#what-we-know-before-the-first-run) | 61 and 62 | 49,000 | — | — |
| `low` | 69 and 65 | 147,000 | 43 of 50 | — |
| `medium` | 68 and 70 | 154,000 | 41 of 50 | 26 and 25 |
| `xhigh` | 67, two answers unfinished after an hour | 928,000 | — | 29 |

- **Reading** — `medium` stays a good default, and `low` is close to it. Turning reasoning off solves about 7 fewer of 100 and uses a third of the tokens. `xhigh` helps with hard mathematics, not with everyday code.

**Context** — FP8 found one hidden fact at the beginning, in the middle and at the end of prompts with 131,856 and 251,055 tokens. The answers took about 27 and 68 seconds. This was before MTP. The promoted model runs with 65,536 tokens, and more was not tested on it.

**Against the [minimum](#decision)**, FP8 with MTP and eight users

| Criterion | Threshold | Result |
| --- | --- | --- |
| LiveCodeBench v6 | At least 40% | 60% as shipped, without MTP |
| Successful requests | At least 99% | 99.3% and 100% |
| Generated tokens per second | At least 250 | 430 and 424 |
| Request latency at P95 | At most 8 s | 5.4 s |
| Time to first token at P95 | At most 3 s | 0.7 s |
| Time between tokens at P95 | At most 30 ms | **120 ms, not met** |
| GPU cost per million generated tokens | At most $4.00 | $2.17 and $2.20 |

- **Time between tokens** — With MTP, vLLM sends several tokens at once, and this value measures the gap between two such groups. The criterion was written without speculation. Only the owner can change it.

**Against the [meaningful improvements](#decision)**, compared with NVFP4 as it runs today

| Dimension | FP8 with MTP | Met |
| --- | --- | --- |
| First visible text, coding assistant | 31% shorter | Yes |
| Whole answer, coding assistant, P95 | 21% and 25% shorter | Yes |
| Throughput, eight users | 37% to 39% higher | Yes |
| Cost per answer of equal length | 27% to 28% lower | Yes |
| Coding quality | One more problem in LiveCodeBench, four fewer of 200 in BigCodeBench | No |
| Context | 262,144 instead of 65,536 tokens, facts found at about 251,000 | Yes, but not tried with NVFP4 |

The gains in speed and cost come from MTP and the longer context from a setting. Neither comes from FP8.

**Recommendation** — Do not promote FP8 now, and keep the promoted NVFP4 as it is. First test NVFP4 with MTP and the full context. If it gains as FP8 did, it wins without another artifact. [Kilo Code, Lightspeed and the budgets](#limitations) would then need changes by their owners.

### Start, 2026-12-29

The first start was stopped after 16 minutes, because [the promoted model answered 503](#limitations) in that time. The second one, with route rules of its own, succeeded without a workaround and with 0 restarts.

| Phase, second start | Took |
| --- | --- |
| Machine ordered until its node was ready | 6 min 8 s |
| Node ready until its GPU was offered and Kueue admitted the pod | 3 min 17 s |
| Image of the model, downloaded and checked | 6 min 40 s |
| Image of vLLM, until the container ran | 4 min 4 s |
| vLLM until ready | 7 min 47 s |
| of which loading the weights | 3 min 40 s |
| of which compilation | 47 s |
| of which kernel tuning | 30 s |

From its admission the pod needed 18 min 31 s of the 30 minutes that Kueue allows. A restart on the same machine took 4 min 27 s with the full context, and 6 min 32 s with MTP.

### Access, 2026-12-29

| Caller | FP8 | Shown by |
| --- | --- | --- |
| Account `model-evaluator` with its FP8 subscription | 200 with an answer, on both addresses | Requests at 16:33 UTC |
| `ai-developer` with the personal key of its coding workspace | 403 without an answer, on both addresses. Its list names only `qwen3-8-27b`. | Two requests by AI Development at 16:33:57 UTC, approved by the owner |
| Account `model-checks` with its own subscription for Qwen | 403 without an answer, on both addresses. Its list of models has no FP8, and it gets no key for the subscription of the evaluators (400). The same key works with `qwen3-8-27b`. | Requests at 16:33 UTC |

### Effective configuration, 2026-12-29

From the logs of both vLLM processes, both `0.31.0+rhaiv.9.cuda` on one RTX PRO 6000. Compared line by line, the two engines differ only in what this table shows.

| | NVFP4 | FP8 | Origin |
| --- | --- | --- | --- |
| Weights in GPU memory | 22.49 GiB | 28.51 GiB | Quantization |
| Kernels | CUTLASS for its FP8 layers, FlashInfer with CUTLASS for its FP4 layers | CUTLASS for FP8. vLLM switches DeepGEMM off by itself, because it costs accuracy with this model on this GPU. | Quantization |
| Fusion of normalization and activation | Off | On | Default for each format |
| KV cache | FP8 | BF16 | Default of each build, can be changed |
| Size of the KV cache | 60.35 GiB, 1,721,685 tokens | 54.86 GiB, 834,491 tokens | Weights and precision |
| Full requests of 65,536 tokens at once | 26 | 12 | Weights and precision |
| FlashInfer tuning | Off | On, but it stored 0 settings | Setting without an effect on FP8 |
| GPU memory, batch, sequences | 0.92, 8,192, 1,024 | The same | Defaults |
| Prefix cache, chunked prefill, CUDA graphs | On | The same | Defaults |
| Speculative decoding | Off | Off | Default |

- **Reading** — At equal conditions, differences in speed and quality come from the quantization, with one exception: the precision of the KV cache is a choice. Step 4 of the plan tests it.
- **Earlier workaround** — `VLLM_USE_DEEP_GEMM=0`, which the earlier project needed, is no longer necessary.
- **Tokenizer** — One rule for splitting text differs in the files of the two images. It has no effect at runtime: both models counted the same tokens for English (12,461), shell code (16,511), mixed European and Asian text (890) and Hindi with Thai (2,010). So GuideLLM may count with the NVFP4 tokenizer for both.

### Rules for a fair reading

- **One model at a time** — In quiet windows that are agreed with the other users. Alternate the order, repeat short or unclear runs, and report how much they vary.
- **Warm up both models the same way** — GuideLLM sends the same prompts in every run, because EvalHub sets no other seed. So a repeated run with long prompts reads them from the cache and says nothing about a new prompt. Compare runs only with a similar share of cache hits in the counters of vLLM. Do not restart the promoted model for this.
- **Visible and finished answers** — Thinking alone is no answer. GuideLLM counts only visible text, so its first token is the first visible one. But it makes every answer use its whole budget, so no answer there ever finishes. Take the time to a finished answer from vLLM during LiveCodeBench and MATH-500, and from the coding task.
- **Small runs** — A run with one user has about 10 long requests. Its P95 is close to its slowest one.
- **Cut answers** — They follow [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion): inconclusive for the capability, valid for the performance within our limits. Never calculate a score from finished answers alone. With NVFP4 an estimated 22 of 50 coding problems were cut, so expect the coding comparison to be inconclusive.
- **Five minutes for each answer** — EvalHub [ends an answer](../../components/evalhub/README.md#limitations) after 300 seconds, and we found no supported way to change that. An answer of 11,000 tokens fits only below about 27 ms for each token. Read the speed with 8 users first. If FP8 is slower, both models need the coding run again with the same lower limit.
- **Limits on long prompts** — The evaluators may use 1,000,000 tokens a minute. Send prompts of 250,000 tokens one after the other, and discard a run with answers of 429. No prompt above 50,000 tokens has passed our gateway yet, so try one of each size first.
- **Failures outside the model** — They make the run invalid. Keep the original results in MLflow.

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

- the kernels, the size and type of the KV cache, and the maximum number of full requests
- whether vLLM tuned its kernels, and how long that and the whole start took
- that the pod did not restart

## Operations

- **Measure** — Name the model and the runs. The results go to the experiment `qwen3-8-27b-fp8-qualification` in MLflow.

  ```bash
  ./deployment/deploy.sh qualify --model qwen3-8-27b-fp8 latency concurrency coding-assistant long-context
  ```

- **Cost** — The second worker costs about $3.36 an hour, without its disk. Pause it as soon as the runs end. The approved limit is 16 hours in total, for both models on this worker. The [plan](#plan) estimates each step.
- **First start** — A new machine pulls about 31 GB. The 25 GB of NVFP4 took about 20 minutes. Kueue starts the pod again if everything takes more than 30 minutes, which can happen here.
- **If tuning outlasts the startup probe of 10 minutes** — The pod restarts and begins again, because vLLM saves the result only at the end. Find the cause in its log first. The way back is `--no-enable-flashinfer-autotune`. Do not extend the probe.
- **Change a setting** — Commit it, so that MLflow shows the serving revision of each run. Reverting the commit is the way back.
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
| Serving, flow control and route | As for the [promoted model](../qwen3-8-27b/README.md#product-alignment), with MAAS-1 | The same configuration, but with the default tuning of the kernels. | The functional test through Models-as-a-Service. | Pending |

## Limitations

- **QWEN-2, approved by the owner on 2026-12-29 in Task 008** — One RTX PRO 6000 is not on Red Hat’s list for this artifact.
  - **Why** — It is the GPU of our platform, and only the same GPU makes a fair comparison. An earlier project ran an FP8 version of this model on it, with 28 GiB of weights.
  - **Affects** — Only the stage `model-candidate`. Speed and quality may differ from published figures, and support may ask for a listed configuration.
  - **Way back and end** — Pause the worker and remove the candidate. It ends with the comparison. A promotion would need a new decision.
- **Names of the route rules** — Two models with a scheduler on one gateway must not share the name of a rule.
  - **Why** — Istio 1.30.5, which OpenShift 5.0.6 installs, [keeps the scheduler per rule name](https://github.com/istio/istio/blob/1.30.5/pilot/pkg/config/kube/gateway/route_collections.go), and the last model wins. Both of ours used the same names. From 15:18:37 to about 15:34:50 UTC on 2026-12-29 the scheduler of FP8 got the requests for the promoted model, held them for 60 seconds and dropped them.
  - **What we do** — The chat rules of the candidate have names of their own. The promoted model stays as it is. Proven live on 2026-12-29: from 16:13:51 UTC all chat routes on both gateway pods named the scheduler of their own model, and Qwen answered. After each restart of the candidate, check the routes and send Qwen a request.
  - **End** — [Istio 1.30.6](https://github.com/istio/istio/blob/1.30.6/pilot/pkg/config/kube/gateway/route_collections.go) keeps them apart. The names may stay.
- **MAAS-1** — The candidate uses the same [own route rules](../qwen3-8-27b/README.md#limitations) as the promoted model, so that uncounted endpoints stay closed. They end together.
- **Other settings that would have to follow** — If a longer context wins, its consumers need changes by their owners: the context of [Kilo Code](../../../solutions/ai-appdev/components/kilo-code/README.md) and [OpenShift Lightspeed](../../../solutions/ai-ops/components/openshift-lightspeed/README.md), both 65,536 today, and the [budgets](../model-publication/README.md) of 200,000 tokens a minute, which a single full request would exceed. Speculation or another reasoning effort needs a new test of tool calls by both.
- Red Hat’s model card for FP8 names no evaluation scores, so there is no published reference for its quality.
