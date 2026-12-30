# Model evaluation and selection

**Audience** — AI platform owners, platform engineers and the teams that choose a model.

**Status** — Complete, 2026-12-30. Every step has measured results and a visual, and step 8 shows the decision that the owner made. The cluster of the comparison is gone, with its runs and the [candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md). So steps 1 and 4 to 7 show recorded evidence, on every new cluster.

## Why this matters

Red Hat publishes the same Qwen model in two sizes. The larger one keeps more detail of the original, the smaller one needs less memory. Which one should our developers get, and how sure are we?

## What you'll do

As the platform administrator, compare two versions of one model on the same GPU type. Measure speed, test reasoning and coding, check whether the results can be trusted and make a decision that others can follow.

The [Models-as-a-Service walkthrough](../models-as-a-service/README.md#step-2--measure-inference-performance) asks whether one model is good enough for developers. This one asks which of two to run.

## Before you begin

- **Time** — 10 to 15 minutes. Nothing is measured live. One coding run alone can take hours.
- **Live or recorded** — See the [table](#what-is-live-on-a-new-cluster) below.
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
| 1, 4, 5, 6, 7 | **Only the screenshots and tables** | They show a second model and runs that a new cluster does not have |

Say when a result was measured, for example: *measured on 2026-12-29, on an earlier cluster, with the same version and settings of Qwen that run today*. **Runs** and **Experiments** start empty, and that is correct. Do not import the old runs or repeat them to fill the pages. The team keeps the original reports and answers in a [private copy](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#where-the-evidence-is).

Open the live pages before the session. This split has not been rehearsed on an empty cluster yet.

## Step 1 — Meet the candidates

1. Show the screenshot of 2026-12-29. It comes from **AI hub → Models → Deployments**, project **Private models**. A new cluster lists only the first model there.
2. Point out **Qwen3.8 27B**, which developers use today, and **Qwen3.8 27B FP8, candidate**.
3. Explain the difference. Quantization stores the numbers of a model with less precision, so it needs less memory.

| | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Format | NVFP4, a mix of 4 and 8 bits | FP8, 8 bits |
| Weights in GPU memory | 22.5 GiB | 28.5 GiB |
| Who could call it | Developers | Evaluators only |

**What you should see** — Both versions are **Ready** in one project, each on a GPU of its own. The candidate shows **No hardware profile**, because it had a [separate queue](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#architecture) and could never take the GPU of the approved model.

![In Private models, ai-admin sees Qwen3.8 27B and the FP8 candidate, both Ready.](media/candidates.jpg)

## Step 2 — Choose what to evaluate

A model can be fast and wrong, or right and too slow. Choose tests for both.

1. Open **Develop & train → Evaluations** and select `model-evaluation`. The **Gallery** shows the collections that Red Hat curated, and **Software v1**, which we added as an [experiment](../../gitops/platform/components/evalhub/README.md#limitations). The recording is older and does not show it yet.
2. Open **Benchmark collections** and choose **Explore** beside **Browse all benchmarks**.
3. Search for `aime25`. Read the description and the metric.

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

1. Show the screenshot. In **Runs** we selected two finished runs of **Latency with eight users**, `d68f4a8` for Qwen3.8 27B and `c277b7b` for the candidate, and chose [**Compare**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_compare_evaluation_runs). The names are the first characters of their MLflow run IDs.
2. Read `output_tokens_per_second` under **Metrics**.
3. Explain why the comparison is fair. The tags of both runs named the same revision of the deployment, `c5fbb14`, and of the benchmark. The digest of the model differed.

| Eight users | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| Tokens per second for all users | 308 | 268 |
| Nearly every answer done within (P95) | 6.8 s | 7.7 s |
| GPU cost for a million generated tokens | $3.03 | $3.48 |
| Requests: finished, failed, still running at the end | 217, 0, 7 | 185, 0, 7 |

**What you should see** — The same work and the same settings on the same type of GPU, and Qwen3.8 27B delivers 15% more. With one user the lead is 7 to 10%.

![Compare runs shows 268.1 output tokens per second for the FP8 candidate on the left and 308.3 for Qwen3.8 27B on the right.](media/compare-speed.jpg)

**Read the numbers with care**

- Every answer here has a fixed length. This is the speed of writing, not the time to solve a task.
- **Runs** shows this speed as 308%. It is 308 tokens per second.
- A green **Pass** there refers to a default threshold of the benchmark, not to [our criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria).
- The comparison [does not say](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_comparison_limitations) whether higher or lower is better. Someone who knows the test has to.

## Step 5 — Test the reasoning

AIME 2025 has 30 hard competition problems in mathematics. Each answer is a whole number, so it is easy to score.

1. Show the screenshot. It is the run `s1234-qwen3-8-27b-aime25` in **Develop & train → Experiments**, experiment `qwen3-8-27b-qualification`.
2. Read `solved` and `problems`.
3. Read the tag `evaluation_path`. It says how the test ran.

**Two ways to run a test** — EvalHub ends each answer after five minutes, and a reasoning model can need longer. So we ran these tests directly with LightEval, the tool that Red Hat’s [model card](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4) names. We allowed 60,000 tokens for an answer instead of 65,536, and made two runs instead of eight. They used the same models through the same gateway. We recorded them in MLflow ourselves, so they appear under **Experiments** and not under **Evaluations**.

| Problems solved | Qwen3.8 27B | Candidate |
| --- | --- | --- |
| AIME 2025, `medium` effort, two runs of 30 | 26 and 25 | 28 and 28 |
| AIME 2025, `xhigh` effort, one run of 30 | 29 | 28 |

**What you should see** — 26 of 30 problems solved, and the tag **direct run, not through EvalHub**. The candidate leads by 5 of 60 at `medium` and does not lead at `xhigh`. That is too small to show a difference.

![The run s1234-qwen3-8-27b-aime25 shows 26 of 30 problems solved and the tag direct run, not through EvalHub.](media/reasoning-run.jpg)

**A right answer that counted as wrong** — In MATH-500, one problem asks which curve an equation describes. Both models ended with this line, which is correct, and both got 0 points:

```text
ANSWER: ellipse
```

LightEval expected `$` signs or a box around the word. The error cost each model 12 of its 100 problems: the original score is 86 for both. Rescored by us with the signs added, it is 98. We keep both numbers and [no longer use this test routinely](../../gitops/platform/components/evalhub/README.md#limitations).

**Ask the team** — Would you have opened the single answers, or trusted the 86?

## Step 6 — Test the coding, and question the score

LiveCodeBench asks for a program and runs it against hidden tests. The first score was low. Find out why, in three rounds.

1. Show the screenshot of the run `s1234-qwen3-8-27b-lcb`, from the same experiment.
2. Compare `solved` with `solved_repaired`. The first is the original score, the second is ours.

| Problems solved, of 50 | Qwen3.8 27B | Candidate | Kind of score |
| --- | --- | --- | --- |
| At most 11,000 tokens for an answer | 23 | 21 | Run by EvalHub |
| At most 60,000 tokens | 30 | 30 | Direct run |
| The same answers with the repaired checker | 41 | 42 | Rescored by us |

- **Round one** — Most answers were cut at the limit. A cut answer is often empty, and LightEval asks again after an empty one. So 50 problems became 83 requests for Qwen3.8 27B, and 55 of them were cut. For the candidate it was 52 of 77. This score shows what fits into the limit, not who codes better.
- **Round two** — With more room, 4 and 5 answers were cut. Some correct programs still failed.
- **Round three** — The checker rejects every program that reads its input in one [common way](../../gitops/platform/components/evalhub/README.md#limitations). We repaired only that and scored the same answers again. For round one no answers were kept, so nobody can say how many it rejected there.

**What you should see** — One run with two scores, 30 and 41, for the same 50 answers. Only the first comes from the tool as Red Hat ships it.

![The run s1234-qwen3-8-27b-lcb shows 30 problems solved as shipped, 41 with the repaired checker, and 50 problems.](media/coding-run.jpg)

**A second opinion** — BigCodeBench tests everyday Python with well-known libraries. In two direct runs of 100 problems, Qwen3.8 27B solved 138 of 200 and the candidate 134, and no answer was cut. Six requests to Qwen3.8 27B failed at the gateway, and we asked them again. We used a [sample of the problems that work in the shipped image](../../gitops/platform/components/evalhub/README.md#limitations), so do not compare it with published scores.

**Say it carefully** — No meaningful difference in quality has been demonstrated. That does not prove that both are equal.

## Step 7 — Change one setting at a time

So far both models ran with nearly the same settings, which shows the effect of the quantization. Now try what else can make a model faster. We tried it on the candidate, where no developer is disturbed.

1. Show the screenshot. It compares the runs `c277b7b` and `41cc188` of the experiment `qwen3-8-27b-fp8-qualification`.
2. Read `output_tokens_per_second`, then use the table for the run between them.

| Candidate, eight users | Run `c277b7b` | Run `2b7d3b4` | Run `41cc188` |
| --- | --- | --- | --- |
| Longest context allowed | 65,536 tokens | **262,144 tokens** | 262,144 tokens |
| Guessing ahead (MTP) | Off | Off | **On** |
| Tokens per second for all users | 268 | 268 | **430** |
| Nearly every answer done within (P95) | 7.7 s | 7.7 s | **5.4 s** |
| Pause between two outputs (P95), at most 30 ms allowed | 24 ms | 24 ms | **120 ms, failed** |
| Requests: finished, failed, still running at the end | 185, 0, 7 | 185, 0, 7 | 285, 2, 7 |

Each run differs from the one before by one setting. The first change is the context, the second is MTP.

- **Longer context** — A higher limit did not slow down this test, whose prompts have only 2,000 tokens. Do not expect that of every workload. A prompt that uses the space takes time to read: finding one fact in 251,000 tokens took more than a minute.
- **Guessing ahead** — The model proposes up to three tokens and then checks them. This is called multi-token prediction, or MTP. The text arrives in small groups. So the pauses grow, although a token takes 17 ms on average instead of 25.
- **Reasoning effort** — A setting for each request. In everyday coding with Qwen3.8 27B, `xhigh` used six times the tokens of `medium` and showed no gain. It solved 67 of 100 problems with two answers unfinished, `medium` 68 and 70.

**What you should see** — The first and the third run. The same model on the same GPU is 60% faster. The middle run in the table shows that this comes from MTP and not from the longer context. The model did not get better, and it is no victory over Qwen3.8 27B, which has not run with MTP.

![Compare Runs shows 429.6 output tokens per second with MTP and a longer context on the left and 268.1 without on the right.](media/compare-tuning.jpg)

**Read the documentation before you celebrate** — For OpenShift AI 3.6, Red Hat says that MTP [has not been validated with tool calling](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-troubleshooting_tool_calling_for_llmd) and should be off where tools are needed. The model card shows both together without a warning. When two sources differ, follow the product documentation of your release. Our coding assistants and agents need tools. In our short test the candidate with MTP copied the text exactly in all 20 requests. Qwen3.8 27B without MTP did so in 19, and its other answer was readable but different. So few requests do not rank the models, and they are no support statement.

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

**The decision** — On 2026-12-30 the project owner kept Qwen3.8 27B with its settings: medium reasoning, a context of 65,536 tokens and no MTP. The candidate is [not promoted](../../gitops/platform/models/qwen3-8-27b-fp8/README.md#decision-2026-12-30), and the comparison is over.

**What you should see** — The approved version with its description and its location in the registry of Red Hat. The decision keeps it, so nothing changes here and no way back is needed.

![demo-registry shows version 2026-10-08 of qwen3-8-27b, quantized to NVFP4, with the address of its artifact.](media/approved-version.jpg)

**Say this too** — The approved model wins a tie. A change costs work and risk, so the candidate has to be clearly better at something that matters here.

## Wrap-up

Return to the question. Ask the audience which result convinced them and which one they would not use. A decision can be trusted if the work was the same, incomplete answers are visible and the rules came first.

Leave the evaluations and the model as they are. Close the session.

**What remains unproven** — How much MTP would help Qwen3.8 27B. Benchmarks also say little about work in our own code, and 50 or 100 problems show only large differences.

## References

- Evidence for [Qwen3.8 27B](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) and the [candidate](../../gitops/platform/models/qwen3-8-27b-fp8/README.md), and the [limits of EvalHub](../../gitops/platform/components/evalhub/README.md#limitations)
- Red Hat OpenShift AI 3.6 [evaluations in the dashboard](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_use_the_dashboard_to_evaluate_your_system) and [MLflow experiments](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-track_and_compare_mlflow_experiments)
- Red Hat’s model card for [Qwen3.8-27B-NVFP4](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4)

## Next demo

The selected model still needs an approval and a budget. [Models-as-a-Service](../models-as-a-service/README.md#step-4--review-the-decision-to-approve-and-publish-qwen) shows both.
