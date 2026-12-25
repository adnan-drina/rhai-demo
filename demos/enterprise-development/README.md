# Enterprise AI Development

**Audience** — Developers, platform engineers and infrastructure teams.

**Status** — Planned. The application, pipeline and measurements are pending.

## Why this matters

A quick suggestion can still cost the team several retries. How much does a change cost once it passes the tests and a person accepts it?

## What you'll do

Fix a missing-order response in an IDE, migrate the handler and compare two serving configurations with the same workload.

## Before you begin

Open the synthetic order service in Red Hat OpenShift Dev Spaces through the [AI Development Platform](../../gitops/solutions/ai-appdev/README.md). Have the [response contract](../README.md#start-with-the-decision) and a clean copy of the starting revision available. Use a private coding model approved through MaaS. Keep the example repository, prompts, tests and pipeline on the cluster.

## Step 1 — Compare two ways to ask for a fix

1. Ask the IDE to fix the missing-order response. Inspect the diff and run the existing tests.
2. Start again from the same revision. Supply the precise contract and request a regression test.
3. Compare first-pass success, incorrect output, retries, time to first token, elapsed time and total tokens.

**What you should see** — Two comparable attempts. Check whether each response excludes customer details, even if the existing tests pass.

## Step 2 — Migrate the handler

Ask the assistant to preserve the contract while migrating the handler. Run the pipeline, inspect the regression test and request human review.

**What you should see** — A missing order produces HTTP 404 and exactly `{"code":"ORDER_NOT_FOUND"}`. An existing order still succeeds. Record the reviewer's decision separately from the pipeline outcome.

## Step 3 — Compare serving configurations

With authorized evaluators, replay a fixed set of independent tasks at increasing concurrency. Change one supported setting and repeat at the same concurrency levels. Candidate experiments include vLLM tuning, speculative decoding or llm-d scheduling, subject to release and hardware verification. Keep candidates restricted until [promotion](../../gitops/platform/models/README.md#model-lifecycle).

Hold the model revision, prompts, context, task set, warm-up and hardware allocation constant. Record sample size and measurement window. Keep this experiment separate from the coding comparison.

**What you should see** — For each configuration, compare quality, p95 time to first token, end-to-end wait, output tokens per second, errors and GPU utilization. Identify the highest concurrency meeting the agreed targets.

## Step 4 — Calculate the cost of an accepted change

A team pays for capacity during retries, idle time and failed attempts. Include those costs in the measurement window. For a shared GPU pool, state how capacity was attributed to this workload. Without an allocation method or price, report usage only.

| Metric | Calculation |
| --- | --- |
| Estimated GPU cost | Sum of allocated GPU-hours × applicable hourly rate for each GPU type |
| GPU cost per million output tokens | Estimated GPU cost × 1,000,000 ÷ total output tokens |
| GPU cost per accepted change | Estimated GPU cost ÷ distinct changes passing the tests and human review |
| Supported concurrency in this test | Highest tested developer count meeting the agreed latency, error and quality targets |

**Illustrative arithmetic only.** At €3 per GPU-hour, two dedicated GPUs for 30 minutes cost €3. If four of five changes pass review, that is €0.75 per accepted change. If none pass, report zero accepted changes and leave the unit cost undefined. Treat zero output tokens the same way for the token metric.

These estimates cover GPU capacity alone. Disclose excluded costs such as storage, networking and human review. Show [comparable runs](../README.md#compare-runs-fairly) before claiming savings.

**What you should see** — A cost per accepted change with explicit assumptions, or a clear explanation of why only usage can be reported.

## Wrap-up

Which configuration meets the quality and latency targets at the lower cost? Preserve failed attempts in the comparison. Close the workspace and leave the sample at the agreed starting revision for the next run.

## References

[AI Development Platform](../../gitops/solutions/ai-appdev/README.md) · [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle)

## Next demo

Use [Enterprise RAG](../enterprise-rag/README.md) to find the policy behind the test.
