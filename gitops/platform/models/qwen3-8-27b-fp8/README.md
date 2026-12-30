# Qwen3.8 27B FP8, candidate

The same model as our [promoted one](../qwen3-8-27b/README.md), quantized to FP8 instead of NVFP4. It exists only to be compared with it.

> **Status, 2026-12-30** — Compared and not promoted. It ran only on a cluster that is gone, and no normal deployment includes it. Only evaluators could call it. The comparison ran on 2026-12-29 and 2026-12-30, and the [results](#results-2026-12-30) name what was not measured. The owner [decided](#decision-2026-12-30) on 2026-12-30 to keep the promoted model and not to promote this one.

## Architecture

Argo CD owns the model and its access in [instance/](instance/).

- **Artifact** — Red Hat’s ModelCar `3.0-1794238006` of November 9, 2026, fixed by its digest. The [support matrix](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) and the Model Catalog of our cluster name this build. The catalog also has `3.0-1797165330` of December 13, but neither names it yet. The license is Apache 2.0.
- **First start** — The resources, vLLM arguments, flow control and route are those of the promoted model, with one exception. vLLM may tune its FlashInfer kernels here, as it does by default. We turned that off for NVFP4, because tuning its FP4 kernels outlasted the startup probe. FP8 has no such kernels, and tuning took [30 seconds](#start-2026-12-29).
- **Later starts** — The settings of the promoted model are a baseline, not a ceiling. We changed one at a time: first the full context of 262,144 tokens, then MTP.
- **KV cache** — The NVFP4 artifact asks for an FP8 cache, and vLLM uses it, as its log showed on 2026-12-29. This artifact names none, so vLLM uses BF16, which holds about half as many tokens. With MTP and the full context it holds 788,724 tokens, or 3 full requests of 262,144. The promoted model holds 1,721,685 tokens, enough for 6.5 of them.
- **Own GPU** — The queue `gpu-candidate` has a worker of its own. The candidate can never take the GPU of the promoted model.
- **Access** — [model-reference.yaml](instance/model-reference.yaml) publishes the model through Models-as-a-Service from the start. [restricted-access.yaml](instance/restricted-access.yaml) and [evaluators-subscription.yaml](instance/evaluators-subscription.yaml) admit administrators and the account `model-evaluator`. There is no other way in.
- **Left out** — The annotations of the hardware profile, because that profile names the queue of the promoted model. Also the tag **Tool calling**. The functional test passed, but MTP is [not validated with tools](#limitations).

## Comparison

**Questions** — What is the most that each quantization can do on our GPU? Which one, in which configuration, serves our demonstrations best: coding assistants, OpenShift Lightspeed, conversations in Gen AI Studio, agents with tools, and long contexts?

The owner set this method on 2026-12-29. The settings of the promoted model are the baseline, never the ceiling. First both models ran under equal conditions. Then settings changed one at a time, on the candidate only. NVFP4 was not optimized, because the owner [skipped that test](#what-was-not-measured).

### Rules for the decision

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

### Settings

| Setting | Model card | Promoted model | This candidate |
| --- | --- | --- | --- |
| Context | 262,144 tokens | 65,536 | First 65,536, then 262,144 |
| Speculative decoding | MTP with 3 tokens, or the draft model DSpark with 7 | Off | First off, then MTP with 3 tokens as an [experiment](#limitations) |
| Kernel tuning | Not mentioned, on by default in vLLM | Off, because it outlasted the startup probe with NVFP4 | On |
| Reasoning effort | `xhigh` by default | `medium`, chosen by the owner for shorter answers | The same. A request can choose another. |
| Sampling with thinking | Temperature 1.0, `top_p` 0.95, `top_k` 20 | The same, from the artifact | The same |
| Sampling without thinking | 0.7, 0.80, 20, presence penalty 1.5 | Not set. A client that turns thinking off has to send these values. | The same |
| KV cache | FP8 in the NVFP4 artifact, none named for FP8 | FP8, confirmed in the log | BF16 |

vLLM decides the rest by default: prefix caching and chunked prefill are on, a batch takes 8,192 tokens, and 0.92 of the GPU memory is used.

### Results, 2026-12-30

Measured on 2026-12-29 and 2026-12-30, all through Models-as-a-Service. The runs were in the MLflow experiments `qwen3-8-27b-qualification` and `qwen3-8-27b-fp8-qualification` of that cluster. See [what remains](#where-the-evidence-is).

**The short answer** — NVFP4 stays as it is, and FP8 is not promoted. Under equal conditions NVFP4 was 15% faster with eight users, and no meaningful quality difference has been demonstrated. MTP made FP8 much faster than NVFP4 without it. But Red Hat advises against MTP [where tools are needed](#limitations), and NVFP4 has not run with it. So the results do not show which quantization is better at its best.

**Four configurations** — Every result belongs to one of them only. A gap is not filled from another.

| | NVFP4, promoted | FP8, equal | FP8, full context | FP8 with MTP |
| --- | --- | --- | --- | --- |
| Context in tokens | 65,536 | 65,536 | 262,144 | 262,144 |
| MTP | Off | Off | Off | 3 tokens |
| Speed | Measured | Measured | Measured | Measured |
| LiveCodeBench v6 | Measured | — | Measured | **Not measured** |
| BigCodeBench | Two seeds | — | Two seeds | Two seeds |
| MATH-500 and AIME 2025 | Measured | — | Measured | **Not measured** |
| Facts in long prompts | Not measured | — | Up to 251,055 tokens | Up to 251,049 tokens |
| Streamed tool calls: valid structure | 20 of 20 requests | — | — | 20 of 20 requests |
| Streamed tool calls: arguments copied exactly | **19 of 20 requests** | — | — | 20 of 20 requests |

**Deployed revisions** — The configuration of NVFP4 was the same in all runs. FP8 changed twice, by one setting each time. The tags of the direct runs in MLflow name the first revision, those of the speed runs the second.

| Configuration | Last changed at | Speed runs at | Change |
| --- | --- | --- | --- |
| NVFP4, promoted | `41704e2` | `c5fbb14`, repeat at `ccd096e` | — |
| FP8, equal | `8c43fcf` | `85eb365` and `c5fbb14` | — |
| FP8, full context | `4332f57` | `4e02c3f` | `--max-model-len` from 65,536 to 262,144 |
| FP8 with MTP | `eeffd78` | `eeffd78` | MTP with 3 tokens |

**Tool calls** — Each request asked for text to be saved unchanged, with one or two calls, 30 in total. *Valid structure* means the right function, the right number of calls and readable JSON. In request 2 NVFP4 returned a different `content` from the one we asked for. We kept no full answer, so we cannot say what differed beyond that, and did not repeat it. One difference in 20 does not rank the models.

#### Speed

GuideLLM through EvalHub. Every answer [uses its whole budget](../../components/evalhub/README.md#architecture), so these times are for generating a fixed number of tokens. They do not show how long a coding task takes until it is solved.

**Eight users**, 2,000 tokens in and 256 out, for 180 seconds

| MLflow run | Configuration | Tokens/s | Answer, P95 | Cost per million | Succeeded, failed, incomplete |
| --- | --- | --- | --- | --- | --- |
| `d68f4a80` | NVFP4 | 308 | 6.8 s | $3.03 | 217, 0, 7 |
| `f5f88114` | NVFP4, repeated | 307 | 6.8 s | $3.04 | 217, 0, 7 |
| `c277b7bb` | FP8, equal | 268 | 7.7 s | $3.48 | 185, 0, 7 |
| `46d014ec` | FP8, equal, repeated | 268 | 7.7 s | $3.48 | 185, 0, 7 |
| `2b7d3b4a` | FP8, full context | 268 | 7.7 s | $3.48 | 185, 0, 7 |
| `41cc188d` | FP8 with MTP | **430** | **5.4 s** | **$2.17** | 285, 2, 7 |
| `7a6c36f2` | FP8 with MTP, repeated | **424** | **5.4 s** | **$2.20** | 291, 0, 7 |

- **Incomplete** — These requests were still running when the 180 seconds ended. They are neither failed nor successful and count in no other column.
- **Matched pair** — `d68f4a80` and `c277b7bb` ran at the same serving revision `c5fbb14` and the same benchmark revision.
- **Left out** — Two more NVFP4 runs. `163fc537` reached 309 tokens/s, but 6 of its 230 requests failed at the gateway. `a5fa15b5` reached 343, but 70% of its prompt tokens came from the cache of an earlier run.
- **Gateway** — It had two pods until the evening of 2026-12-29 and at least four after that. NVFP4 was as fast with both.

**Other loads**, tokens per second

| Run | NVFP4 | FP8, equal | FP8, full context | FP8 with MTP |
| --- | --- | --- | --- | --- |
| 1 user, 2,000 and 256 | 49 and 50 | 45 and 45 | 45 | **81 and 79** |
| Coding assistant, 1 user, 16,000 and 1,024 | 48 | 44 | 43 | **66 and 67** |
| Its first visible text, mean | 6.2 s | 6.3 s | 6.6 s | **4.3 and 4.3 s** |
| Its whole answer, P95 | 23.0 s | 24.8 s | 24.9 s | **17.3 and 16.4 s** |
| 32,000 and 1,024, 1 user | 43 | 39 | 39 | **48** |
| 32,000 and 1,024, 4 users | 114 | 97 | 96 | **136** |

- **One run each** — Except where two values stand. In the first run with MTP and one user, 1 of 38 requests failed. With four users, 3 requests were incomplete in every run.
- **16 users are not compared** — Too many requests failed. FP8 lost 25 of 128 and NVFP4 20 of 128 with two gateway pods, and FP8 with MTP lost 4 of 128 with four pods. NVFP4 lost none with four pods.
- **Why requests failed** — Mostly at the [limit of the gateway](../../components/redhat-connectivity-link/README.md#limitations). With MTP, two more were `Internal Server Error` from behind the gateway, and the log of vLLM shows nothing. The same answer appeared once on each model before MTP. The cause is unknown.
- **MTP itself** — vLLM accepted 57% of the guessed tokens, about 2.7 tokens for each step. GuideLLM sends synthetic text, so real text can gain more or less.

**Time for each token** — Three measurements that answer different questions. MTP sends several tokens in one output, so only the third gets worse with it.

| Eight users | NVFP4 | FP8, equal | FP8 with MTP, two runs |
| --- | --- | --- | --- |
| Average generation time for each token | 22 ms | 25 ms | 17 ms |
| P95 of the time per output token, one value for each request | Under 25 ms | Between 25 and 50 ms | Under 25 ms |
| Requests at or below 25 ms per token | 225 of 225 | 95 of 186 | 287 of 292 and 296 of 297 |
| P95 of the interval between two streamed outputs, **our criterion** | 24 ms | 24 ms | **120 and 121 ms** |

- **Source** — All rows come from vLLM. The second and third use `vllm:request_time_per_output_token_seconds`, the last `vllm:inter_token_latency_seconds`. Both count in steps, here up to 25 and up to 50 ms, so a P95 is a range or an estimate.
- **As the caller sees it** — GuideLLM divides the time of the whole answer by its tokens, waiting included. Its P95 was 26.5 ms, 30.1 ms, and 20.9 and 21.0 ms.
- **Coding assistant, one user** — The average was 20, 23, and 15 and 14 ms. The P95 of the interval was 24, 24, and 49 and 49 ms.

#### Quality

At `medium` unless named. Compare only scores of the [same kind](../../components/evalhub/README.md#architecture). An answer may have 11,000 tokens through EvalHub and 60,000 in a direct run with LightEval or Inspect AI. A score counts problems, not requests.

| Test | Kind | NVFP4, 65,536 | FP8, 262,144 | FP8 with MTP |
| --- | --- | --- | --- | --- |
| LiveCodeBench v6, 50 problems | EvalHub | [23](../qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) | 21 | Not measured |
| LiveCodeBench v6, 50 problems | Direct | 30 | 30 | Not measured |
| The same answers | [Rescored by us](../../components/evalhub/README.md#limitations) | 41 | 42 | Not measured |
| BigCodeBench, sample of 100, two seeds | Direct | 68 and 70 | 68 and 66 | 68 and 72 |
| MATH-500, 100 problems | EvalHub | [88](../qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28) | 86 | Not measured |
| MATH-500, 100 problems | Direct | 86 | 86 | Not measured |
| The same answers | [Rescored by us](../../components/evalhub/README.md#limitations) | 98 | 98 | Not measured |
| AIME 2025, 30 problems, two seeds | Direct | 26 and 25 | 28 and 28 | Not completed |
| AIME 2025 at `xhigh`, one run | Direct | 29 | 28 | Not measured |

- **Reading** — No meaningful quality difference has been demonstrated. FP8 leads AIME at `medium` by 5 of 60 and does not lead at `xhigh`, which can be chance. That does not prove that both are equal. These samples show only large differences.
- **AIME with MTP** — Tried twice. The cluster stopped during the first run, and we ended the second after 2 of 30 problems, because the GPU was removed. Neither gives a score.
- **Through EvalHub** — Most coding answers were cut at 11,000 tokens, so these scores are lower bounds. NVFP4 ran there on the earlier cluster on 2026-12-28.
- **Repeated requests** — In each BigCodeBench run of NVFP4, three requests failed at the gateway before the model answered. We asked only these again, and each time two of the three were right. Without them the runs show 66 and 68 of 97.
- **Cut answers** — In the direct runs, LiveCodeBench cut 4 answers of NVFP4 and 5 of FP8. They count as unsolved. NVFP4 also gave two empty answers without reaching the limit. Asked again, it solved both, and the scores above do not include that.

#### Reasoning effort

| Effort, NVFP4 | BigCodeBench, two seeds | Tokens, first seed | LiveCodeBench, original and rescored | AIME 2025 |
| --- | --- | --- | --- | --- |
| Off, with the [sampling of the model card](#settings) | 61 and 62 | 49,000 | — | — |
| `low` | 69 and 65 | 147,000 | 34 and 43 of 50 | — |
| `medium` | 68 and 70 | 154,000 | 30 and 41 of 50 | 26 and 25 |
| `xhigh` | One seed: 67, with **two answers unfinished** after an hour | 928,000 | — | 29 |

- **Reading** — `medium` stays a good default, and `low` is close to it. Turning reasoning off solved about 7 fewer of 100 and used a third of the tokens. `xhigh` showed no gain for everyday code. Its two unfinished answers are inconclusive: 67 of 98 finished ones were right, so the full score lies between 67 and 69. For AIME it solved 29, against 26 and 25.

#### Context

One hidden fact at the beginning, in the middle and at the end of a prompt, so three requests for each length and configuration.

| FP8 | About 131,800 tokens | About 251,050 tokens |
| --- | --- | --- |
| Full context, 2026-12-29 | 3 of 3, about 27 s | 3 of 3, about 68 s |
| With MTP, 2026-12-30 | 3 of 3, about 28 s | 3 of 3, about 70 s |

MTP does not help here, because reading the prompt takes nearly all the time. The promoted model accepts 65,536 tokens, and more was not tried with it.

#### Against the criteria

FP8 with MTP and eight users, against the [minimum](#rules-for-the-decision). The criteria are unchanged.

| Criterion | Threshold | Result |
| --- | --- | --- |
| LiveCodeBench v6 | At least 40% | **Not measured.** FP8 without MTP reached 42% through EvalHub, as the criterion asks, and 60% in the direct run. |
| Successful requests | At least 99% | 99.3% and 100% of the finished ones |
| Generated tokens per second | At least 250 | 430 and 424 |
| Request latency at P95 | At most 8 s | 5.4 s |
| Time to first token at P95 | At most 3 s | 0.7 s |
| Time between tokens at P95 | At most 30 ms | **120 ms, failed** |
| GPU cost per million generated tokens | At most $4.00 | $2.17 and $2.20 |

**A consideration for later, not in force** — With speculative decoding, the time per token and the pause between two outputs are different things and could get a limit each. The steps of vLLM end at 25 and 50 ms, so it cannot show a limit of 30 ms exactly. A limit for the pause has to come from people who read the stream, not from this result.

FP8 with MTP against the [meaningful improvements](#rules-for-the-decision), compared with NVFP4 as it runs today:

| Dimension | Result | Met |
| --- | --- | --- |
| First visible text, coding assistant | 30% shorter | Yes |
| Whole answer of fixed length, coding assistant, P95 | 25% and 29% shorter | Not shown for a finished task |
| Throughput, eight users | 37% to 40% higher | Yes |
| Cost for each answer of equal length | About 28% lower | Yes |
| Coding quality | No meaningful difference demonstrated | No |
| Context | 262,144 instead of 65,536 tokens, facts found at about 251,000 | Yes, but not tried with NVFP4 |
| Operation | One workaround fewer, kernel tuning can stay on. MTP is a new risk. | No |

These gains come from MTP and a longer context, not from FP8. Under equal conditions FP8 was the slower one.

#### Decision, 2026-12-30

Confirmed by the project owner, as the architect’s review recommended. It completes Task 008.

- **Quantization** — NVFP4, with its [FlashInfer workaround](../qwen3-8-27b/README.md#limitations). It was faster under equal conditions, needs 6 GiB less for its weights and holds twice the tokens in its cache.
- **Configuration** — As promoted: `medium`, 65,536 tokens, no MTP. Offer `low` or no reasoning for each request where speed matters more. A longer context is a separate decision, because [Kilo Code, Lightspeed and the budgets](#limitations) would need changes by their owners.
- **Promotion** — None, and the comparison is over. FP8 with MTP fails one criterion, lacks LiveCodeBench and depends on a function that Red Hat advises against for tools.
- **NVFP4 with MTP** — Closed for now. Look again when Red Hat supports MTP with tools.
- **Tests** — GuideLLM, LiveCodeBench v6 and BigCodeBench, with AIME 2025 as an [option](../../components/evalhub/README.md#architecture).
- **Criteria** — The [promotion criteria](../qwen3-8-27b/README.md#promotion-criteria) stay unchanged.
- **Way back** — Nothing changes for the promoted model, so none is needed.

#### What was not measured

- **NVFP4 with MTP or more than 65,536 tokens** — The owner skipped it on 2026-12-30. We had recommended that, because Red Hat [advises against MTP with tools](#limitations).
- **FP8 with MTP** — LiveCodeBench, MATH-500 and a finished AIME run.
- **A coding task in Coolstore, judged by a person** — Deferred to [AI Development](../../../../BACKLOG.md#ai-development).
- **FP8 with a KV cache in FP8**, the draft model [DSpark](https://huggingface.co/RedHatAI/Qwen3.8-27B-speculator.dspark) and more than 262,144 tokens with YaRN. The first was not needed, and the owner did not approve the other two.

#### Where the evidence is

The cluster of the comparison is gone, with its MLflow, EvalHub and registry. A new cluster has none of these runs. What remains:

| Evidence | Git | Private copy |
| --- | --- | --- |
| Results, decision and limits | This page | – |
| Screenshots and recordings | The [walkthrough](../../../../demos/model-evaluation/README.md) | – |
| All runs of both experiments: scores and tags | – | Yes |
| Reports of the runs through EvalHub | – | Yes, without the HTML pages, which showed the same data |
| Direct runs: questions, answers and logs | – | Yes. MLflow never had them. |
| Raw counters of vLLM and the GPU | – | Yes, until 2026-12-30, 08:20 UTC |
| Settings of the skipped NVFP4 test with MTP | – | Yes, as patches |

The owner’s workstation holds the private copy of 2026-12-30 outside Git, beside the [one of the promotion](../qwen3-8-27b/README.md#where-the-evidence-is). After the cluster was gone, all files of both still matched their checksums, and both hold every run that our guides name. **Nothing else holds the raw evidence, so it needs a second private place.** EvalHub leaves a second entry for each of its runs that stays **Running**. These are no lost runs.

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

On 2026-12-30 `gpu pause` removed both GPU machines. AWS needed about seven minutes for it, from 08:07 to 08:14 UTC.

### Access, 2026-12-29

| Caller | FP8 | Shown by |
| --- | --- | --- |
| Account `model-evaluator` with its FP8 subscription | 200 with an answer, on both addresses | Requests at 16:33 UTC |
| `ai-developer` with the personal key of its coding workspace | 403 without an answer, on both addresses. Its list names only `qwen3-8-27b`. | Two requests by AI Development at 16:33:57 UTC, approved by the owner |
| Account `model-checks` with its own subscription for Qwen | 403 without an answer, on both addresses. Its list of models has no FP8, and it gets no key for the subscription of the evaluators (400). The same key works with `qwen3-8-27b`. | Requests at 16:33 UTC |

### Effective configuration under equal conditions, 2026-12-29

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

- **Reading** — At equal conditions, differences in speed and quality come from the quantization, with one exception: the precision of the KV cache is a choice.
- **Earlier workaround** — `VLLM_USE_DEEP_GEMM=0`, which the earlier project needed, is no longer necessary.
- **Tokenizer** — One rule for splitting text differs in the files of the two images. It has no effect at runtime: both models counted the same tokens for English (12,461), shell code (16,511), mixed European and Asian text (890) and Hindi with Thai (2,010). So GuideLLM may count with the NVFP4 tokenizer for both.

### Rules for a fair reading

- **One model at a time** — In quiet windows that are agreed with the other users. Alternate the order, repeat short or unclear runs, and report how much they vary.
- **Warm up both models the same way** — GuideLLM sends the same prompts in every run, because EvalHub sets no other seed. So a repeated run with long prompts reads them from the cache and says nothing about a new prompt. Compare runs only with a similar share of cache hits in the counters of vLLM. Do not restart the promoted model for this.
- **Visible and finished answers** — Thinking alone is no answer. GuideLLM counts only visible text, so its first token is the first visible one. But it makes every answer use its whole budget, so no answer there ever finishes. It cannot show the time to a finished task.
- **Small runs** — A run with one user has about 10 long requests. Its P95 is close to its slowest one.
- **Cut answers** — They follow [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion): inconclusive for the capability, valid for the performance within our limits. Never calculate a score from finished answers alone. Through EvalHub most coding answers were cut, so we compared both models with [direct runs](../../components/evalhub/README.md#limitations).
- **Five minutes for each answer** — EvalHub [ends an answer](../../components/evalhub/README.md#limitations) after 300 seconds, and we found no supported way to change that.
- **Limits on long prompts** — The evaluators may use 1,000,000 tokens a minute. Send prompts of 250,000 tokens one after the other, and discard a run with answers of 429.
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

- **Cost** — The second worker costs about $3.36 an hour, without its disk. The comparison used about 12.3 of the 16 approved hours, or about $41, from 2026-12-29 to 2026-12-30. That is an estimate from the times of the machine, not from a bill. Starting the worker again needs a new approval.
- **First start** — A new machine pulls about 31 GB. Kueue starts the pod again if everything takes more than 30 minutes. It [took 18.5](#start-2026-12-29).
- **If tuning outlasts the startup probe of 10 minutes** — The pod restarts and begins again, because vLLM saves the result only at the end. Find the cause in its log first. The way back is `--no-enable-flashinfer-autotune`. Do not extend the probe.
- **Change a setting** — Commit it, so that MLflow shows the serving revision of each run. Reverting the commit is the way back.

## Recovery and removal

The candidate stores nothing, and nothing depends on it. Pausing its GPU stops it, and the promoted model keeps running. The comparison is over, so it can go once the owner approves that separately. A new cluster never had it, so there it only has to leave Git. Where it runs, also remove the Application, the model and its three resources of Models-as-a-Service. Keep this page and the private copy as the record.

## Product alignment

**OpenShift AI 3.6** · Reviewed 2026-12-29

[Component ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion)

| Setting | Source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Artifact | [Support matrix](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) | Listed as validated. Needs OpenShift AI 3.5 or later and vLLM 0.24 or later. The cluster runs vLLM 0.31.0. | The cluster pulls the pinned digest, and the registry names it. | Pulled and running since 2026-12-29 |
| Hardware | [Support matrix](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) | **Deviation QWEN-2.** Listed only with two or more A100, H100 or H200, not with one GPU and not with the RTX PRO 6000. | The model starts, answers and passes its functional test. | Deviation |
| Serving, flow control and route | As for the [promoted model](../qwen3-8-27b/README.md#product-alignment), with MAAS-1 | The same configuration, but with the default tuning of the kernels. | The functional test through Models-as-a-Service. | Passed on 2026-12-30, with MTP |
| Speculative decoding | [Speculators](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/optimize-about_speculators), a Technology Preview with EAGLE-3 | **Experiment.** Red Hat’s documents name no support for MTP and advise against it [with tools](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-troubleshooting_tool_calling_for_llmd). | See the [limitation](#limitations). | Not for promotion |

## Limitations

- **QWEN-2, approved by the owner on 2026-12-29 in Task 008** — One RTX PRO 6000 is not on Red Hat’s list for this artifact.
  - **Why** — It is the GPU of our platform, and only the same GPU makes a fair comparison. An earlier project ran an FP8 version of this model on it, with 28 GiB of weights.
  - **Affects** — Only the stage `model-candidate`. Speed and quality may differ from published figures, and support may ask for a listed configuration.
  - **Way back and end** — Pause the worker and remove the candidate. The comparison ended on 2026-12-30, so this ends with the removal.
- **MTP is an experiment, checked on 2026-12-30** — It ran only on this candidate.
  - **Support** — For OpenShift AI 3.6, Red Hat says that speculative decoding and MTP [have not been validated with tool calling](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-troubleshooting_tool_calling_for_llmd) and should be off where tools are needed. It names damaged tool calls in streamed answers. Red Hat’s [model card for NVFP4](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4) shows a start command with MTP and tool calling together and does not mention this. We follow the product documentation, because it covers our deployment with llm-d. Red Hat AI Inference 3.6 documents only [EAGLE-3](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/optimize-about_speculators), as a Technology Preview.
  - **What we saw** — 20 streamed requests with 30 tool calls, half of them with two calls in one answer, all matched the requested text exactly on 2026-12-30. NVFP4 without MTP matched [19 of 20](#results-2026-12-30). That shows no fault of MTP, and it is no validation.
  - **What follows** — Kilo Code, OpenShift Lightspeed and agents need tools. So the owner decided on 2026-12-30 to keep MTP out of the promoted model.
  - **Look again** — When Red Hat documents MTP as supported with tools.
- **Names of the route rules** — Two models with a scheduler on one gateway must not share the name of a rule.
  - **Why** — Istio 1.30.5, which OpenShift 5.0.6 installs, [keeps the scheduler per rule name](https://github.com/istio/istio/blob/1.30.5/pilot/pkg/config/kube/gateway/route_collections.go), and the last model wins. Both of ours used the same names. From 15:18:37 to about 15:34:50 UTC on 2026-12-29 the scheduler of FP8 got the requests for the promoted model, held them for 60 seconds and dropped them.
  - **What we do** — The chat rules of the candidate have names of their own. The promoted model stays as it is. Proven live on 2026-12-29: from 16:13:51 UTC all chat routes on both gateway pods named the scheduler of their own model, and Qwen answered. After each restart of the candidate, check the routes and send Qwen a request.
  - **End** — [Istio 1.30.6](https://github.com/istio/istio/blob/1.30.6/pilot/pkg/config/kube/gateway/route_collections.go) keeps them apart. The names may stay.
- **MAAS-1** — The candidate uses the same [own route rules](../qwen3-8-27b/README.md#limitations) as the promoted model, so that uncounted endpoints stay closed. They end together.
- **Other settings that would have to follow** — If a longer context wins, its consumers need changes by their owners: the context of [Kilo Code](../../../solutions/ai-appdev/components/kilo-code/README.md) and [OpenShift Lightspeed](../../../solutions/ai-ops/components/openshift-lightspeed/README.md), both 65,536 today, and the [budgets](../model-publication/README.md) of 200,000 tokens a minute, which a single full request would exceed. Speculation or another reasoning effort needs a new test of tool calls by both.
- Red Hat’s [model card for FP8](https://huggingface.co/RedHatAI/Qwen3.8-27B-FP8) names no scores for this version. It calls its results nearly identical to the original and repeats Qwen’s scores of that. So there is no published reference for its quality.
