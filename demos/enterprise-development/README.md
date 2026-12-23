# Enterprise AI Development

**Planned walkthrough for developers, platform engineers and infrastructure teams.** Show whether a private coding model can help modernize a service at an acceptable cost. The application, pipeline and measurements are pending.

## Start in the IDE

Use the reusable [AI Development Platform](../../gitops/02-ai-development-platform/README.md). In Dev Spaces, open a synthetic order service. Check the result against the [missing-order contract](../README.md#start-with-the-decision). Supply it directly when presenting this demo on its own. Use a private coding model approved and published by Enterprise AI Platform through MaaS. The IDE sends synthetic code and prompts to the on-cluster model. Keep the example repository, tests and pipeline inside the demonstration environment.

| Stage | Presenter action | Evidence |
| --- | --- | --- |
| AI-assisted coding | Ask the IDE to fix the missing-order response. Run the existing tests and inspect the diff. | Time to first token, elapsed time, token counts and any incorrect output. |
| Spec-driven development | Reset the sample to the same starting revision. Provide the exact response contract and require a regression test. | Compare first-pass success, retries and total tokens with the first attempt. |
| Agent-guided migration | Ask the coding assistant to preserve the contract while migrating the handler. Run the pipeline and request human review. | Check the 404 status, exact error body and unchanged successful lookup. Record the reviewer’s decision. |
| Concurrent use | Repeat a fixed set of independent tasks with increasing numbers of simulated developers. | Measure p95 time to first token, end-to-end wait, output tokens per second, errors and GPU utilization. |
| Serving comparison | Have authorized evaluators replay the same tasks at the same concurrency after changing one supported serving setting. Keep the candidate restricted until [promotion](../../gitops/01-enterprise-ai-platform/model-lifecycle/README.md). | Compare quality, latency and cost per accepted task against the baseline. |

Use the same model revision, prompt, context, task set, warm-up procedure and hardware allocation for the serving comparison. Record the sample size and measurement window. Candidate experiments include vLLM tuning, speculative decoding and llm-d scheduling, subject to release and hardware verification. Keep the different coding stages separate from the controlled serving comparison.

## Explain the economics

A team pays for capacity during retries, idle time and failed attempts. Include those costs in the measurement window. For a shared GPU pool, state how capacity was attributed to this workload. Without an allocation method or price, report usage only.

| Metric | Calculation |
| --- | --- |
| Estimated GPU cost | Sum of allocated GPU-hours × applicable hourly rate for each GPU type |
| GPU cost per million output tokens | Estimated GPU cost × 1,000,000 ÷ total output tokens |
| GPU cost per accepted change | Estimated GPU cost ÷ distinct changes passing the tests and human review |
| Supported concurrency in this test | Highest tested developer count meeting the agreed latency, error and quality targets |

**Illustrative arithmetic only.** At €3 per GPU-hour, two dedicated GPUs for 30 minutes cost €3. If four of five changes pass review, that is €0.75 per accepted change. If none pass, report zero accepted changes and leave the unit cost undefined. Treat zero output tokens the same way for the token metric.

These estimates cover GPU capacity alone. Disclose excluded costs such as storage, networking and human review. Show [comparable runs](../README.md#compare-runs-fairly) before claiming savings.
