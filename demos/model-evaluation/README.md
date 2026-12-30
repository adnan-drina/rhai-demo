# Model evaluation and selection

**Who this is for** — AI platform owners, platform engineers and the teams that choose a model.

## Why this matters

Your developers need correct code and fast replies when the whole team is working. You have two versions of Qwen. The FP8 version needs 6 GiB more GPU memory for its weights.

**What improvement would justify switching to FP8?**

A convincing answer to one prompt tells you little about the next hundred. Your team needs evidence that the model can handle both the workload and the coding tasks.

## What you'll do

Compare how fast two versions of Qwen respond to eight simultaneous requests on the same GPU type. Investigate a coding score that changed without a single new answer. Then decide which version you’d keep.

## How it works

The team ran two kinds of tests. Follow each result back to the tool that produced it.

| Component | What it did in this comparison |
| --- | --- |
| [EvalHub](../../gitops/platform/components/evalhub/README.md) and GuideLLM | EvalHub ran the speed tests. GuideLLM sent simultaneous requests and measured response times. |
| LightEval and Inspect AI | The team ran coding tests outside EvalHub. LightEval ran LiveCodeBench. The [Inspect AI image](../../gitops/platform/components/evalhub/README.md#limitations) ran a sample of BigCodeBench tasks. |
| [MLflow](../../gitops/platform/components/mlflow/README.md) | MLflow recorded the results so you can compare runs and check how the team scored the answers. |

## Before you begin

- **Reading along?** The screenshots and tables cover all eight steps. You don’t need a cluster or GPU. The [scorecard](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#results-2026-12-30) identifies each configuration measured on December 28–30, 2026.
- **Trying it yourself?** Use the Foundation profile. Sign in to OpenShift AI as `ai-admin` for the [live steps](#what-is-live-on-a-new-cluster). The **Evaluations** pages are a Technology Preview. EvalHub itself is generally available.
- **Leave the runs unchanged.** Only administrators can [start evaluations](../../gitops/platform/components/evalhub/README.md#architecture) in `model-evaluation`. Cancel the form in step 3. A coding run can occupy a shared GPU for hours.

The speed tests used synthetic text. The other tests downloaded public problems from the internet. Both models generated answers on the cluster.

### What is live on a new cluster

| Steps | What you can explore |
| --- | --- |
| 2 and 3 | Open the Gallery and inspect the speed test form, or follow the recordings. |
| 8 | Find the approved version in the registry, or use the screenshot. |
| 1 and 4–7 | Use the recorded results. The [FP8 candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md) and its past runs are absent from a fresh deployment. |

On a new cluster, **Runs** and **Experiments** start empty. The [original reports and answers](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#where-the-evidence-is) stay private. If a page differs, use the recording for that step.

## Step 1 — Meet the candidates

Both versions have 27 billion parameters. Quantization reduces the precision of the numbers that represent the model’s weights. How much GPU memory does each version need?

1. In the screenshot of **AI hub → Models → Deployments**, find **Private models**.
2. Locate **Qwen3.8 27B** (NVFP4) and **Qwen3.8 27B FP8, candidate**.
3. Compare their weight sizes in the table.

| | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Format | NVFP4, a mix of 4 and 8 bits | FP8, 8 bits |
| Weights in GPU memory | 22.5 GiB | 28.5 GiB |
| Who could call it | Developers | Evaluators only |

**What you should see** — In the recording, both versions show **Ready**. FP8 shows **No hardware profile**. Its [separate queue](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#architecture) kept it on its own GPU. A fresh deployment lists only NVFP4.

![In Private models, ai-admin sees Qwen3.8 27B and the FP8 candidate, both Ready.](media/candidates.jpg)

## Step 2 — Choose what to evaluate

How quickly does the model reply? How often does its first solution pass the tests? Each question needs a different benchmark.

[EvalHub](https://developers.redhat.com/articles/2026/05/19/evalhub-because-looks-good-me-isnt-benchmark) brings tests from several tools into OpenShift AI. The Gallery groups related tests into collections. Open an individual benchmark to see what it measures.

1. As `ai-admin`, open **Develop & train → Evaluations**. Select `model-evaluation`.
2. In **Gallery**, find the collections curated by Red Hat. You may also see the [experimental **Software v1** collection](../../gitops/platform/components/evalhub/README.md#limitations), added after the recording.
3. Open **Benchmark collections**. Choose **Explore** beside **Browse all benchmarks**.
4. Search for `aime25`. Find the metric on the card.

| Question | Test | Tool |
| --- | --- | --- |
| How fast is it, alone and with a team? | Fixed number of simultaneous requests | GuideLLM |
| Can it reason? | AIME 2025. MATH-500 serves as an example of a scoring error | LightEval |
| Can it write code that works? | LiveCodeBench v6 for contest problems, BigCodeBench for everyday Python | LightEval, Inspect AI |

**What you should see** — The AIME 2025 card lists `pass@1`. This metric counts problems solved on the first attempt. The recording shows 202 benchmarks. Your catalog may differ.

![In model-evaluation, ai-admin opens the Gallery, goes to Browse all benchmarks and finds Aime 2025 with the metric pass@1.](media/choose-benchmarks.gif)

*From the curated Gallery to a single benchmark · 12 seconds*

## Step 3 — Set up a fair speed test

[GuideLLM](https://developers.redhat.com/articles/2025/06/20/guidellm-evaluate-llm-deployments-real-world-inference) sends requests to a model and measures how quickly it replies. To compare the two versions fairly, keep the prompt length, answer length and number of simultaneous requests the same.

1. In the benchmark list, select **Framework → GuideLLM**.
2. On **Fixed concurrency stress test**, choose **Select benchmark**.
3. Find the MLflow experiment and model fields. An experiment groups related runs so you can compare their settings and scores. Open **Benchmark parameters**.
4. Leave the model field empty. Choose **Cancel**.

**What you should see** — The form accepts the workload as JSON. With no model selected, **Start evaluation run** stays disabled.

![ai-admin filters by GuideLLM, opens the form of Fixed concurrency stress test and shows the field for its parameters.](media/speed-test-setup.gif)

*Explore a GuideLLM test without starting it · 12 seconds*

The [benchmark definitions](../../gitops/platform/components/evalhub/README.md#architecture) kept prompt length at 2,000 tokens and answer length at 256. The tests varied concurrency across 1, 8 and 16 users. Longer prompts ran separately.

## Step 4 — Which version was faster for eight users?

1. In the screenshot, locate the [**Compare**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_compare_evaluation_runs) view for **Latency with eight users**.
2. Under **Metrics**, find `output_tokens_per_second`. Read FP8 on the left and NVFP4 on the right.
3. In the table, compare the response times. At least 95% of completed requests finished within the P95 time.

| Eight users | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Tokens per second for all users | 308 | 268 |
| Response time (P95) | 6.8 s | 7.7 s |
| GPU cost for a million generated tokens | $3.03 | $3.48 |
| Requests completed, failed and still running at the end | 217, 0, 7 | 185, 0, 7 |

**What you should see** — Across eight users, NVFP4 delivered 308 tokens per second against 268 for FP8. That’s about 15% more throughput. Its lead with one user was 7–10%.

![Compare runs shows 268.1 output tokens per second for the FP8 candidate on the left and 308.3 for Qwen3.8 27B on the right.](media/compare-speed.jpg)

**Check the units.** The **Runs** page displayed 308%. The metric measures tokens per second. These results tell you how fast the model generated a fixed number of tokens. A complete coding task may take longer.

The paired MLflow runs `d68f4a8` (NVFP4) and `c277b7b` (FP8) used the same GPU type, serving revision `c5fbb14` and benchmark revision. Each lasted 180 seconds. The table counts incomplete requests separately.

A green **Pass** reflects the benchmark’s default threshold. Compare the [metrics](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_comparison_limitations) against the [selection criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) for your application.

## Step 5 — Test the reasoning

AIME 2025 has 30 competition math problems. LightEval checks each model answer against the expected whole number. What happens if the model gives the right answer in a format the checker misses?

1. In the screenshot from **Develop & train → Experiments**, locate run `s1234-qwen3-8-27b-aime25` in `qwen3-8-27b-qualification`.
2. Compare `solved` with `problems`.
3. Read the `evaluation_path` tag. Did EvalHub run this test?

| Problems solved | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| AIME 2025, `medium` effort, two runs of 30 | 26 and 25 | 28 and 28 |
| AIME 2025, `xhigh` effort, one run of 30 | 29 | 28 |

**What you should see** — NVFP4 solved 26 of 30 in this run. The tag reads **direct run, not through EvalHub**. FP8 led by five across the two `medium` runs. NVFP4 led by one at `xhigh`. These results give us too little evidence to pick a winner.

![The run s1234-qwen3-8-27b-aime25 shows 26 of 30 problems solved and the tag direct run, not through EvalHub.](media/reasoning-run.jpg)

**Can the scorer get it wrong?** In MATH-500, a question asked which curve an equation describes. Both models gave the correct answer below. Neither got credit for this problem.

```text
ANSWER: ellipse
```

LightEval expected `$` signs or a box around the word. Each model scored 86 out of 100. After correcting the formatting of 12 answers per model, the team rescored the same outputs. Each scored 98. The team kept both scores and [retired this routine test](../../gitops/platform/components/evalhub/README.md#limitations).

**Why is this run in Experiments?** EvalHub requests timed out after five minutes. The team ran LightEval through the same gateway and recorded the results in MLflow. You’ll find these runs only under **Experiments**. Red Hat’s [model card](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4) reports eight AIME runs with a 65,536-token answer limit. This comparison used two runs at `medium` with a 60,000-token limit.

## Step 6 — How did 30 correct answers become 41?

LiveCodeBench v6 runs generated programs against hidden tests. Check how two scorers judged the same 50 answers.

1. In the screenshot, look for the MLflow run named `s1234-qwen3-8-27b-lcb`.
2. Find `solved`. The original checker counted **30** correct programs.
3. Compare that with `solved_repaired`. The project’s revised checker counted **41**.

**What you should see** — One run has two scores. Qwen generated no new code between them.

![The run s1234-qwen3-8-27b-lcb shows 30 problems solved as shipped, 41 with the repaired checker, and 50 problems.](media/coding-run.jpg)

**Why did the score change?** The original checker rejected programs that read input in [one common way](../../gitops/platform/components/evalhub/README.md#limitations). The team revised the checker and rescored the answers. Compare scores within each row. The original and revised scores use different rules.

| Problems solved, of 50 | Qwen3.8 27B | Candidate | Kind of score |
| --- | --- | --- | --- |
| At most 11,000 tokens for an answer | 23 | 21 | Run by EvalHub |
| At most 60,000 tokens | 30 | 30 | Direct run |
| The same answers with the repaired checker | 41 | 42 | Project rescore |

**Which scores can you use?**

- **11,000 tokens** — Inconclusive. Including retries, 55 of 83 NVFP4 requests and 52 of 77 FP8 requests hit the limit. The team kept no individual answers to distinguish scoring errors from incomplete programs.
- **60,000 tokens** — Four NVFP4 answers and five FP8 answers hit the limit and counted as unsolved. The quality tests used different total contexts, 65,536 tokens for NVFP4 and 262,144 for FP8.
- **BigCodeBench** — The team used the Inspect AI image to run Python tasks against tests. On 100 problems with two seeds, NVFP4 solved 138 of 200 and FP8 solved 134. No answer hit the limit. The team retried six NVFP4 requests after gateway failures. The [sample](../../gitops/platform/components/evalhub/README.md#limitations) included only problems that ran in the supplied image. Avoid comparisons with published scores.

Would one extra solution in a sample of 50 convince you to switch?

## Step 7 — Change one setting at a time

Which matters more for speed, a larger context or multi-token prediction (MTP)? With MTP, the model can propose and check several tokens together.

1. Compare the recorded runs `c277b7b` and `41cc188` from `qwen3-8-27b-fp8-qualification`.
2. Find `output_tokens_per_second`. Use the middle column below to see which change helped.

| Candidate, eight users | Run `c277b7b` | Run `2b7d3b4` | Run `41cc188` |
| --- | --- | --- | --- |
| Longest context allowed | 65,536 tokens | **262,144 tokens** | 262,144 tokens |
| Multi-token prediction | Off | Off | **On** |
| Tokens per second for all users | 268 | 268 | **430** |
| Response time (P95) | 7.7 s | 7.7 s | **5.4 s** |
| Pause between two outputs (P95), at most 30 ms allowed | 24 ms | 24 ms | **120 ms, failed** |
| Requests completed, failed and still running at the end | 185, 0, 7 | 185, 0, 7 | 285, 2, 7 |

**What you should see** — The screenshot compares the first and last runs. Raising the context limit alone left throughput unchanged. Multi-token prediction (MTP) increased throughput by about 60% on this test.

![Compare Runs shows 429.6 output tokens per second with MTP and a longer context on the left and 268.1 without on the right.](media/compare-tuning.jpg)

**Would you accept a faster answer if the text arrived in bursts?**

Here MTP proposed up to three tokens at a time. The average time per token fell from 25 to 17 ms. The P95 pause between outputs rose to 120 ms, four times the 30 ms limit.

**Does your assistant call tools?** For OpenShift AI 3.6, Red Hat recommends disabling MTP for tool workloads. It [has not validated this combination](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-troubleshooting_tool_calling_for_llmd). The model card shows both together. Follow the product guidance for your release.

The [other tests](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#results-2026-12-30) expose more trade-offs. Finding a fact in 251,000 tokens took over a minute. On BigCodeBench, NVFP4 at `xhigh` used six times as many tokens as `medium` and solved 67 of 100 problems, with two unfinished answers. The `medium` runs scored 68 and 70.

FP8 with MTP copied the text exactly in 20 of 20 tool requests. NVFP4 without MTP did so in 19. This sample is too small to rank the models or establish product support.

## Step 8 — Select the model

1. Open the [rules for the decision](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#rules-for-the-decision). They were set before the first run.
2. Compare the [scorecard](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#results-2026-12-30) with those rules. Which measurements are missing?
3. Open **AI hub → Models → Registry** as `ai-admin`, or use the screenshot. In `demo-registry`, find version `2026-10-08` of `qwen3-8-27b`.

| Rule | FP8 results |
| --- | --- |
| Faster under equal conditions? | No, 13% slower |
| Better answers? | No meaningful difference demonstrated |
| Faster with the best tested settings? | Yes, but with a setting that Red Hat advises against for tools |
| All minimum criteria met with these settings? | No. The pause between outputs failed, and LiveCodeBench was not run |

**What you should see** — The registry shows version `2026-10-08` of `qwen3-8-27b` and its artifact location.

![demo-registry shows version 2026-10-08 of qwen3-8-27b, quantized to NVFP4, with the address of its artifact.](media/approved-version.jpg)

Which version would you choose? What evidence would change your mind?

## What you've learned

**Would you spend the extra 6 GiB?** Under equal conditions, NVFP4 was faster. The samples showed no clear coding advantage for FP8. Its fastest configuration exceeded the limit on pauses between outputs.

The team [kept NVFP4](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#decision-2026-12-30) with `medium` reasoning, a 65,536-token context and MTP off. Only FP8 ran with MTP, so this comparison leaves open how NVFP4 would perform with it.

Samples of 50 or 100 problems can miss small differences. To judge developer productivity, you’d also need to measure how long people take to finish real changes.

If you signed in, close the forms without starting a run. Leave the model unchanged and sign out.

## Explore further

- How does the same model respond when you add guardrails? [AI Security](../ai-security/README.md) explores that question with Garak and NeMo Guardrails.
- The Red Hat Blog asks [when lower precision is enough](https://www.redhat.com/en/blog/when-less-more-why-less-precision-and-fewer-parameters-carry-enterprise-ai). Its examples use other models. The figures here come from the recorded Qwen runs.
- Red Hat Developer explains [how EvalHub keeps benchmark runs reproducible](https://developers.redhat.com/articles/2026/05/19/evalhub-because-looks-good-me-isnt-benchmark). Steps 5 and 6 also include results recorded directly in MLflow.
- Evidence for [Qwen3.8 27B](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) and the [candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md), and the [limits of EvalHub](../../gitops/platform/components/evalhub/README.md#limitations)
- Red Hat OpenShift AI 3.6 [evaluations in the dashboard](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_use_the_dashboard_to_evaluate_your_system) and [MLflow experiments](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-track_and_compare_mlflow_experiments)
- Red Hat’s model card for [Qwen3.8-27B-NVFP4](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4)

## Next demo

How can developers use the [approved Qwen model](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) without access to **Private models**? In [Models-as-a-Service](../models-as-a-service/README.md), follow a developer’s first request and check how many tokens it used.
