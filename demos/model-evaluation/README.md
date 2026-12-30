# Model evaluation and selection

**Audience** — AI platform owners, platform engineers and the teams that choose a model.

**Status** — Draft, 2026-12-30. All steps use measured results. Steps 5–8 still need their visuals, and one comparison is open. The [candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md) runs only during the comparison, so its visuals were captured first.

## Why this matters

Red Hat publishes the same Qwen model in two sizes. The larger one keeps more detail of the original, the smaller one is faster. Which one should our developers get, and how sure are we?

## What you'll do

As the platform administrator, compare two versions of one model on the same GPU type. Measure speed, test reasoning and coding, check whether the results can be trusted and make a decision that others can follow.

The [Models-as-a-Service walkthrough](../models-as-a-service/README.md#step-2--measure-inference-performance) asks whether one model is good enough for developers. This one asks which of two to run.

## Before you begin

- **Time** — 10 to 15 minutes. Nothing is measured live. One coding run alone can take hours.
- **Identity** — `ai-admin` in a [private session](../README.md#visuals-and-live-evidence) with dark mode. Only administrators can [run evaluations](../../gitops/platform/components/evalhub/README.md#architecture) in `model-evaluation`.
- **Starting state** — The profile `models-as-a-service` with finished runs in `model-evaluation`. Step 1 needs both models and therefore a second GPU. After the comparison, use its screenshot. A fresh cluster has no runs, so use the visuals there.
- **Preview** — The pages under **Evaluations** are a Technology Preview. The service behind them, EvalHub, is generally available.
- **Data** — The speed tests send synthetic text. The other tests use public problems, which the job downloads from the internet. The questions and answers stay on the cluster.
- **Start nothing** — Open forms and cancel them. A new run would use the GPU that developers share.

## Step 1 — Meet the candidates

1. Open **AI hub → Models → Deployments** and select **Private models**.
2. Find **Qwen3.8 27B**, which developers use today, and **Qwen3.8 27B FP8, candidate**.
3. Explain the difference. Quantization stores the numbers of a model with less precision, so it needs less memory.

| | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Format | NVFP4, a mix of 4 and 8 bits | FP8, 8 bits |
| Weights in GPU memory | 22.5 GiB | 28.5 GiB |
| Who can call it | Developers | Evaluators only |

**What you should see** — Both versions are **Ready** in one project, each on a GPU of its own. The candidate shows **No hardware profile**, because it waits in a [separate queue](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#architecture) and can never take the GPU of the approved model.

![In Private models, ai-admin sees Qwen3.8 27B and the FP8 candidate, both Ready.](media/candidates.jpg)

## Step 2 — Choose what to evaluate

A model can be fast and wrong, or right and too slow. Choose tests for both.

1. Open **Develop & train → Evaluations** and select `model-evaluation`. The **Gallery** shows the collections that Red Hat curated, and **Software v1**, which we added as an [experiment](../../gitops/platform/components/evalhub/README.md#limitations). The recording is older and does not show it yet.
2. Open **Benchmark collections** and choose **Explore** beside **Browse all benchmarks**.
3. Search for `aime25`. Read the description and the metric.

| Question | Test | Tool |
| --- | --- | --- |
| How fast is it, alone and with a team? | Fixed number of simultaneous requests | GuideLLM |
| Can it reason? | MATH-500 and AIME 2025 | LightEval |
| Can it write code that works? | LiveCodeBench v6 for contest problems, BigCodeBench for everyday Python | LightEval, Inspect AI |

**What you should see** — Our cluster offers 202 benchmarks. Each card names its tool and its metric. `pass@1` means that the first answer counts.

<details>
<summary>From the curated Gallery to a single benchmark · 12 seconds</summary>

![In model-evaluation, ai-admin opens the Gallery, goes to Browse all benchmarks and finds Aime 2025 with the metric pass@1.](media/choose-benchmarks.gif)

</details>

## Step 3 — Set up a fair speed test

1. In the same list, choose **Framework → GuideLLM**. On **Fixed concurrency stress test**, choose **Select benchmark**.
2. Show the fields for the MLflow experiment and the model. Select **Benchmark parameters**, where the workload goes.
3. Choose **Cancel**.

Our [definitions](../../gitops/platform/components/evalhub/README.md#architecture) are in Git, so both models got the same work: prompts of 2,000 tokens and answers of 256, with 1, 8 and 16 users. Longer prompts were separate runs.

**What you should see** — The form takes the workload as JSON. **Start evaluation run** stays grey while no model is chosen.

<details>
<summary>Follow the form of a GuideLLM test without starting it · 12 seconds</summary>

![ai-admin filters by GuideLLM, opens the form of Fixed concurrency stress test and shows the field for its parameters.](media/speed-test-setup.gif)

</details>

## Step 4 — Compare the speed

1. Open **Runs**. Select one completed run of **Latency with eight users** for each model and choose [**Compare**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_compare_evaluation_runs).
2. Collapse **Visualizations** and go to **Metrics**. Read `output_tokens_per_second`.
3. Go to **Tags**. The digest differs, and the revisions of the deployment and the benchmark are the same.

| Eight users | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Tokens per second for all users | 308 | 268 |
| Nearly every answer done within (P95) | 6.8 s | 7.7 s |
| GPU cost for a million generated tokens | $3.03 | $3.48 |

**What you should see** — The same work on the same type of GPU, and the smaller version delivers 15% more. With one user the lead is 7 to 10%.

![Compare runs shows 268.1 output tokens per second for the FP8 candidate on the left and 308.3 for Qwen3.8 27B on the right.](media/compare-speed.jpg)

**Read the numbers with care**

- **Runs** shows this speed as 308%. It is 308 tokens per second.
- A green **Pass** there refers to a default threshold of the benchmark, not to [our criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria).
- The comparison [does not say](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_comparison_limitations) whether higher or lower is better. Someone who knows the test has to.

## Step 5 — Test the reasoning

> **Open** — The visual.

MATH-500 has competition problems in mathematics, and AIME 2025 has harder ones. We ran 100 of MATH-500 and all 30 of AIME.

**Two ways to run them** — EvalHub ends each answer after five minutes, and a reasoning model can need longer. So we also ran LightEval directly, with the commands from Red Hat’s [model card](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4). Those runs used the same models through the same gateway, but they do not appear under **Evaluations**.

| | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| MATH-500, 100 problems, as LightEval scored it | 86 | 86 |
| The same answers after we corrected their format | 98 | 98 |
| AIME 2025, 30 problems, `medium` effort, two runs | 26 and 25 | 28 and 28 |
| AIME 2025, 30 problems, `xhigh` effort, one run | 29 | 28 |

**What you should see** — In MATH-500 both miss the same 14 problems, and no answer was cut. Now read those answers. Twelve of them are correct. LightEval expected `$` signs around a formula or a word, and the models had left them out. With the signs added, the same scorer counts 98 for both.

**Ask the team** — Would you have opened the single answers, or trusted the 86? The [guide of EvalHub](../../gitops/platform/components/evalhub/README.md#limitations) explains the error. Both numbers stay on record, and the second one is our own.

**Read AIME with care** — At `medium` effort the candidate leads by 5 of 60. At `xhigh` it does not lead. A gap this small can be chance.

## Step 6 — Test the coding, and question the score

> **Open** — The visual.

LiveCodeBench asks for a program and runs it against hidden tests. The first score was low. Find out why, in three rounds.

| 50 problems | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| First run through EvalHub, at most 11,000 tokens for an answer | 23 | 21 |
| Run directly, at most 60,000 tokens | 30 | 30 |
| The same answers after we repaired the checker | **41** | **42** |

1. **Round one** — Most answers were cut at the limit: 55 of 83 for Qwen3.8 27B and 52 of 77 for the candidate. The scores show how the models perform within this limit, not which one codes better.
2. **Round two** — With more room, only 4 and 5 answers were cut. The scores rose, but correct programs still failed.
3. **Round three** — The checker rejects every program that reads its input in one [common way](../../gitops/platform/components/evalhub/README.md#limitations). With only that repaired, both models solve more than 80%. This score is our own, and the original stays beside it.

**A second opinion** — BigCodeBench tests everyday Python with well-known libraries. In two runs of 100 problems, Qwen3.8 27B solved 138 of 200 and the candidate 134. No answer was cut. These runs were direct too, on a [sample of the problems that work in the shipped image](../../gitops/platform/components/evalhub/README.md#limitations), so do not compare them with published scores.

**What you should see** — Two different tests give the same answer: both models code equally well, as far as 50 and 100 problems can show.

## Step 7 — Compare the best configurations

> **Open** — The visual, and the same settings for Qwen3.8 27B.

So far both models ran with nearly the same settings, which shows the effect of the quantization. Next, give each the settings that suit it best. Change one at a time and keep it only if it helps. The candidate went first:

| Eight users | Qwen3.8 27B, as approved | Candidate, same settings | Longer context | Longer context and guessing ahead |
| --- | --- | --- | --- | --- |
| Tokens per second for all users | 308 | 268 | 268 | **430** |
| Nearly every answer done within (P95) | 6.8 s | 7.7 s | 7.7 s | **5.4 s** |

1. **Longer context** — From 65,536 to 262,144 tokens. It cost no speed.
2. **Guessing ahead** — The model proposes up to three tokens and then checks them. This is called multi-token prediction, or MTP. The candidate got 60% faster, and its score in BigCodeBench stayed at 68 of 100.
3. **Reasoning effort** — A setting for each request. In everyday coding, `xhigh` used six times the tokens of `medium` and solved no more problems.

**What you should see** — One setting changed the result more than the choice of the model. Be fair before you name a winner: Qwen3.8 27B has not run with MTP yet.

## Step 8 — Select the model

> **Open** — The project owner decides.

1. Open the [rules for the decision](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#decision). They were set before the first run.
2. Compare speed, quality, cost and context with these rules in the [scorecard](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#results-2026-12-30). Mark what is inconclusive.
3. Name the person who decides, the exact version and the way back.

**Our recommendation today** — Keep the approved model. Test it with MTP before any change, because the gain came from that setting and not from the candidate.

**Say this too** — The approved model wins a tie. A change costs work and risk, so the candidate has to be clearly better at something that matters here.

## Wrap-up

Return to the question. Ask the audience which result convinced them and which one they would not use. A decision can be trusted if the work was the same, incomplete answers are visible and the rules came first.

Leave the evaluations and both models as they are. Close the session.

**What remains unproven** — Benchmarks say little about work in our own code. 50 or 100 problems show only large differences.

## References

- Evidence for [Qwen3.8 27B](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) and the [candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md), and the [limits of EvalHub](../../gitops/platform/components/evalhub/README.md#limitations)
- Red Hat OpenShift AI 3.6 [evaluations in the dashboard](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_use_the_dashboard_to_evaluate_your_system) and [MLflow experiments](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-track_and_compare_mlflow_experiments)
- Red Hat’s model card for [Qwen3.8-27B-NVFP4](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4)

## Next demo

The selected model still needs an approval and a budget. [Models-as-a-Service](../models-as-a-service/README.md#step-4--review-the-decision-to-approve-and-publish-qwen) shows both.
