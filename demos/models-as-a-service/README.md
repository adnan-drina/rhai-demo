# Models-as-a-Service

**Audience** — Platform engineers, AI administrators and application developers.

**Status** — Planned 20–25 minute walkthrough for [`models-as-a-service`](../../gitops/platform/ARCHITECTURE.md#deployment-stages). On 2026-12-25, [stage 10 checks 1–9](../../gitops/platform/components/openshift-ai/README.md#after-stage-10) passed at `48776b1`. The owner saw **MaaS governance** as `ai-admin`. Follow the [activation record](../../BACKLOG.md#task-006-models-as-a-service) for the developer view. Since 2026-12-26 stage 11 [restricts Qwen to evaluators](../../gitops/platform/models/model-publication/README.md) through MaaS. [Steps 1 and 5](#profile-acceptance) show the live administrator views. Qualification, promotion approval and the full walkthrough are pending.

## Why this matters

In [Enterprise AI Platform](../enterprise-ai-platform/README.md#step-7--try-the-model-in-a-playground), the administrator could ask Qwen a question. The developer saw no model. How can we give that developer a coding assistant without granting access to **Private models** or asking the team to run another GPU? How do we know the service is worth sharing?

## What you'll do

Follow one Qwen deployment from private inference to a shared service. First decide whether its speed, coding results and cost justify publication. Then try the approved model as a developer, call it from an application and see what happens when the team reaches its token limit.

## Before you begin

- **Today** you can show step 1 and the restricted budgets in step 5. Resume at step 2 once qualification results are available. Follow the [deployment guide](../../deployment/README.md) for setup and recovery.
- **For the full session**, use separate browser sessions for `ai-admin` and `ai-developer`. The administrator acts as evaluator under the restricted policy. Only administrators can [start evaluations](../../gitops/platform/components/evalhub/README.md#architecture) in `model-evaluation`. Bring a denied request from outside the approved audience.
- **Prepare the evidence** from the [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle). Use the existing runs, decision and bounded quota test for the same candidate. Agree on the evaluation budget in advance. A presentation needs no new load test, gateway change or access grant.
- **Keep the session private.** Use only approved synthetic prompts and public benchmark problems. Qwen processes them on the cluster. Tracing can retain prompts and answers in MLflow. Keep keys, addresses, raw traces and private data off screen. Send live requests only with approval.
- **Preview features** include the [MaaS governance flag](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference), the metrics dashboard and the Playground database. Confirm which views the presenter can open before the session.

## Step 1 — Follow Qwen from private inference to MaaS

As `ai-admin`, open **Settings → MaaS governance**. At stage 10, expect no subscriptions. In the developer session, open **Gen AI studio → AI asset endpoints**. There should be no MaaS model yet. Activating the service grants nobody access to Qwen.

Before promotion, you can show the restricted budgets in [step 5](#step-5--govern-access-and-consumption) alongside this step. Follow the stage 11 candidate across three views as `ai-admin`.

1. In **AI hub → Models → Deployments**, select **Private models**. Find the single running **Qwen3.8 27B** deployment.
2. In **Settings → MaaS governance → Overview**, expand Qwen. Point out the **Evaluators** and **Platform checks** subscriptions and the **Qwen3.8 27B, restricted** policy.
3. In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen once, marked **Ready**. The administrator can see the shared endpoint here without deploying another model.

**What you should see** — One deployment in **Private models** and one entry for the same model in the administrator’s **Demo sandbox** view. Access depends on the signed-in user.

<details>
<summary>Watch Qwen move from the deployment list to MaaS governance and AI asset endpoints (12 seconds)</summary>

![As ai-admin, follow Qwen3.8 27B from Private models to two subscriptions and one restricted policy, then find it listed once in Demo sandbox.](media/qwen-restricted.gif)

</details>

**Verify access separately.** A visible endpoint alone cannot prove who can call it. Review the [access, metering and rollback evidence](../../gitops/platform/ARCHITECTURE.md#readiness-gates) before qualification.

1. Match the registry version, artifact digest and deployment identity to Foundation. Show the [gateway change](../../gitops/platform/ARCHITECTURE.md#private-model-serving) from `openshift-ai-inference` to `maas-default-gateway`.
2. Verify `ModelsAsAServiceReady=True` and `Enforced=True` on the required authentication and token policies. Show the evaluator subscription and its matching authorization policy.
3. Compare the evaluator’s successful request with refusals for `ai-developer` and missing or invalid credentials. Show that the former route no longer answers even for a previously authorized caller.

Stop before qualification if these checks are incomplete.

## Step 2 — Measure inference performance

Stay signed in as `ai-admin`. Open **Develop & train → Evaluations**, choose `model-evaluation` and open **Runs**. Compare the three [GuideLLM runs](../../gitops/platform/components/evalhub/README.md#architecture) with the same 2,000-token input and 256-token output target.

| Run | Ask the audience | Show |
| --- | --- | --- |
| One request at a time | How long do I wait before I see an answer? | Time to first token and time between tokens |
| Eight concurrent requests | What changes when the team joins? | The same timings, P95 request latency and output tokens per second |
| Maximum throughput | How much can the GPU deliver? | Total output tokens per second and GPU utilization |

Open the attached reports in MLflow for P95 and failures. Verify the runs used the Qwen tokenizer and shared the same model digest and serving commit. Match the interval to GPU utilization and memory in **Observe & monitor**.

**What you should see** — How long the first developer waits and what happens to that wait when seven more join. Exclude failed or throttled runs from the baseline. This measures the [current configuration](../../gitops/platform/models/qwen3-8-27b/README.md#limitations) with kernel tuning disabled.

## Step 3 — Evaluate coding capabilities

1. In **Evaluations → Gallery**, open **Coding v1**, the collection introduced in Foundation. Choose **Customize** and show **LiveCodeBench v6**, 50 problems and `pass@1`. Close the form without submitting a job.
2. Open the completed evaluation in **Runs**. Check how many problems were scored. Match its MLflow tags to the candidate from step 2.
3. Ask the audience how the measured score compares with the threshold of 0.30 in the collection.

**What you should see** — The measured share of problems solved on the first attempt against hidden tests. The configured 0.30 is a diagnostic reference. Only a completed run gives Qwen a score. Applying Qwen to an actual code change comes later in [Enterprise AI Development](../enterprise-development/README.md).

## Step 4 — Review the decision to approve and publish Qwen

Open the candidate’s MLflow experiment. Compare the evidence with the criteria agreed by the owner before the decision.

| Decision | Evidence to show |
| --- | --- |
| Are the access rules and token limits enforced? | Restricted access, denial, metering, throttling and the closed direct route |
| Is it fast and capable enough for coding assistance? | The eight-request latency and the coding result |
| Can we afford it? | Estimated [GPU cost per million generated tokens](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) at eight concurrent requests and at maximum throughput |

Identify the human decision, artifact digest, serving configuration, intended use and audience. **Stop here** if evidence is missing, failed or mismatched, or the owner has yet to approve. Keep the candidate restricted. Advanced security evaluation and application guardrails belong to [later solution work](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion).

After approval and verified enforcement, show the separate Git change that opened access to the developer group. Review the [publication checks](../../gitops/platform/ARCHITECTURE.md#readiness-gates) for an approved consumer and a caller outside the group.

**What you should see** — A person authorized this exact candidate for coding assistance. The audience changed while the model deployment stayed the same.

## Step 5 — Govern access and consumption

As `ai-admin`, return to **Settings → MaaS governance**. Ask the team why the same model needs two different budgets.

1. Under **Authorization policies**, open **Qwen3.8 27B, restricted**. Find `rhods-admins` under **Groups** and Qwen under **Models**.
2. Under **Subscriptions**, open **Evaluators**, then **Platform checks**. Compare **Token limits** for Qwen. Point out **Inference priority** for scheduling requests. Leave both settings unchanged.
3. Under **Overview**, expand Qwen and choose **Expand all** under **Subscriptions**. Compare both allowances side by side. **Platform checks** shows no group because it belongs to the [check service account](../../gitops/platform/models/model-publication/instance/platform-checks-subscription.yaml).

**What you should see** — Evaluators have 1,000,000 tokens per minute for the benchmarks. The automated checks have a separate 3,000 tokens per minute so they can demonstrate throttling without exhausting the evaluator budget.

<details>
<summary>Compare the restricted policy and both Qwen subscriptions (16 seconds)</summary>

![The administrator opens the restricted policy, reviews each subscription’s token limit and compares both budgets in the MaaS governance overview.](media/qwen-budgets.gif)

</details>

**After promotion** — Find the developer group in its authorization policy and open its subscription. Compare the model, token limit and time window with **Evaluators**. Subscription priority helps select a subscription when a key is created without an explicit choice. Confirm the developer still has no access to **Private models** before continuing.

## Step 6 — Discover and try Qwen in the Playground

Switch to `ai-developer`. Open **Projects** and confirm **Private models** is still absent. Under [**Gen AI studio → API keys → Subscriptions**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-maas_subscription_access_level), find the developer subscription and Qwen.

**Before presenting** — Review the evidence for the developer paths. In OpenShift AI 3.6, [only Chat Completions enforces token limits](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference). Verify that `/v1/responses`, `/v1/messages` and every unmetered inference path are closed to consumers. If one is reachable, stop. If the Playground needs an unmetered path, keep it blocked, mark this step pending and use the metered API in step 7.

1. For the approved Playground check, record the starting token counter for this subscription and model. Keep other traffic off that subscription until you have the second reading.
2. Open **Gen AI studio → AI asset endpoints**. On the Qwen row, select **Actions (⋮) → Try in playground**. Use **Demo sandbox**. Reuse an existing Playground where appropriate. Create one only with approval.
3. In **Configure**, confirm **Model** and select the developer **Subscription**. No API key is needed here. Send the following prompt.

> In one sentence, explain the difference between latency and throughput.

4. Allow for the metrics refresh and check the same counter again **before** sending any API traffic. If the debit is missing or ambiguous, leave this step pending. Use only a separately verified, metered API path for step 7.

**What you should see** — The developer who saw no model in Foundation gets a reply in `demo-sandbox` without running a model there. A separate rise in the Qwen token counter confirms the Playground used the selected budget.

## Step 7 — Call the model from an application

Stay signed in as `ai-developer`. Use the same subscription and the prompt from step 6.

1. Under **Gen AI studio → API keys**, choose **Create API key**. Select the developer subscription and a short expiry. Pause sharing and recording before creating the key. Keep it private.
2. Use the approved OpenAI-compatible client from outside the cluster. Send one non-streaming request to the public MaaS gateway at `/v1/chat/completions` with Qwen’s published model ID.
3. Show only the response text, HTTP status, time and `usage` counts. Compare the increase in subscription tokens with `usage.total_tokens` for this request.

**What you should see** — An HTTP 200 response with input, output and total tokens. The application uses the developer’s temporary key and draws on the same subscription. This request cannot establish what the Playground consumed.

## Step 8 — Show the subscription budget in action

Replay the approved, bounded quota test. Keep the shared limits unchanged.

1. Show the test subscription’s allowance and time window. Identify the last successful response and its token count.
2. Show the next request, its HTTP 429 response and a successful retry by the same caller after the window resets.

**What you should see** — An admitted answer can finish even if it takes the total over budget. The [next request](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) is refused until the allowance resets. A 401 or 403 indicates an access problem and cannot demonstrate throttling.

## Step 9 — Monitor usage and estimate cost

Return to the provider’s view. If the metrics dashboard is enabled and `ai-admin` has verified access, open **Observe & monitor → Dashboard → Usage**. By default, access is limited to cluster administrators. Otherwise, use the authorized operator’s sanitized **Observe → Metrics** results from OpenShift. Keep the same intervals as steps 6–8 and distinguish the developer subscription from the quota test.

| What to compare | [MaaS counter](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability) | What it can show |
| --- | --- | --- |
| Playground and API consumption in separate intervals | `authorized_hits` | Tokens by subscription and model |
| Successful requests | `authorized_calls` | Calls by subscription across models |
| The client’s HTTP 429 | `limited_calls` | A rise in refusals for the subscription |

Show the change between readings. Explain why the client record proves who received the 429 while the counter only names the subscription. User labels are off by default.

Return to the cost estimate from step 4. Compare the output tokens generated by the application with the per-million **output** token estimate at eight concurrent requests. Subscription usage includes input tokens too.

**What you should see** — The team can account for usage by subscription and model and estimate GPU cost under stated load assumptions. These totals cannot produce an individual user’s bill.

## Profile acceptance

The walkthrough complements the [mandatory tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages). Require `platform-maas` and `platform-model-publication` to pass. Reuse valid evidence and record the date, deployed revision and observed result for each step. [Capture and review one step at a time](../README.md#visuals-and-live-evidence) in Chrome, with private details out of frame.

**Gateway transition, 2026-12-26 (CET)** — During the rollback at `c112f27`, Qwen was ready on the Foundation gateway while the MaaS model reference and both subscriptions reported **Failed**. The rollout team reported restored Foundation access, an empty HTTP 404 through MaaS and no model restart. After Qwen returned to MaaS at `198acb2`, the model reference was **Ready**, both subscriptions were **Active** and the gateway and model token policies reported `Enforced=True`. The GIFs in steps 1 and 5 show the restricted candidate before and after that check.

| Step | Evidence still needed | One live visual |
| --- | --- | --- |
| 1 | Developer view and real-user access checks. Keep the results for service accounts separate. | [Captured as ai-admin](#step-1--follow-qwen-from-private-inference-to-maas) on 2026-12-26 at `d997623`. One ready deployment, two subscriptions, one restricted policy and one listing in Demo sandbox. |
| 2 | Three valid runs and matching GPU metrics | Screenshot comparing one and eight concurrent requests |
| 3 | Completed 50-problem run and measured `pass@1` | GIF from **Coding v1** to the result |
| 4 | Agreed criteria, human approval and separate publication for the same candidate, gate 8 | Screenshot of the decision and supporting MLflow results |
| 5 | Developer policy and subscription after approval. Show enforcement separately in step 8. | [Captured as ai-admin](#step-5--govern-access-and-consumption) on 2026-12-26 after Qwen returned at `198acb2`. The restricted policy and both one-minute budgets were visible. |
| 6 | Developer access without private project access, Playground creation and isolated token debit | GIF from Qwen discovery to its answer |
| 7 | External client response and separately metered API use | Screenshot of the sanitized answer and token counts |
| 8 | Bounded test with refusal and recovery | Screenshot of success, 429 and retry |
| 9 | Matching usage intervals and an estimate with assumptions | Screenshot of subscription and model token usage |

## Explore more

**External models** are an optional Technology Preview. If enabled, identify the provider and what leaves the cluster before sending any approved synthetic request. Show provider controls, allowed access and denial. The `platform-external-models` test is mandatory whenever enabled.

## Wrap-up

Ask the developer what changed. The same Qwen deployment now serves the team through a subscription. They can use the service without seeing the private project, and the provider can explain the decision and the budget.

Revoke only the temporary key created for this session, close both sessions and preserve existing Playgrounds. Get owner approval before deleting even a session-created Playground. [Deletion removes shared resources](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_and_troubleshoot_a_playground), including the provisioned pgvector volume. Keep private evidence outside Git and repeat acceptance on the [fresh environment](../../BACKLOG.md#rhdp-validation).

## References

- Red Hat OpenShift AI 3.6 [evaluation collections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) and [credentials for evaluations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-securing_the_evaluation_platform)
- [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) and [mandatory tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages)
- Red Hat OpenShift AI 3.6 [installation verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation), [subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard), [authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) and [observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability)
- Red Hat OpenShift AI 3.6 [model discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models), [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), [inference requests](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and the [playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground)
- [Red Hat AI Services MaaS guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/index.html) inspired the sequence. It covers 3.4 and 3.5, so use the 3.6 documentation for configuration.

## Next demo

Let the approved model work on a real change in [Enterprise AI Development](../enterprise-development/README.md). After the rebuild, return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) on the fresh environment and compare the two deployments.
