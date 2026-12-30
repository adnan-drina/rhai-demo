# Qwen3.8 27B

Our first private model. It runs on our own GPU, and prompts never leave the cluster. The owner [approved its promotion](#promotion-decision) on 2026-12-28. Evaluators, automated checks and the developers of the demonstration use it through Models-as-a-Service.

> **Status, 2026-12-30** — Approved and unchanged. The clusters it ran on are gone, and the next deployment brings it back from Git. On the reference cluster it ran with `medium` reasoning and flow control, linked to its registered version and admitted by Kueue. From stage 10 on it answers [through Models-as-a-Service](#access-through-models-as-a-service). The functional test passed on both gateways: the model answers, streams and calls a tool, and callers without permission are refused.
>
> In the Foundation, `ai-admin` got answers in a Playground through the inference gateway. `ai-developer` holds none of the permissions that the gateway accepts. That follows from the live rule and permissions, not from a request: the owner [waived](../../../../demos/enterprise-ai-platform/README.md#foundation-acceptance) direct requests of both users. On a fresh cluster on 2026-12-28 the architect made them: HTTP 200 with an answer for `ai-admin`, HTTP 403 for `ai-developer`.

## Architecture

Argo CD owns the model and its access in [instance/](instance/).

- **Artifact** — Red Hat’s ModelCar of October 8, 2026, quantized to NVFP4, fixed by its image digest. The Model Catalog and Red Hat’s [validated models](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/plan-model_support_matrix) name this build `3.0`. Newer builds exist, but neither names them. The same digest is registered in [`demo-registry`](../../components/model-registry/README.md).
- **Serving** — `LLMInferenceService` with OpenShift AI’s own vLLM image, command and probes. We set only the context length, the reasoning and tool parsers, a medium [reasoning effort](#qualification) as the default, the resources and a start [without kernel tuning](#limitations). All but the resources go through `VLLM_ADDITIONAL_ARGS`, which [adds to the defaults](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-vllm_configuration).
- **Admission** — Through the [GPU queue](../../cluster-configs/gpu-quotas/README.md). Without a GPU the model waits.
- **Access in the Foundation** — The internal gateway asks OpenShift whether the caller may read this one resource. [access-role.yaml](instance/access-role.yaml) grants that to administrators and to the service account `model-checks`. There is no public address.
- **Capability tag** — The annotation `opendatahub.io/model-capabilities` shows **Tool calling** in the list of deployments, because the functional test proves it. Add **Vision** only after an image got a correct answer, since the tag lets a Playground [send images](../../components/openshift-ai/README.md#gen-ai-studio).
- **AI asset endpoint** — A label lists the model in Gen AI Studio for people who may see this project. It grants nothing. A request from the [Playground](../../components/openshift-ai/README.md#gen-ai-studio) passes the same gateway with the token of the signed-in user. The parsers above meet its [requirements for tool calling](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_requirements_and_assets).

Before the first deployment, a [step of its own](../../../../deployment/lib/platform/models.sh) requires that the gateway enforces its authentication over TLS. Otherwise nothing of the stage starts, even if someone deploys it alone.

The deployment [links the model](../../../../deployment/lib/platform/models.sh) to its registered version, so the dashboard shows both together. The registry assigns those numbers, so they are not in Git. It stops if the deployed artifact is not registered.

## Access through Models-as-a-Service

[Stage 10](../../ARCHITECTURE.md#deployment-stages) selects [overlays/maas/](overlays/maas/), deployed on 2026-12-26. It changes how callers reach the model, not the model itself:

- **Gateway** — The reference changes from `openshift-ai-inference` to `maas-default-gateway`. The former gateway then serves nobody, and the role above no longer opens anything. It stays for a [return](../model-publication/README.md#recovery-and-removal).
- **Endpoints** — OpenShift AI’s own route also opens `/v1/responses`, `/v1/messages`, `/v1/completions` and every other path of vLLM. MaaS [counts tokens only for](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) `/v1/chat/completions`. The overlay therefore replaces the rules of that route. Three rules remain, all with exact paths: Chat Completions under the path of the model, Chat Completions by its name, and its health. The list of models comes from [MaaS itself](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models), so the route needs no rule for it. See [MAAS-1](#limitations).
- **AI asset label** — It goes, because the model now appears through MaaS. Otherwise it would be listed twice, once without a subscription.

- **Flow control** — [flow-control.yaml](overlays/maas/flow-control.yaml) lets the scheduler hold requests back when the model is full and send those with the higher [inference priority](../model-publication/README.md#two-kinds-of-priority) first. [Red Hat documents](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-configure_flow_control) this configuration, and without it the priority has no effect. The model counts as full with five waiting requests or 80% of its cache in use, the documented defaults. Below that a request passes at once. A request that waits longer than a minute is refused. If the scheduler fails, requests go to the model without any order. The scheduler started with it on 2026-12-28 at `ea7e8a9`. It [classified](../model-publication/README.md#operations) the requests of both subscriptions.

[Model publication](../model-publication/README.md) says who may call it.

## Qualification

**Intended use** — AI-assisted software development. Is Qwen capable, responsive and economical enough to serve as our coding assistant? All runs went through restricted MaaS access, as an authorized evaluator. See [where the evidence is](#where-the-evidence-is).

### Results at medium reasoning, 2026-12-28

The candidate is the artifact `sha256:302ea228a61d6338cea42dbc224928763adb62d8b27b23b887a5cdcd1481688e` at serving revision `ea7e8a9`, with `medium` reasoning and flow control. The benchmark revision is `e227073`.

| Criterion | Threshold | 2026-12-26 | 2026-12-28 | Result |
| --- | --- | --- | --- | --- |
| LiveCodeBench v6, `pass@1` | At least 40% | 42%, 21 of 50 | 46%, 23 of 50 | Pass |
| Successful requests | At least 99% | 217 of 217 | 217 of 217 | Pass |
| Generated tokens per second | At least 250 | 311 | 308 | Pass |
| Request latency at P95 | At most 8 s | 6.7 s | 6.7 s | Pass |
| Time to first token at P95 | At most 3 s | 2.4 s | 1.9 s | Pass |
| Time between tokens at P95 | At most 30 ms | 24 ms | 24 ms | Pass |
| GPU cost per million generated tokens | At most $4.00 | $3.00 | $3.03 | Pass |

- **Coding score** — The 95% interval reaches from 0.32 to 0.60, so the two scores do not differ reliably. Both runs used the same problems and the temperature 0.
- **Answers cut at the limit** — LightEval asks once more when an answer has no visible text. Qwen gave 83 answers to the 50 problems, so 33 problems were asked twice, almost certainly because Qwen was still thinking at 11,000 tokens. After the second try, **an estimated 22 problems** still ended at the limit. This number is inferred and not measured: 55 cut answers minus 33 second tries, if every second try followed a cut answer. The totals come from the counters of vLLM, and the second tries from the [retry in LightEval](https://github.com/huggingface/lighteval/blob/v0.13.0/src/lighteval/models/endpoints/litellm_model.py), because no record of single problems remains.
- **What the score shows** — The 23 solved problems are measured, and they meet the threshold whatever the estimate. If Qwen had also solved the estimated 22, the score would be 90%. It therefore says little about how well Qwen codes when it has time to finish. No record shows whether a solved problem was cut as well. That is unlikely, because a cut answer rarely holds finished code.
- **Tokens** — 619,540 generated, about 7,500 for each answer, against 8,200 before. `medium` hardly shortens the answers to these hard problems. The run took 35 minutes at 305 tokens per second, with the GPU at 97%.
- **What a person waits for** — The first token above is the first token of thinking. Visible text began after 4.1 to 6.7 seconds, and 78 of the 217 answers showed none within their 256 tokens.
- **Flow control** — 57 of the 226 requests of the evaluators waited in the scheduler, at most half a second. The latency did not change noticeably.
- **Published scores** — Red Hat’s [model card](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4) names no result for LiveCodeBench. The card of the [original model](https://huggingface.co/Qwen/Qwen3.8-27B) names 90.3 without quantization. Our limit for each answer, the temperature and the sample differ, so the gap says nothing reliable about this artifact.

The owner [approved the promotion](#promotion-decision) on these results.

### Comparison with Red Hat’s published scores, 2026-12-28

Red Hat tested the same artifact and published the scores on its [model card](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4). We repeated two of the tests on our platform, at serving and benchmark revision `e8ff642`. The scores are references, not criteria.

| | AIME 2025 | MATH-500 |
| --- | --- | --- |
| Red Hat | 95.00% | 84.27% |
| Our run | 70%, 21 of 30 | 88%, 88 of 100 |
| 95% interval of our run | 52% to 83% | 80% to 93% |
| Problems cut at 11,000 tokens, estimated | 7 | 1 |
| Score if all of these were solved | 93% | 89% |
| Reading | **Inconclusive**, constrained by the generation limit | Usable |
| Answers, second tries included | 39, of which 16 cut | 102, of which 3 cut |
| Generated tokens | 292,075, about 7,500 for each answer | 161,885, about 1,600 for each answer |
| Duration | 19 minutes | 10 minutes |

- **MATH-500 agrees with the card.** Its score lies inside our interval. With 100 problems the higher number does not show that our deployment is better.
- **AIME 2025 is inconclusive.** By our estimate Qwen could not finish 7 of the 30 problems within 11,000 tokens. Red Hat allowed 65,536. We cannot tell how many of the seven it would have solved, so 70% does not measure what the model can do and is not compared with the card. It does show that our evaluation path is too short for such problems.
- **The method follows the card where it can** — LightEval, no examples in the prompt, temperature 1.0, `top_p` 0.95, `top_k` 20 and seed 1234.
- **It differs in** the tokens for each answer, [five minutes](../../components/evalhub/README.md#limitations) instead of an hour for each request, 8 requests at a time instead of 32, one run instead of 8 for AIME and 3 for MATH-500, 100 of the 500 MATH problems, `medium` reasoning, the GPU, and the way through Models-as-a-Service. The card names no reasoning effort.
- **Not repeated** — GPQA Diamond, IFEval and SWE-Bench are deferred.
- **First requests after a pause** — Six of the first eight requests of AIME waited 2.5 to 5 seconds for their first token, after 13 minutes without work. It did not happen again in these runs, and the cause is unknown. The run with eight requests measures steady work and does not show this.

The numbers of cut answers come from the counters of vLLM. The cut problems are inferred from them, as for coding above.

### Later comparison with the FP8 version, 2026-12-30

This model was compared with an [FP8 candidate](../qwen3-8-27b-fp8/README.md#results-2026-12-30). Under equal conditions it was 15% faster with eight users, and no meaningful quality difference has been demonstrated. In a direct run with a higher limit for each answer, it solved 30 of 50 coding problems by the original score. Rescored by us it was 41, because the [checker rejects some correct programs](../../components/evalhub/README.md#limitations). The score of the promotion stays as measured. Guessing tokens ahead with MTP made the candidate much faster, but Red Hat [advises against it where tools are needed](../qwen3-8-27b-fp8/README.md#limitations). It was not tested with this model. AIME 2025, inconclusive above, gave 26 and 25 of 30 in two direct runs. The owner decided on 2026-12-30 to [keep this model and its configuration](../qwen3-8-27b-fp8/README.md#decision-2026-12-30), including the start without kernel tuning. Nothing in this deployment changed. Both models were stopped and both GPU machines removed on 2026-12-30.

### Baseline at the highest reasoning effort, 2026-12-26

Serving revision `cdaf2d3`, before flow control.

| Question | Evidence | Status |
| --- | --- | --- |
| Is it fast enough? | The three [performance runs](../../components/evalhub/README.md#architecture): time to first token, latency between tokens, throughput, request latency at P95, success rate, and the use of the GPU and its memory | Measured, see below |
| Does its code work? | 50 problems of LiveCodeBench v6 from **Coding v1**, `pass@1`. The threshold of 0.30 is a first reference, not the criterion for promotion. | 0.42, a lower bound |
| What does it cost? | Estimated GPU cost per million generated tokens | Estimated, see below |
| Is access under control? | The [mandatory tests](../../ARCHITECTURE.md#acceptance) of Models-as-a-Service | Passed live on 2026-12-26 at `cdaf2d3`. One [gap in the token count](../../components/models-as-a-service/README.md#limitations) is [accepted](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). |

| 2,000 tokens in, 256 out | 1 at a time | 8 at a time | 16 at a time |
| --- | --- | --- | --- |
| Successful requests | 23 of 23 | 217 of 217 | 118 of 128 |
| Generated tokens per second | 50 | 311 | 627 |
| Request latency, mean and P95 | 5.3 s, 5.3 s | 6.6 s, 6.7 s | 6.6 s, 6.8 s |
| Time to first token, mean and P95 | 0.06 s, 0.08 s | 1.0 s, 2.4 s | 0.4 s, 0.7 s |
| Time between tokens, mean and P95 | 20 ms, 24 ms | 22 ms, 24 ms | 24 ms, 24 ms |
| GPU use and memory | 100%, 88 GiB | 100%, 89 GiB | 100%, 89 GiB |
| GPU cost per million generated tokens | $18.51 | $3.00 | $1.49 |

- **Reading the numbers** — The times to and between tokens come from vLLM and leave out the way through the gateway. The first token took longer with eight requests than with 16. The cause was not examined. The gateway refused the ten failed requests, not the model: it takes [eight at a time for each pod](../../components/redhat-connectivity-link/README.md#limitations). Each column is one run.
- **Coding** — Qwen solved 21 of 50 problems, 0.42 with a 95% interval from 0.28 to 0.56. The benchmark revision is `e227073`. vLLM counted about 81 answers, because the benchmark asks once more when an answer is empty. About 56 of them stopped at our limit of 11,000 tokens, many while Qwen was still reasoning, and a problem without an answer counts as unsolved. A much higher limit would exceed the [300 seconds of EvalHub](../../components/evalhub/README.md#architecture). The score therefore shows what Qwen reaches within this limit, not its best. It belongs to the highest reasoning effort.
- **Reasoning effort** — The owner chose `medium` as the default on 2026-12-28. It is set in [model.yaml](instance/model.yaml) and in effect since 2026-12-28. Without it Qwen reasons at its highest effort, as in this baseline. A request can still choose `xhigh`, `medium` or `low`, for example with `chat_template_kwargs: {"reasoning_effort": "xhigh"}`. The model refuses any other value, also `high`. In its chat template, `medium` only leaves out the request to think carefully. It sets no limit.
  - *Tokens and latency* — In a first look on 2026-12-26, two coding tasks, each asked once, took 12,000 to 14,800 tokens and about five minutes at the default, and 900 to 1,800 tokens and under a minute at `low` or `medium`. Expect the same direction, not the same numbers.
- **Cost** — An estimate from $3.36 an hour for the GPU machine and the measured tokens. It holds only while the GPU is busy. An idle GPU costs the same.

- **Scope** — Use the benchmark for the [MaaS coding assessment](../../../../demos/models-as-a-service/README.md#step-3--evaluate-coding-capabilities). The team will review a practical code change in [Enterprise AI Development](../../../../demos/enterprise-development/README.md).
- **Baseline** — The runs measure the deployment as it is, including the disabled [kernel tuning](#limitations). An FP8 version was [compared later](#later-comparison-with-the-fp8-version-2026-12-30). Tuning stays a possible [optimization](../../../../BACKLOG.md#inference-optimization).
- **Cost** — Hourly price of the GPU machine × 1,000,000 ÷ (generated tokens per second × 3,600). The [price](../../cluster-configs/gpu-workers/README.md#operations) covers the whole machine. Input tokens, idle time, storage and the rest of the cluster are left out. The result at maximum throughput is therefore a lower bound. Calculate it for eight users as well.
- **Decision** — [Made on 2026-12-28](#promotion-decision) for the later candidate at `medium`. It names the artifact digest, the serving commit and the intended use.

### Promotion criteria

The owner approved these criteria on 2026-12-28, before the runs at `medium` started. They follow [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) and stay unchanged while the results are reviewed. They hold for this intended use: **AI-assisted software development, including code generation, explanation, troubleshooting and review.**

| Criterion | Threshold | Source |
| --- | --- | --- |
| LiveCodeBench v6, `pass@1` | At least 40%, 20 of 50 problems | **Coding v1** |
| Successful requests | At least 99% | GuideLLM |
| Generated tokens per second, all users together | At least 250 | GuideLLM |
| Request latency at P95 | At most 8 s | GuideLLM |
| Time to first token at P95 | At most 3 s | vLLM |
| Time between tokens at P95 | At most 30 ms | vLLM |
| GPU cost per million generated tokens | At most $4.00 | Price of the GPU machine and GuideLLM |

All but the first use the [run with eight requests at a time](../../components/evalhub/README.md#architecture), 2,000 tokens in and 256 out.

**Mandatory in addition**, whatever the numbers say:

- Authentication, authorization and isolation are enforced.
- Unauthorized access is refused, and the former direct gateway is closed.
- Token limits, throttling, recovery and usage attribution are verified.
- Flow control works, and the inference priority is applied.
- The exact model digest, serving configuration and benchmark revision are recorded.
- The way back is documented.
- A person explicitly approves the promotion.

Missing or inconclusive evidence leaves a criterion pending.

### Promotion decision

**Approved by the project owner on 2026-12-28**, after all criteria above were met. The owner added coding assistants in an IDE later on the same day.

| | Approved |
| --- | --- |
| Model | `sha256:302ea228a61d6338cea42dbc224928763adb62d8b27b23b887a5cdcd1481688e` |
| Serving configuration | As at `ea7e8a9`: `medium` reasoning, a context of 65,536 tokens and flow control |
| Use | Chat and demonstrations of AI-assisted software development, also with approved coding assistants in an IDE |
| Audience | The group `ai-developers`, with [6,000 tokens a minute](../model-publication/README.md#developer-access) for each person, and [200,000 for a coding assistant](../model-publication/README.md#coding-assistants) |

- **Not included** — Real users or real data, where the [exception for uncounted usage](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) ends.
- **Known when deciding** — The coding score meets the threshold although an estimated 22 cut problems count as unsolved. It does not measure the full ability of the model. The owner confirmed the approval with this in mind. Also, the order under load is not shown, and the GPU is [not on the tested list](#limitations) for this model.
- **Lightspeed, in one demo only** — On 2026-12-29 the owner allowed `ai-admin` and `ai-developer` to use OpenShift Lightspeed with this model in the [AI Ops demo](../../../../demos/ai-ops/README.md). That is no promotion for cluster operations, which stays unapproved.
- **A new decision is needed** for another artifact, a material change of the configuration, another use or a wider audience.

Advanced security evaluation is [later solution work](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) and not part of this.

#### What ran at the qualification

Read from the running pod and its machine on 2026-12-28. The pod started before the qualification and has run since. A [new deployment](../../../../deployment/README.md#who-gets-access-at-stage-10) is compared with these values.

| | Value |
| --- | --- |
| Model | `modelcar-redhatai-qwen3-8-27b-nvfp4@sha256:302ea228a61d6338cea42dbc224928763adb62d8b27b23b887a5cdcd1481688e` |
| vLLM | `vllm-cuda-rhel9@sha256:dd52343af134f3cd55b95c699e4ce8a7fe3cdf5ceb7d4117259c8aa34603e35d` |
| Scheduler | `odh-llm-d-router-endpoint-picker-rhel9@sha256:10b03b6e5ffc607f5c843119ba04a5747872600a09e0cc551cafd7b2bdbc97e6` |
| GPU | One `NVIDIA-RTX-PRO-6000-Blackwell-Server-Edition` in a `g7e.2xlarge`, driver 595.112.07 |

OpenShift AI chooses the images of vLLM and the scheduler, so another build of the product can bring others.

#### Where the evidence is

The runs were in MLflow on the reference cluster, experiment `qwen3-8-27b-qualification`. **That cluster is gone, and its MLflow with it.** This page holds the results and the decision, and a private copy holds the raw evidence. The IDs below name the runs in that copy. The tags `promotion_decision`, `promotion_decided_by`, `promotion_decided_on` and `promotion_scope` link the decision to the runs of the approved candidate. These runs also carry the digest and both revisions.

| Run on 2026-12-28 | MLflow run | Decision tagged |
| --- | --- | --- |
| Eight requests at a time | `2433b99666074d609cfb03ecc957b1cf` | Yes |
| Coding | `bd9933ca3a84457fbd341f3faa3fd846` | Yes |
| AIME 2025 | `648b07ea5ca84f55a2be15880523035b` | No, a reference only |
| MATH-500 | `0c35e1c2e942420ea1b94a54a9ad651b` | No, a reference only |

- **Private copy** — The owner’s workstation holds an export of 2026-12-28 outside Git: the original reports, all runs with their tags, the settings of the evaluation jobs and the raw counters. Prometheus deletes the counters after seven days.
- **Later comparison** — Its answers, reports and counters are in a [second private copy](../qwen3-8-27b-fp8/README.md#where-the-evidence-is) of 2026-12-30.
- **Tags are no signature** — Anyone with write access to the experiment could change them. The decision above, with its history in Git, is authoritative.
- **Missing** — No report names single problems or holds the answers of the capability tests.
- **Runs that never end** — EvalHub also creates one run for each job, which stays **Running** in MLflow, also in the copy. It holds no result. Use the runs in the table.

**On a new cluster** MLflow starts empty, and that is correct. Present these results as what they are: *measured on the previous cluster on 2026-12-28, with the same artifact and configuration*. Show the tables above and the dated visuals of the [walkthrough](../../../../demos/models-as-a-service/README.md). Do not copy runs or decision tags into the new MLflow, because they would look as if they had happened there. What the new cluster proves itself are its functional tests, with their own date and revision.

## Dependencies

[Inference services](../../cluster-configs/hardware-profiles/README.md) and the [registry](../../components/model-registry/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan openshift-ai-foundation
```

```bash
./deployment/deploy.sh apply openshift-ai-foundation
```

This registers the model but starts no GPU. Resume [GPU capacity](../../cluster-configs/gpu-workers/README.md#operations) after its cost is approved.

## Verify

```bash
./deployment/deploy.sh validate --component platform-model-qwen3-8-27b
```

The [shared validation](../../../../deployment/README.md#validate) checks the model itself. Paused capacity is pending. A [step of its own](../../../../deployment/lib/platform/models.sh) adds what the status of the model does not say: whether its registry link names the entry with this artifact, whether its pod is Ready on the approved GPU worker and whether Kueue admitted it through the GPU queue. Who may call the model is shown elsewhere. The [boundaries of the demo users](../../cluster-configs/users-and-projects/README.md#verify) include it, and [model publication](../model-publication/README.md#verify) checks the policies of MaaS. Once the model runs, the [functional test](../../../../deployment/tests/functional/platform-model-qwen3-8-27b.sh) follows the gateway that the model names. It proves that the model gives a visible answer, streams it, reports its token usage and calls a tool. What the model only thinks does not count as an answer, and an answer that was cut off counts as pending. On the gateway of the Foundation the test also proves that callers without permission are refused. On the gateway of MaaS it uses an API key, and the tests of [MaaS](../../components/models-as-a-service/README.md#verify) and of the publication prove the refusals.

```bash
./deployment/deploy.sh test --component platform-model-qwen3-8-27b
```

## Operations

- **Pause and resume** — Use the command [gpu](../../../../deployment/README.md#pause-and-resume-the-gpu). It stops the model before it removes the machine.
- **Start** — On 2026-12-25 the model was ready 3.5 minutes after its containers started. A new machine first pulls about 25 GB, which took about 20 minutes. Kueue [starts the pod again](../../components/redhat-build-of-kueue/README.md) if all of this takes more than 30 minutes. Red Hat says [not to change the probe limits](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-advanced_inference_settings). If the pod restarts while it still loads, report that before changing one.
- **Ready too early** — OpenShift AI reports the model as Ready while its only pod still loads. The validation checks the pod as well.
- **Change the artifact** — Register a new version first, then change the digest here. Never replace the model silently.

## Recovery and removal

An interrupted deployment continues with the same command. The model stores nothing, so a rebuild needs only Git, the registry and access to `registry.redhat.io`. To go back, restore the earlier digest in Git.

Removal needs owner approval. Delete the Application and the model, then keep the registry entry as a record.

## Product alignment

**OpenShift AI 3.6** · Reviewed 2026-12-25

[platform-model-qwen3-8-27b ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Artifact | [Red Hat catalog](https://catalog.redhat.com/) | `rhai/modelcar-redhatai-qwen3-8-27b-nvfp4`, published 2026-10-08 under Apache 2.0. Needs OpenShift AI 3.5 or later and vLLM 0.24 or later. | Live, 2026-12-25. The cluster pulled the pinned digest, and the registry entry names it. The catalog entry is part of the [walkthrough](../../../../demos/enterprise-ai-platform/README.md#step-4--follow-one-model-through-ai-hub). | Aligned |
| Hardware | Red Hat’s model card | **Deviation QWEN-1.** Validated on A100, H100, H200 and MI300X, not on the RTX PRO 6000. | Live, 2026-12-25. The functional test passes on this GPU. Speed and coding quality were [measured](#qualification) on 2026-12-26. | Deviation |
| Serving | [Distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) | The supported runtime without a custom image. | Live, 2026-12-25. The log names vLLM 0.31.0, above the minimum. | Aligned |
| AI asset endpoint | [Playground setup](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground) asks for a model that is available as an AI asset endpoint and describes only the option in the deployment wizard. | The label `opendatahub.io/genai-asset`, which the wizard sets, as the [source for 3.6](https://github.com/red-hat-data-services/odh-dashboard/tree/rhoai-3.6/packages/gen-ai) shows. | Live, 2026-12-25. Adding the label did not restart the pod, `ai-admin` found the model and used it in a Playground, and `ai-developer` does not see its project. | Pending |
| Flow control | [Configure flow control](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-configure_flow_control) | The product default of 3.6.0 with the feature gate `flowControl` and the documented detector. Both API versions in Red Hat’s examples, `llm-d.ai/v1alpha1` and `v1`, name the same kind. We use `v1`, as the installed default does. | [Three questions](../model-publication/README.md#operations): priority configured, requests classified by the scheduler, order changed under load | Live, 2026-12-28 at `ea7e8a9`. The first two are answered. The third needs its own approval. |
| Start | [vLLM arguments](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/reference-vllm_serve_help) and [their use with llm-d](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-vllm_configuration) | `--no-enable-flashinfer-autotune`, because the default tuning outlasts the startup probe. | Live, 2026-12-25. The model starts within the default probe. | Aligned |
| Reasoning effort | [`--default-chat-template-kwargs`](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/reference-vllm_serve_help) takes JSON or single keys | One key, `reasoning_effort=medium`. The levels come from the model, not from vLLM. | Live, 2026-12-28 at `ea7e8a9`. The prompt of an ordinary request had the length of `medium`, and a request could choose `xhigh` and `low`. | Aligned |

## Limitations

- **MAAS-1, approved by the owner on 2026-12-26** — In stage 10 three rules of our own replace those of OpenShift AI in the route of the model. It affects `models-as-a-service` only.
  - **Why** — Red Hat documents which endpoints it [does not count](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference), but no setting that closes them. The API of `LLMInferenceService` has a field for own rules, which we use. Red Hat’s guides do not describe it.
  - **What stays open** — `POST` to `/v1/chat/completions`, and `GET` for the health, which GuideLLM reads before a benchmark. The two base addresses also answer with the health. They must stay, because OpenShift AI [publishes the shortest path](https://github.com/red-hat-data-services/kserve/tree/rhoai-3.6/pkg/controller) of the route as the address of the model.
  - **On an upgrade** — A new release can change its own rules, and ours do not follow. Compare them, then run the functional tests of this component and of [model publication](../model-publication/README.md#verify).
  - **Way back and end** — Remove `route` from [gateway.yaml](overlays/maas/gateway.yaml) to return to the rules of the product, but only without consumers, because that opens the uncounted endpoints. Remove it for good once MaaS counts every endpoint or can close them itself.
- **Priority is hard to see here** — The gateway passes [eight requests at a time for each of its pods](../../components/redhat-connectivity-link/README.md#limitations), so at most about 16 reach the model. In the benchmarks some of them waited for up to half a second, all with the same priority. Only long contexts would fill its cache. The order of requests therefore stays unproven until a [test with a lower threshold](../../../../BACKLOG.md#task-006-models-as-a-service).
- **A copy of a product default** — An inline scheduler configuration [replaces the default](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-flow_control_overview) instead of adding to it. A new release can change the default, and our copy does not follow. Compare both on every upgrade, or remove the file to return to the default.
- **QWEN-1, approved by the owner on 2026-12-24 in Task 005** — The GPU is not on Red Hat’s validated list for this model. It affects the Foundation profile. Speed and quality may differ, and support may ask for a validated GPU. The [qualification](#qualification) measured both here. Review it when the model card adds this GPU, or if the model fails.
- The context is limited to 65,536 tokens, a cautious start. The model supports more. Prompts of 32,000 tokens were [measured](../qwen3-8-27b-fp8/README.md#speed) on 2026-12-29, longer ones were not.
- The cache and memory settings from the earlier project were left out. Each one returns only if a measurement shows a need.
- **No kernel tuning, approved by the owner on 2026-12-25** — By default vLLM first tunes its FP4 kernels. On this GPU that outlasted the startup probe of ten minutes, and the log reported failed GPU memory allocations. vLLM saves the result only at the end, so every restart began again. Without tuning vLLM chooses kernels by fixed rules, which its source says may be significantly slower. The [qualification](#qualification) measured the speed without it. Check again when OpenShift AI brings a newer vLLM.
- Registry labels link the model for people. OpenShift AI does not yet enforce the link for llm-d.
