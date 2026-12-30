# Model evaluation and selection

**Audience** — AI platform owners, platform engineers and the teams that choose a model.

**Status** — Recorded comparison. [Steps 2, 3 and 8](#what-is-live-on-a-new-cluster) can also use live pages.

## Why this matters

Our developers already share a coding model. They want code that passes their tests and quick replies when the whole team is working.

The FP8 version of Qwen used 6 GiB more GPU memory for its weights. **What improvement would justify switching to FP8?**

The platform team used EvalHub in Red Hat OpenShift AI for speed tests. We also ran coding tests directly and compared the results in MLflow. Which scores can we trust?

## What you'll do

Compare two versions of Qwen on the same GPU type. See which one was faster, question a surprising coding score and decide which version you would keep.

The [Models-as-a-Service walkthrough](../models-as-a-service/README.md#step-2--measure-inference-performance) asks whether one model is good enough for developers. This one asks which of two to run.

## Before you begin

- **Time** — Allow 10 to 15 minutes. Use the [recorded results](#what-is-live-on-a-new-cluster). A single coding run can take hours.
- **Identity** — For the live steps, `ai-admin` in a [private session](../README.md#visuals-and-live-evidence) with dark mode. Only administrators can [run evaluations](../../gitops/platform/components/evalhub/README.md#architecture) in `model-evaluation`.
- **Starting state** — The profile `openshift-ai-foundation` is enough. The walkthrough needs no GPU and no finished run.
- **Preview** — The pages under **Evaluations** are a Technology Preview. The service behind them, EvalHub, is generally available.
- **Data** — The speed tests send synthetic text. The other tests use public problems, which the job downloads from the internet. The models run on our cluster, so no answer goes to an outside service.
- **Results** — Measured from 2026-12-28 to 2026-12-30. The [scorecard](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#results-2026-12-30) names the deployed revision of each configuration.
- **Visuals** — Captured as `ai-admin` with `main` at `ccd096e` on 2026-12-29 for steps 1 to 4, and at `06b51d7` on 2026-12-30 for steps 5 to 8.
- **Start nothing** — Open forms and cancel them. A new run would use the GPU that developers share.

### What is live on a new cluster

| Step | Show | Why |
| --- | --- | --- |
| 2, 3 | Live, or the recordings | The gallery and the forms come with EvalHub |
| 8 | Live, or the screenshot | The deployment registers the approved version again, from Git |
| 1, 4, 5, 6, 7 | **Only the screenshots and tables** | They show the [FP8 candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md) and runs that a new cluster does not have |

Tell the audience when the team measured each result. On a new cluster, **Runs** and **Experiments** start empty. Leave them empty. The team keeps the original reports and answers in a [private copy](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#where-the-evidence-is).

Rehearse the live pages first. We have yet to try this mix of live pages and recordings on an empty cluster.

## Step 1 — Meet the candidates

1. Show the recorded **AI hub → Models → Deployments** view for **Private models**.
2. Find **Qwen3.8 27B** (NVFP4) and **Qwen3.8 27B FP8, candidate**.
3. Compare the memory each version used for its weights.

Quantization reduces the precision of the numbers in a model to save memory. Both versions have 27 billion parameters.

| | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Format | NVFP4, a mix of 4 and 8 bits | FP8, 8 bits |
| Weights in GPU memory | 22.5 GiB | 28.5 GiB |
| Who could call it | Developers | Evaluators only |

**What you should see** — In the recording, both versions show **Ready**. FP8 shows **No hardware profile**. Its [separate queue](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#architecture) kept it on its own GPU. A fresh deployment lists only NVFP4.

![In Private models, ai-admin sees Qwen3.8 27B and the FP8 candidate, both Ready.](media/candidates.jpg)

## Step 2 — Choose what to evaluate

Imagine eight developers asking for help at once. How long do they wait? How often does the first solution pass the tests? Choose benchmarks for both questions.

1. As `ai-admin`, open **Develop & train → Evaluations**. Select `model-evaluation`.
2. In **Gallery**, find the collections Red Hat curated. The recording predates our [experimental](../../gitops/platform/components/evalhub/README.md#limitations) **Software v1** collection.
3. Open **Benchmark collections**. Choose **Explore** beside **Browse all benchmarks**.
4. Search for `aime25`. Find the metric on the card.

| Question | Test | Tool |
| --- | --- | --- |
| How fast is it, alone and with a team? | Fixed number of simultaneous requests | GuideLLM |
| Can it reason? | AIME 2025. MATH-500 serves as an example of a scoring error | LightEval |
| Can it write code that works? | LiveCodeBench v6 for contest problems, BigCodeBench for everyday Python | LightEval, Inspect AI |

**What you should see** — Each card names its tool and its metric. On 2026-12-29 the list had 202 benchmarks. `pass@1` means that the first answer counts.

<details>
<summary>From the curated Gallery to a single benchmark · 12 seconds</summary>

![In model-evaluation, ai-admin opens the Gallery, goes to Browse all benchmarks and finds Aime 2025 with the metric pass@1.](media/choose-benchmarks.gif)

</details>

## Step 3 — Set up a fair speed test

What would you keep the same if you wanted to compare speed?

1. In the benchmark list, select **Framework → GuideLLM**.
2. On **Fixed concurrency stress test**, choose **Select benchmark**.
3. Show the fields for the MLflow experiment and model. Open **Benchmark parameters**.
4. Leave the model field empty. Choose **Cancel**.

**What you should see** — The form accepts the workload as JSON. With no model selected, **Start evaluation run** stays disabled.

<details>
<summary>Follow the form of a GuideLLM test without starting it · 12 seconds</summary>

![ai-admin filters by GuideLLM, opens the form of Fixed concurrency stress test and shows the field for its parameters.](media/speed-test-setup.gif)

</details>

Our [benchmark definitions](../../gitops/platform/components/evalhub/README.md#architecture) gave both versions the same workload. Each request used a 2,000-token prompt and a 256-token answer. We tested 1, 8 and 16 users. We tested longer prompts separately.

## Step 4 — Which version was faster for eight users?

1. Show the recorded [**Compare**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_compare_evaluation_runs) view for **Latency with eight users**.
2. Under **Metrics**, find `output_tokens_per_second`. Read FP8 on the left and NVFP4 on the right.
3. Compare the time users waited for a reply. At least 95% of completed requests finished within the P95 time.

| Eight users | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Tokens per second for all users | 308 | 268 |
| Response time (P95) | 6.8 s | 7.7 s |
| GPU cost for a million generated tokens | $3.03 | $3.48 |
| Requests: finished, failed, still running at the end | 217, 0, 7 | 185, 0, 7 |

**What you should see** — NVFP4 delivered 308 tokens per second across eight users. FP8 delivered 268. NVFP4 generated about 15% more tokens per second. Its lead with one user was 7–10%.

![Compare runs shows 268.1 output tokens per second for the FP8 candidate on the left and 308.3 for Qwen3.8 27B on the right.](media/compare-speed.jpg)

**Watch the units** — **Runs** displayed 308%. The unit here is tokens per second. This fixed-length test measures generation speed. A developer’s task can take longer.

<details>
<summary>How to read the comparison</summary>

The MLflow run IDs start with `d68f4a8` for NVFP4 and `c277b7b` for FP8. Both runs used the same GPU type, deployment revision `c5fbb14` and benchmark revision. Their model digests differed.

A green **Pass** refers to the benchmark’s default threshold. Check [our criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) separately. The [comparison](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_comparison_limitations) leaves the interpretation to you. Higher throughput and lower latency are better here.

</details>

## Step 5 — Test the reasoning

AIME 2025 has 30 competition math problems. Each answer is a whole number. How much would you trust the score?

1. Show the recorded run `s1234-qwen3-8-27b-aime25` in **Develop & train → Experiments**, experiment `qwen3-8-27b-qualification`.
2. Compare `solved` with `problems`.
3. Find the tag `evaluation_path`. It tells you how we ran the test.

| Problems solved | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| AIME 2025, `medium` effort, two runs of 30 | 26 and 25 | 28 and 28 |
| AIME 2025, `xhigh` effort, one run of 30 | 29 | 28 |

**What you should see** — NVFP4 solved 26 of 30 in this run. The tag reads **direct run, not through EvalHub**. FP8 led by five across the two `medium` runs. NVFP4 led by one at `xhigh`. These results give us too little evidence to pick a winner.

![The run s1234-qwen3-8-27b-aime25 shows 26 of 30 problems solved and the tag direct run, not through EvalHub.](media/reasoning-run.jpg)

**Can the scorer get it wrong?** In MATH-500, a question asked which curve an equation describes. Both models gave this correct answer. Both scored zero.

```text
ANSWER: ellipse
```

LightEval expected `$` signs or a box around the word. Each model scored 86 out of 100. The formatting affected 12 of 100 problems for each model. We added the formatting and rescored the same answers. Each model scored 98. We kept both scores and [retired this routine test](../../gitops/platform/components/evalhub/README.md#limitations).

**Ask the team** — Would you have opened the individual answers? Let’s try that with code.

<details>
<summary>Why the AIME run appears in Experiments</summary>

Our EvalHub requests timed out after five minutes. We ran LightEval directly through the same gateway and recorded the results in MLflow. The runs appear under **Experiments** only. Red Hat’s [model card](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4) uses 65,536 tokens per answer and eight runs. We used 60,000 tokens and two runs at `medium`.

</details>

## Step 6 — How did 30 correct answers become 41?

LiveCodeBench runs generated programs against hidden tests. We gave Qwen 50 problems. How many did it solve?

1. Show the recorded MLflow run `s1234-qwen3-8-27b-lcb`.
2. Find `solved`. The original checker counted **30** correct programs.
3. Find `solved_repaired`. Our checker counted **41**.

**What you should see** — One run has two scores. Qwen generated no new code between them.

![The run s1234-qwen3-8-27b-lcb shows 30 problems solved as shipped, 41 with the repaired checker, and 50 problems.](media/coding-run.jpg)

**Ask the team** — What changed?

The original checker rejected programs that read input in [one common way](../../gitops/platform/components/evalhub/README.md#limitations). We corrected that check and scored the same answers again. The second score is our own calculation.

| Problems solved, of 50 | Qwen3.8 27B | Candidate | Kind of score |
| --- | --- | --- | --- |
| At most 11,000 tokens for an answer | 23 | 21 | Run by EvalHub |
| At most 60,000 tokens | 30 | 30 | Direct run |
| The same answers with the repaired checker | 41 | 42 | Rescored by us |

After rescoring, FP8 led by one problem. Would one extra solution in a sample of 50 convince you to switch?

<details>
<summary>Answer limits, retries and a second coding benchmark</summary>

- **11,000 tokens** — LightEval retried empty responses. NVFP4 hit the limit on 55 of 83 requests. FP8 hit it on 52 of 77. We kept no individual answers from these runs, so we cannot separate checker errors from incomplete programs.
- **60,000 tokens** — Four NVFP4 answers and five FP8 answers still hit the limit. The models had different context limits for quality tests, 65,536 for NVFP4 and 262,144 for FP8.
- **BigCodeBench** — In two direct runs of 100 Python problems, NVFP4 solved 138 of 200 and FP8 solved 134. No answer hit the limit. We retried six NVFP4 requests after gateway failures. Our [sample](../../gitops/platform/components/evalhub/README.md#limitations) included only problems that ran in the supplied image. Avoid comparisons with published scores.

</details>

We found no convincing quality advantage. The two versions could still differ on other tasks.

## Step 7 — Change one setting at a time

Could we make FP8 faster without changing the model? We tried two changes on the candidate GPU.

1. Show the recorded runs `c277b7b` and `41cc188` from `qwen3-8-27b-fp8-qualification`.
2. Find `output_tokens_per_second`. Use the middle column below to see which change helped.

| Candidate, eight users | Run `c277b7b` | Run `2b7d3b4` | Run `41cc188` |
| --- | --- | --- | --- |
| Longest context allowed | 65,536 tokens | **262,144 tokens** | 262,144 tokens |
| Guessing ahead (MTP) | Off | Off | **On** |
| Tokens per second for all users | 268 | 268 | **430** |
| Response time (P95) | 7.7 s | 7.7 s | **5.4 s** |
| Pause between two outputs (P95), at most 30 ms allowed | 24 ms | 24 ms | **120 ms, failed** |
| Requests: finished, failed, still running at the end | 185, 0, 7 | 185, 0, 7 | 285, 2, 7 |

**What you should see** — The screenshot compares the first and last runs. Raising the context limit alone left throughput unchanged. Multi-token prediction (MTP) increased throughput by about 60% on this test.

![Compare Runs shows 429.6 output tokens per second with MTP and a longer context on the left and 268.1 without on the right.](media/compare-tuning.jpg)

**Ask the team** — Would you accept a faster answer if the text arrived in bursts?

MTP proposes up to three tokens and checks them together. Average time per token fell from 25 to 17 ms. The P95 pause between outputs rose to 120 ms. Our limit was 30 ms.

**Our assistants need tools.** For OpenShift AI 3.6, Red Hat recommends disabling MTP for tool workloads. It [has not validated this combination](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-troubleshooting_tool_calling_for_llmd). The model card shows both together. Follow the product guidance for your release.

<details>
<summary>What the other tests showed</summary>

- **Long context** — Our speed test used 2,000-token prompts. Finding a fact in 251,000 tokens took over a minute.
- **Reasoning effort** — In everyday coding, NVFP4 at `xhigh` used six times as many tokens as `medium`. It solved 67 of 100 problems with two unfinished answers. The `medium` runs scored 68 and 70.
- **Tool calls** — FP8 with MTP copied the text exactly in 20 of 20 requests. NVFP4 without MTP did so in 19. Its other reply was readable but different. This small sample cannot establish product support or rank the models.

</details>

## Step 8 — Select the model

1. Open the [rules for the decision](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#rules-for-the-decision). They were set before the first run.
2. Compare speed, quality, cost and context with these rules in the [scorecard](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#results-2026-12-30). Name what was not measured.
3. Open **AI hub → Models → Registry**, then the version `2026-10-08` of `qwen3-8-27b`. It names the exact artifact that a person approved.

| Rule | What we found for the candidate |
| --- | --- |
| Faster under equal conditions? | No, 13% slower |
| Better answers? | No meaningful difference demonstrated |
| Faster with the best settings we tried? | Yes, but with a setting that Red Hat advises against for tools |
| All minimum criteria met with these settings? | No. The pause between outputs failed, and LiveCodeBench was not run |

**What you should see** — The registry shows version `2026-10-08` of `qwen3-8-27b` and its artifact location.

![demo-registry shows version 2026-10-08 of qwen3-8-27b, quantized to NVFP4, with the address of its artifact.](media/approved-version.jpg)

**Ask the team** — Would you switch? What evidence would change your mind?

On 2026-12-30 the owner kept NVFP4 with `medium` reasoning, a 65,536-token context and MTP off. The owner [declined to promote FP8](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#decision-2026-12-30).

## Wrap-up

Would you spend the extra 6 GiB? NVFP4 was faster under equal conditions. FP8 showed no clear quality advantage. Its fastest configuration missed our limit for pauses between outputs.

We never tested NVFP4 with MTP. The speed advantage we saw with MTP applies only to the FP8 runs we compared. Samples of 50 or 100 problems can miss small differences. Our own code may present different challenges. We didn’t measure how long developers took to finish a change.

Leave the evaluations and model unchanged. Close the session.

## References

- The Red Hat Blog asks [when lower precision is enough](https://www.redhat.com/en/blog/when-less-more-why-less-precision-and-fewer-parameters-carry-enterprise-ai). Its examples use other models. The figures here come from our Qwen runs.
- Red Hat Developer explains [how EvalHub keeps benchmark runs reproducible](https://developers.redhat.com/articles/2026/05/19/evalhub-because-looks-good-me-isnt-benchmark). Steps 5 and 6 also show results we recorded directly in MLflow.
- Evidence for [Qwen3.8 27B](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) and the [candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md), and the [limits of EvalHub](../../gitops/platform/components/evalhub/README.md#limitations)
- Red Hat OpenShift AI 3.6 [evaluations in the dashboard](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_use_the_dashboard_to_evaluate_your_system) and [MLflow experiments](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-track_and_compare_mlflow_experiments)
- Red Hat’s model card for [Qwen3.8-27B-NVFP4](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4)

## Next demo

The owner [approved NVFP4](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) on 2026-12-28. The comparison left that decision in place. [Models-as-a-Service](../models-as-a-service/README.md#step-4--review-the-decision-to-approve-and-publish-qwen) shows how developers gained access and what budget they received.
