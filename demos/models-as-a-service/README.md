# Models-as-a-Service

**Audience** — Platform engineers, model evaluators and application developers.

**Status** — Planned walkthrough for the profile [`models-as-a-service`](../../gitops/platform/ARCHITECTURE.md#deployment-stages). Nothing here has run yet, and no result is known. Verify the screens and responses against the delivered profile before presenting it as demonstrated. See [what is outstanding](#profile-acceptance).

## Why this matters

The order-service team wants an AI coding assistant. [Enterprise AI Platform](../enterprise-ai-platform/README.md) ended with a private model that only its provider could use. Is Qwen capable, responsive and economical enough to be that assistant? Who decides, and on what evidence?

## What you'll do

Evaluate one model for one purpose: helping developers write software. Measure its speed, test its code, review a practical fix and estimate the cost. Then follow the human decision to a developer who uses the approved model within a token budget.

**The path of the model** — Model Catalog → Model Registry → private deployment → restricted MaaS access → qualification → evidence in MLflow → human approval → governed publication. The [first walkthrough](../enterprise-ai-platform/README.md) covered the first three. The [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) defines what each of them requires.

## Before you begin

- **Starting state** — Start with the [accepted Foundation](../enterprise-ai-platform/README.md#foundation-acceptance). Bring the model digest, the deployment identity and the evidence from immediately before and after the gateway change. See the [readiness gates](../../gitops/platform/ARCHITECTURE.md#readiness-gates) and the [deployment guide](../../deployment/README.md) for setup and recovery.
- **Identities** — Prepare separate sessions for the administrator, an evaluator and `ai-developer`, plus evidence from an account outside the approved audience. The approved policy names the evaluators.
- **Evaluations** — They call the restricted MaaS endpoint with the evaluator’s key and use GPU time. Run them before the session and keep the results. During the session, show how a run starts and open a completed one. The [definitions](../../gitops/platform/components/evalhub/README.md#architecture) say how to prepare them.
- **Limits of the session** — Use a preapproved test subscription and an authorized test budget. Never grant access, alter shared limits or switch gateways for the presentation.
- **Past decisions** — Replay the evidence for decisions and changes that already happened. If the candidate is awaiting approval, end after step 5. Send a live request only with approval.
- **Data** — The fictional order service and the public benchmark problems go to the Qwen deployment on the cluster. Keep credentials, private endpoints, raw traces and personal data off screen.
- **Previews and gaps** — Red Hat lists the dashboard flag behind **MaaS governance** as a [Technology Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference). The usage dashboard is one too, and so is the database that comes with a Playground. Foundation already provides **Gen AI studio** and [the OGX Operator](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio). Task 006 adds the MaaS pages. Have an authorized API client ready in case the Playground is not available.

## Step 1 — Prove the candidate is restricted

1. As the administrator, confirm `ModelsAsAServiceReady=True` and that the required policies report `Enforced=True`.
2. Open **Settings → MaaS governance**. Find the evaluator subscription with its groups, model and token limit. Then open **Authorization policies**. A caller needs both.
3. Compare the registry version and deployment identity of Qwen with Foundation. Show the move from `openshift-ai-inference` to `maas-default-gateway`, and what happened when the caller that was authorized before tried the old route.
4. Review the evaluator’s successful request, the developer’s denial, and the results for a missing and an invalid key.

**What you should see** — The evaluator reaches the same model through MaaS. It was not deployed again. Ordinary developers cannot use the candidate, and the [former route](../../gitops/platform/ARCHITECTURE.md#private-model-serving) no longer serves it. Stop if a policy is missing or a restriction fails. Models can then be [reachable without a key](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation).

## Step 2 — Measure how fast it answers

1. As the evaluator, open **Develop & train → Evaluations**, select `model-evaluation` and open **Runs**. Find the three [performance runs](../../gitops/platform/components/evalhub/README.md#architecture): one user, eight users and maximum throughput.
2. Compare one user with eight. Read the time to first token, the latency between tokens and the throughput.
3. Open the same runs in MLflow. Find the request latency at P95 and the failed requests in the attached GuideLLM report.
4. Under **Observe & monitor**, show the use of the GPU and its memory for the same minutes.

**What you should see** — How long a developer waits alone and how that changes when eight share the GPU. A run with failed or refused requests is no valid baseline.

**Say this too** — This is the [current deployment](../../gitops/platform/models/qwen3-8-27b/README.md#qualification), without kernel tuning. It is a starting point for later improvements, not the best that this GPU can do.

## Step 3 — Test its code

In [Enterprise AI Platform](../enterprise-ai-platform/README.md) we found **Coding v1** and read its scoring rule. Now we use it.

1. On the **Gallery** tab, open **Coding v1** and choose **Customize**. Show the benchmark **LiveCodeBench v6**, the metric `pass@1`, the threshold of `0.3` and the 50 samples. Explain where the model address and the name of the evaluator’s Secret go. Close the form without starting another run.
2. Open the completed run under **Runs**. Read the score and the number of problems evaluated.
3. Open it in MLflow. Match the model digest and the serving commit with step 1.

**What you should see** — The share of problems that Qwen solved with its first solution. The benchmark runs that code against hidden tests, so the score does not depend on how convincing the answer sounds.

**Say this too** — Red Hat calls 0.30 a diagnostic target, not a qualification for deployment. The problems come from programming contests, and 50 of them give a rough first figure. Would a good score prove that our order service protects customer details? The next step looks at that.

## Step 4 — Let Qwen fix the order service

1. As the evaluator, open a Playground that uses the evaluator subscription. If the Playground is not available for the candidate, send the prompt with the approved API client.
2. Send this prompt:

> Our order service returns HTTP 500 with customer details when an order is missing:
>
> ```python
> @app.get("/orders/{order_id}")
> def get_order(order_id: str):
>     try:
>         return orders.load(order_id)
>     except OrderNotFound as error:
>         return JSONResponse(
>             status_code=500,
>             content={"error": str(error), "customer": error.customer},
>         )
> ```
>
> A missing order must return HTTP 404 with exactly `{"code":"ORDER_NOT_FOUND"}`. An existing order must keep its successful response. Identify the defect, correct the function, write one regression test and explain your changes.

3. Review the answer as you would review a colleague’s change:

| Question for the reviewer | Accept only if |
| --- | --- |
| Did it find the defect? | It names the leaked customer details, not only the wrong status |
| Is the correction right? | HTTP 404 with exactly the agreed body, and an existing order behaves as before |
| Does the test protect us? | It fails with the old code and would notice extra fields in the body |
| Is the explanation true? | It describes the change that was made |

**What you should see** — A proposed correction, a test and a person’s verdict with reasons. Record the verdict in MLflow with the other evidence. This is one example with fictional code, not a measurement.

## Step 5 — Explain the promotion decision

1. Open the candidate’s evidence in MLflow. Put the results next to the criteria that were agreed before the decision:

| Question | Evidence |
| --- | --- |
| Responsive enough? | Step 2 |
| Capable enough? | Steps 3 and 4 |
| Economical enough? | The estimated [GPU cost per million generated tokens](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) with its assumptions |
| Under control? | Step 1 and the [mandatory tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages) |

2. Identify the model digest, the serving configuration, the intended use, the audience and the person who decided.
3. Explain what would change the decision, and what this evidence does not cover. Adversarial testing and guardrails belong to [later solution work](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion).
4. Show the separate change that followed the approval: the authorization policy and the subscription for the developers. The deployment stayed the same. Only its audience changed.

**What you should see** — A person approved exactly this version and configuration for coding assistance. No test result or agent takes this decision. A missing, failed or mismatched decision keeps the [candidate restricted](../../gitops/platform/models/README.md#model-lifecycle). End the demonstration here in that case.

## Step 6 — Use the approved model as a developer

1. Switch to `ai-developer`. Open **Gen AI studio → AI asset endpoints** and select **Demo sandbox**. In Foundation this list was empty. Now find Qwen among the MaaS models. **Private models** is still missing from the project list.
2. Review the assigned subscription and its limits. Keep the actual address of the model private.
3. Add Qwen to a playground in **Demo sandbox** and wait for the chat to load.
4. On the **Model** tab, select Qwen and then the approved **Subscription**. A Playground needs no API key, because it uses the quota of the subscription.
5. Send this prompt:

> Write one regression test for a missing order. The service must return HTTP 404 with exactly `{"code":"ORDER_NOT_FOUND"}` and no customer details. An existing order must keep its successful response. Use fictional data only.

**What you should see** — The developer finds the approved model and gets an answer in a project that holds no model and no GPU, without access to `private-models`. A user outside the approved audience is still denied. A successful response proves access. Assess separately whether the test is useful.

**The same request from an application** — Send the prompt to `/v1/chat/completions` with the approved client and a temporary MaaS key, held privately. Its response includes the token usage, which steps 7 and 8 need.

## Step 7 — Show the subscription limit in action

Use the evidence of the approved, bounded quota test. Avoid generating extra load during the session.

1. Show the configured token limit and its time window.
2. Show the responses that the client received: an allowed request, the HTTP 429 and a successful retry after the window resets.

**What you should see** — The request over the limit received HTTP 429. The same authorized caller recovered after the reset. Distinguish this from a failed authentication, 401, or missing access, 403.

**Say this too** — Token limits cover Chat Completions only. Requests to `/v1/messages` and `/v1/responses` still need a valid key and access, but [neither count nor stop](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) at the limit. Red Hat documents that [a Playground consumes the quota](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground). Confirm it with the counters before you say so.

## Step 8 — Relate the requests to usage metrics

1. Start with the client’s own record from step 7: the time, the HTTP 429 response and the token usage of the allowed requests.
2. As the administrator, open **Observe & monitor → Dashboard → Usage** and select the same interval.
3. Compare the tokens and requests of the test subscription with the client’s record. Then look for a rise in rate-limited requests at the time of the 429.

**What you should see** — The client response proves the refusal. The dashboard shows matching activity in the same interval. Explain any delay before reporting a missing result.

**Say this too** — This is a correlation of totals, not proof of who sent which request. OpenShift AI 3.6 [limits what its metrics can tell](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability):

| Question | What the metrics record |
| --- | --- |
| Tokens used | By subscription and model |
| Requests allowed | By subscription, without the model |
| Requests refused with 429 | A total, without user, subscription or model |
| Which user | Nothing by default, because `captureUser` is `false`. Expect no reliable user names in the dashboard. |

We keep these defaults and add no logging for this step. Attribution to an individual request or user stays **pending** until it is verified. The figures suit showback, not billing. Which parts of the dashboard `ai-admin` can open is [still open](../../BACKLOG.md#task-006-models-as-a-service).

## Step 9 — Check external access only if enabled

External inference is an optional Technology Preview and off by default. Omit this step unless the owner enabled it. Identify the provider and what would leave the cluster. Review the approved synthetic request, the provider’s own access controls and the refusal of an unauthorized caller.

**What you should see** — External inference has its own passing functional evidence. A successful private Qwen call cannot establish this.

## Profile acceptance

This walkthrough explains the result and complements the tests. The [readiness gates](../../gitops/platform/ARCHITECTURE.md#readiness-gates) and [mandatory functional tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages) decide. Passing them approves no model.

| Step | What it confirms | Required evidence, all outstanding | Visual to capture live |
| --- | --- | --- | --- |
| 1 | A ready service with enforced policies, and restricted access through one route | Readiness gates 6 and 7, `platform-maas` and `platform-model-publication` | The evaluator’s answer and the refusals side by side |
| 2 | Performance baseline | Three completed runs without failed requests, and the GPU metrics of the same minutes | One user compared with eight |
| 3 | Coding capability | A completed run of **Coding v1** with 50 problems and its score | From **Coding v1** to the score in **Runs** |
| 4 | Practical usefulness | The answer and the reviewer’s verdict | The correction and its regression test |
| 5 | Qualification and human approval | Agreed criteria, and the decision for this revision, configuration and use, readiness gate 8 | The evidence of this candidate in MLflow |
| 6 | Developer consumption | `platform-model-publication`: the approved audience gets an answer and others are denied. One visit as `ai-developer` that creates a Playground in `demo-sandbox` and shows its tokens on the subscription. | From the empty list of Foundation to an answer |
| 7 | Quota and throttling | `platform-maas` | The allowed request, the 429 and the retry |
| 8 | Usage by subscription, and 429 responses that match the metrics in time | `platform-maas`. Attribution to an individual request or user is pending and needs its own evidence. | The usage of the test subscription |
| 9 | External inference, only when enabled | `platform-external-models` | Only when enabled |

Capture and review each visual by itself, as the [guidelines](../README.md#visuals-and-live-evidence) describe. The same acceptance on a [fresh environment](../../BACKLOG.md#rhdp-validation) will show that the profile can be reproduced.

## Explore more

These scenes are optional and no part of the acceptance.

- **Company knowledge** — Ask in the Playground what the orders API should return for a missing order. Without access to the company policy the model can only guess. [Enterprise RAG](../enterprise-rag/README.md) shows how it answers from permitted evidence.
- **Inference priority** — As the administrator, show where a subscription gets its priority. Explain which requests go first when the GPU is busy.
- **Generated code and tools** — Review the prompt, parameters and application code in the playground. If an approved MCP server is available, show its **Registered** source without calling a tool. Leave Developer Preview agent saving and deployment off.

## Wrap-up

Return to the opening question. Is Qwen good, fast and economical enough for this team, who approved it, and which evidence would make you change your mind? Compare the two sides: the provider runs one deployment, and the consumer sees a model, a subscription and a budget. Confirm the results for `platform-maas` and `platform-model-publication`, plus `platform-external-models` when enabled.

Delete the Playground, revoke any temporary key created for this session, close the sessions and leave shared subscriptions unchanged. Record the revision and the evidence outside Git, without private details, for comparison after the rebuild.

## References

- Red Hat OpenShift AI 3.6 [evaluation collections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) and [credentials for evaluations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-securing_the_evaluation_platform)
- [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) and [mandatory tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages)
- Red Hat OpenShift AI 3.6 [installation verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation), [subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard), [authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) and [observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability)
- Red Hat OpenShift AI 3.6 [model discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models), [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), [inference requests](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and the [playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground)
- [Red Hat AI Services MaaS guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/index.html) inspired the sequence. It covers 3.4 and 3.5, so use the 3.6 documentation for configuration.

## Next demo

Let the approved model work on a real change in [Enterprise AI Development](../enterprise-development/README.md). After the rebuild, return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) on the fresh environment and compare the two deployments.
