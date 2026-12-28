# Models-as-a-Service

**Audience** — Platform engineers, AI administrators and application developers.

**Status** — The owner [approved the promotion](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) of Qwen on 2026-12-28, which opens it to [developers](../../gitops/platform/models/model-publication/README.md#developer-access) in [`models-as-a-service`](../../gitops/platform/ARCHITECTURE.md#deployment-stages). Access is live since that day at `a356eb3`, and both mandatory tests passed. On the same cluster, `ai-developer` used Qwen in **Demo sandbox** without access to **Private models**. The first visuals show the restricted candidate. Steps 5 and 6 show the promoted model. The [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal) already shows how access differs between accounts. Use the [readiness table](#profile-acceptance) to choose scenes. On another cluster, present the measurements as [results of the previous one](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is).

## Why this matters

The order service still [leaks customer details](../README.md#start-with-the-decision) in an error message. In [Enterprise AI Platform](../enterprise-ai-platform/README.md#step-7--try-the-model-in-a-playground), the administrator could ask Qwen how to fix it. The developer who has to fix it saw no model. How can we give that developer a coding assistant without granting access to **Private models** or asking the team to run another GPU? How do we know the service is worth sharing?

## What you'll do

Follow one Qwen deployment from private inference to a shared service. First decide whether its speed, coding results and cost justify publication. Then change sides. Try the approved model as a developer, find it in the MaaS Portal, call it from an application, and see what happens when someone reaches their token limit and what the service costs.

## The 15-minute path

One developer of the order service needs help today. Follow them from the decision to the revoked key. This path needs a running Qwen. Rehearse once before presenting. Verify the developer’s subscription before you create a key.

| Minutes | Scene | Say | Where |
| --- | --- | --- | --- |
| 2 | **The decision** | A person approved this exact model for chat and demonstrations of coding assistance, with this evidence and these limits. | [Step 4](#step-4--review-the-decision-to-approve-and-publish-qwen) |
| 2 | **Find the model** | The developer sees a service. No project, no GPU, no ticket. | [Step 7](#step-7--discover-and-consume-ai-as-a-service), Discover |
| 1 | **Know the budget** | Finding a model gives no access. The subscription does, and it says how much. | Step 7, Know the budget |
| 2 | **Get a key** | The application gets a key of its own. It ends by itself. | Step 7, Get a key |
| 3 | **Ask from the application** | The order service gets its answer, and the tokens are counted. | Step 7, Use it in an application |
| 2 | **Reach the limit** | One application cannot use up the service for the others. | [Step 8](#step-8--show-the-subscription-budget-in-action), with the developer’s key |
| 2 | **See the use** | The developer sees their own requests, the provider sees all of them. | [Step 9](#step-9--understand-usage-and-cost), parts 1 and 2 |
| 1 | **Take the key away** | One click and about a minute. Then the application is refused. | [Step 9](#step-9--understand-usage-and-cost), Finish with the key |

Everything else is optional. Steps 1–3 prove how the model was measured, step 5 shows the rules of the provider, step 6 the Playground, and the rest of step 9 the cost. Skip a page that has nothing to show, such as a usage page without records.

## Before you begin

- **On the reference cluster**, steps 1–6 and Portal discovery in step 7 were demonstrated. Step 8 has evidence for the check account. The developer key, its limit, usage views and revocation still need a live check. Steps 1 and 5–8 need a running Qwen. See the [readiness table](#profile-acceptance) and [deployment guide](../../deployment/README.md).
- **For the full session**, use separate browser sessions for `ai-admin` and `ai-developer`. The administrator acts as evaluator under the restricted policy, the developer uses the policy of the developers. Only administrators can [start evaluations](../../gitops/platform/components/evalhub/README.md#architecture) in `model-evaluation`. Bring a denied request from outside the approved audience.
- **Prepare the evidence** from the [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle). Use the existing runs, decision and bounded quota test for the same candidate. Agree on the evaluation budget in advance. A presentation needs no new load test, gateway change or access grant.
- **Keep the session private.** Use only approved synthetic prompts and public benchmark problems. Qwen processes them on the cluster. Tracing can retain prompts and answers in MLflow. Keep keys, addresses, raw traces and private data off screen. Send live requests only with approval.
- **Preview features** include the [MaaS Portal](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-access_models_with_maas), the [MaaS governance flag](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference), the metrics dashboard and the Playground database. Confirm which views the presenter can open before the session.

## Step 1 — Follow Qwen from private inference to MaaS

Turning on Models-as-a-Service gave nobody access. From 2026-12-26 until the promotion on 2026-12-28 the candidate was open to evaluators and automated checks only. Today developers may call it as well, through a policy and a subscription of their own.

Follow the model across three views as `ai-admin`. You can show the three budgets in [step 5](#step-5--govern-access-and-consumption) alongside this step.

1. In **AI hub → Models → Deployments**, select **Private models**. Find the single running **Qwen3.8 27B** deployment.
2. In **Settings → MaaS governance → Overview**, expand Qwen. Point out the subscriptions **Evaluators**, **Platform checks** and **Developers**, the policy **Qwen3.8 27B, restricted** and the separate one for the developers.
3. In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen once, marked **Ready**. The administrator can see the shared endpoint here without deploying another model.

**What you should see** — One deployment in **Private models** and one entry for the same model in the administrator’s **Demo sandbox** view. Access depends on the signed-in user.

<details>
<summary>Before the promotion, watch the restricted candidate move from the deployment list to MaaS governance and AI asset endpoints (12 seconds)</summary>

![As ai-admin, follow Qwen3.8 27B from Private models to two subscriptions and one restricted policy, then find it listed once in Demo sandbox.](media/qwen-restricted.gif)

</details>

**Verify access separately.** A visible endpoint alone cannot prove who can call it. The [access, metering and rollback evidence](../../gitops/platform/ARCHITECTURE.md#readiness-gates) had to be complete before the qualification.

1. Match the registry version, artifact digest and deployment identity to Foundation. Show the [gateway change](../../gitops/platform/ARCHITECTURE.md#private-model-serving) from `openshift-ai-inference` to `maas-default-gateway`.
2. Verify `ModelsAsAServiceReady=True` and `Enforced=True` on the required authentication and token policies. Show each subscription with its matching authorization policy.
3. Compare the evaluator’s successful request with the refusals for an account outside every audience and for missing or invalid credentials. `ai-developer` was such an account until the promotion. Show that the former route no longer answers even for a previously authorized caller.

If one of these checks fails, stop and [close the access](../../gitops/platform/models/model-publication/README.md#recovery-and-removal).

## Step 2 — Measure inference performance

Stay signed in as `ai-admin`. Open **Develop & train → Evaluations**, choose `model-evaluation` and open **Runs**. Compare the three [GuideLLM runs](../../gitops/platform/components/evalhub/README.md#architecture) with the same 2,000-token input and 256-token output target.

| Run | Ask the audience | Show |
| --- | --- | --- |
| **Latency with one user** | How long do I wait for an answer? | About 5.3 seconds for each answer and 50 tokens per second |
| **Latency with eight users** | What changes when the team joins? | 6.6 seconds, 6.7 at P95, and 311 tokens per second for all together |
| **Maximum throughput** | How much can the GPU deliver? | 627 tokens per second with up to 16 requests at once, and a busy GPU |

In **Develop & train → Experiments**, choose **Model evaluation** and open `qwen3-8-27b-qualification`. The **Runs** list in Evaluations displays throughput as a percentage. Use the units in MLflow instead.

1. Select the GuideLLM result for one user first, then eight users. In the December 26 baseline, the rows with metrics have names ending in `_0`. Verify the run identities under **Run details**.
2. Choose **Compare** and expand **Metrics**. Look for `output_tokens_per_second`, `request_latency_mean_s` and `request_latency_p95_s`.
3. Check that all three runs carry the same model digest and serving commit. The [complete table](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) includes failures, GPU use and [first-token timing from vLLM](../../gitops/platform/components/evalhub/README.md#architecture).

**What you should see** — An answer takes about a quarter longer when seven more developers join, while the GPU delivers six times as much. Read the one-user result on the left and the eight-user result on the right. Both runs completed every request.

![As ai-admin in Model evaluation, MLflow compares Qwen at one and eight concurrent requests. Throughput rose from 50.43 to 311 output tokens per second and mean latency rose from 5.312 to 6.589 seconds.](media/qwen-concurrency.jpg)

In the separate maximum throughput run, the gateway refused 10 of 128 requests at its [limit of eight for each pod](../../gitops/platform/components/redhat-connectivity-link/README.md#limitations). These are the 2026-12-26 baseline results with [kernel tuning disabled](../../gitops/platform/models/qwen3-8-27b/README.md#limitations), before flow control and the change to `medium` reasoning. The [repeated run](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) with eight users on 2026-12-28 had the same latency at 308 tokens per second.

## Step 3 — Evaluate coding capabilities

1. In **Evaluations → Gallery**, open **Coding v1**, the collection introduced in Foundation. Choose **Customize**, then **Next** twice. Show **LiveCodeBench v6**, `pass@1` and the 0.30 threshold. Choose **Cancel**.
2. Open the completed **Coding** evaluation in **Runs**. In **Overview → Metrics**, filter by `problems` to see how many were scored and solved. Match the MLflow tags to the candidate from step 2.
3. Filter by `model_answers`. Compare the total number of generated answers with the number cut short at the token limit.

**What you should see** — At the highest reasoning effort, Qwen solved 21 of 50 problems on the first attempt against hidden tests. The result of 42% exceeds the collection’s 30% threshold. Treat it as a [lower bound](../../gitops/platform/models/qwen3-8-27b/README.md#qualification). Of 81 generated answers, 56 reached the token limit.

<details>
<summary>Follow Coding v1 from the Gallery to the score and the token limit (16 seconds)</summary>

![As ai-admin in model-evaluation, inspect LiveCodeBench v6 and the December 26 result. Qwen solved 21 of 50 problems and 56 of 81 generated answers were cut short.](media/qwen-coding.gif)

</details>

The 30% threshold is a diagnostic reference. The [agreed criterion](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) is 40%. At `medium`, Qwen solved 23 of the same 50 problems on 2026-12-28, 46%. With 50 problems that is no reliable improvement. By our estimate another 22 ended at the token limit. That number is [inferred from the total counters](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28), because no report names single problems. Applying Qwen to an actual code change comes later in [Enterprise AI Development](../enterprise-development/README.md).

## Step 4 — Review the decision to approve and publish Qwen

Open the candidate’s MLflow experiment. Compare the evidence with the [criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) agreed by the owner before the decision.

| Decision | Evidence to show |
| --- | --- |
| Are the access rules and token limits enforced? | Restricted access, denial, metering, throttling and the closed direct route |
| Is it fast and capable enough for coding assistance? | The eight-request latency and the coding result |
| Does it match what Red Hat published? | [AIME 2025 and MATH-500](../../gitops/platform/models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28). MATH-500 agrees. AIME is inconclusive, because our evaluation ends an answer at 11,000 tokens and an estimated 7 of 30 problems needed more. |
| Can we afford it? | Estimated [GPU cost per million generated tokens](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) at eight concurrent requests, $3.03 for the approved candidate. At maximum throughput, about $1.49 in the baseline. |

Then show the [decision](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision): on 2026-12-28 the owner approved this artifact digest and serving configuration for chat and demonstrations by `ai-developers`. In MLflow, the [two runs behind it](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) carry the tag `promotion_decision`. For any other candidate, **stop here** while evidence is missing, failed or mismatched, or the owner has yet to approve, and keep it restricted. Advanced security evaluation and application guardrails belong to [later solution work](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion).

Show the separate Git change that opened access to the developer group, commit `3b206c0`. Review the [publication checks](../../gitops/platform/ARCHITECTURE.md#readiness-gates) for an approved consumer and a caller outside the group.

**What you should see** — Qwen stayed restricted until the approval. The visual compares two runs of the December 26 baseline, before the promotion. In **Compare Runs**, the eight-user baseline on the left costs about $3 per million output tokens. The maximum throughput run on the right costs $1.49 but includes 10 refusals. Ask whether the lower cost justifies that trade-off.

![As ai-admin in Model evaluation, compare the cost per million output tokens for Qwen in the concurrent and throughput runs. Both runs use the same private model.](media/qwen-cost.jpg)

Close with the point of this step: the audience changed, and the deployment stayed the same.

## Step 5 — Govern access and consumption

As `ai-admin`, return to **Settings → MaaS governance**. This is the provider’s side of the service. Ask the team why the same model needs three different budgets.

| Question of the provider | Where the answer is |
| --- | --- |
| Who may call the model? | The authorization policy |
| How much may they use? | The token limit of the subscription |
| Who goes first when the model is full? | The inference priority of the subscription |
| Who changed it, and when? | The history in Git |

1. Under **Authorization policies**, open **Qwen3.8 27B, restricted**. Find `rhods-admins` under **Groups** and Qwen under **Models**. Then open the policy of the developers and find `ai-developers`.
2. Under **Subscriptions**, open **Evaluators**, **Platform checks** and **Developers**. Compare **Token limits** for Qwen. Then compare **Inference priority**: 100 for the developers, 50 for the evaluators, none for the checks. When the model is full, requests of the developers go first. Keep it apart from the [priority of the subscription](../../gitops/platform/models/model-publication/README.md#two-kinds-of-priority), which only chooses a budget for a new key. Leave all settings unchanged.
3. Under **Overview**, expand Qwen and choose **Expand all** under **Subscriptions**. Compare the allowances side by side. **Platform checks** shows no group because it belongs to the [check service account](../../gitops/platform/models/model-publication/instance/platform-checks-subscription.yaml).
4. Show the same budget as [a file in Git](../../gitops/platform/models/model-publication/instance/evaluators-subscription.yaml). The page explains the rules, and Git changes them. Argo CD reverts a change made in the page.

**What you should see** — Evaluators have 1,000,000 tokens per minute for the benchmarks. The automated checks have a separate 3,000 tokens per minute so they can demonstrate throttling without exhausting the evaluator budget. Each developer has 6,000 tokens per minute. Nobody gets access by finding the model. It takes a policy and a subscription.

![Ready Qwen with Developers at 6,000 tokens per minute, Evaluators at 1,000,000 and separate authorization policies.](media/qwen-developer-budget.jpg)

**Say what the priority does not do** — It keeps no part of the GPU free and promises no speed. With room on the model, nobody waits and it changes nothing. It is a Technology Preview.

**Before you continue** — Subscription priority helps select a subscription when a key is created without an explicit choice. Confirm the developer still has no access to **Private models** before continuing.

## Step 6 — Explore the approved model

Switch to `ai-developer`. Open **Projects** and confirm **Private models** is still absent. Developers who already work in OpenShift AI try the model where they build, in Gen AI Studio.

**Before presenting** — Review the evidence for the developer paths. In OpenShift AI 3.6, [only Chat Completions enforces token limits](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference). Verify that `/v1/responses`, `/v1/messages` and every unmetered inference path are closed to consumers. If one is reachable, stop. If the Playground needs an unmetered path, keep it blocked, mark this step pending and use the metered API in step 7.

1. For the approved Playground check, record the starting token counter for this subscription and model. Keep other traffic off that subscription until you have the second reading.
2. Open **Gen AI studio → AI asset endpoints** in **Demo sandbox**. Find Qwen and select **Try in playground**. If the button is disabled and there is no shared Playground, select **Create playground** with approval, check that only Qwen is selected and choose **Create**.
3. In **Settings → Model**, confirm **Qwen3.8 27B** and **Developers**. No API key is needed here. Send the prompt from Foundation, now as the developer.

> Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.

4. Expand **Response metrics** under the reply and note the token count. Allow for the metrics refresh and check the same subscription counter again **before** sending any API traffic. If the debit is missing or ambiguous, leave this step pending. Use only a separately verified, metered API path for step 7.

**What you should see** — The developer who saw no model in Foundation gets a reply in `demo-sandbox` without running a model there. A separate rise in the Qwen token counter confirms the Playground used the selected budget.

<details>
<summary>From two visible projects to a metered Qwen answer in Demo sandbox (18 seconds)</summary>

![The developer finds Qwen in AI asset endpoints, selects Developers and receives a generic 404 recommendation. The Playground and MaaS both reported 349 tokens.](media/qwen-playground.gif)

</details>

## Step 7 — Discover and consume AI as a service

Most consumers never open OpenShift AI. They want a model, a key and an address. Stay `ai-developer` and open the [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal), at `/maas-portal/` behind the address of the dashboard. The login is the same.

1. **Discover** — Open [**Model endpoints**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models). Find Qwen with its address and model ID. There is no project, no GPU and no deployment on this page.
2. **Know the budget** — Open **API keys** and its tab [**My subscriptions**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-maas_subscription_access_level). Find the developer subscription, its models and its token limit. Red Hat says that the Portal may not show every limit. If it is missing, take it from step 5.
3. **Get a key** — Pause sharing and recording. Under [**API keys**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), create a key for this subscription that expires tomorrow, the shortest time on offer. The Portal shows it once. For a shorter life, the dashboard offers a [key for one hour](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) under **Gen AI studio → AI asset endpoints → View**. Put it straight into the terminal of the application, then resume:

   ```bash
   read -rs MAAS_API_KEY && export MAAS_API_KEY
   ```

4. **Use it in an application** — Every client for the OpenAI API works. Set `MAAS_BASE_URL` to the address from the Portal up to and including `/v1`, and `MODEL` to the model ID, and export both. Save this as `ask.py` and run it with the Python package `openai`, outside the cluster. It holds no address and no key:

   ```python
   import os
   from openai import OpenAI

   client = OpenAI(
       api_key=os.environ["MAAS_API_KEY"],
       base_url=os.environ["MAAS_BASE_URL"],
       max_retries=0,
   )
   stream = client.chat.completions.create(
       model=os.environ["MODEL"],
       messages=[{"role": "user", "content": "Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences."}],
       stream=True,
       stream_options={"include_usage": True},
   )
   for chunk in stream:
       if chunk.choices:
           print(chunk.choices[0].delta.content or "", end="", flush=True)
       if chunk.usage:
           print("\n", chunk.usage)
   ```

   Name both values as shown. Without a base URL the client would send our key to the public address of OpenAI. Here a missing variable stops the program before it sends anything. Without retries, one run is one request. Keep `stream_options` as shown. With `continuous_usage_stats` the output [would not be counted](../../gitops/platform/components/models-as-a-service/README.md#limitations).

5. Show only the answer and the token counts, which come at the end. Qwen reasons first, so nothing appears for a while. The program streams, because the public address [cuts a connection that is silent for 60 seconds](../../gitops/platform/components/redhat-connectivity-link/README.md#limitations).

**What you should see** — From finding the model to the first answer in a few minutes, without a ticket and without access to **Private models**. The answer carries input, output and total tokens, and they count against the developer’s subscription. This request cannot establish what the Playground consumed.

![In My subscriptions, the developer expands Developers to see Qwen3.8 27B and the 6,000-token allowance for one minute. No key has been issued yet.](media/developers-subscription.jpg)

**Compare the two accounts** — Open the Portal as `ai-admin` in the second browser session. Each account finds only the models of its own subscriptions. Before the promotion `ai-developer` found no model, no subscription and no key, as the owner saw on 2026-12-28. The button **Create API key** was visible all the same. After promotion, the same account saw one Ready model, Qwen, and one subscription, **Developers**. Expand the row using **Details** to see the limit before creating a key.

**Say this too** — The Portal is a Technology Preview. It is a place to consume models and not to manage them. Keep the key until the end of step 9.

## Step 8 — Show the subscription budget in action

**With the developer’s own key** — This is the version for the audience. In the terminal of step 7, repeat the request until the budget is used up. It stops at the first refusal:

```bash
for attempt in 1 2 3 4 5; do python3 ask.py || break; done
```

*Expect* some answers, then `RateLimitError` with HTTP 429. After the window the same key works again. The developer has [6,000 tokens a minute](../../gitops/platform/models/model-publication/README.md#developer-access). If the answers stay below that, use the test below, and do not lower a limit for the presentation. This has not been shown live yet.

**As a fallback** — Replay the [quota test](../../gitops/platform/components/models-as-a-service/README.md#verify) in a terminal. It takes about two minutes, needs a running Qwen and uses only the small budget of the subscription **Platform checks**. Keep the shared limits unchanged.

```bash
./deployment/deploy.sh test --component platform-maas
```

1. Point out the line with the tokens of the last answered request. It exceeds the allowance of 3,000 tokens a minute.
2. Point out the refusal with HTTP 429 that follows, then the line that says the same key works again after the window.

**What you should see** — In both versions an admitted answer can finish even if it takes the total over budget. The [next request](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) is refused until the allowance resets. A 401 or 403 indicates an access problem and cannot demonstrate throttling.

## Step 9 — Understand usage and cost

Four people ask about the same requests, and each one has a view of their own. Go from the first to the last. Keep the time range of steps 6–8, and leave the quota test out of the developer’s numbers.

| Who asks | Question | Where |
| --- | --- | --- |
| The developer | What did I use? | MaaS Portal, **Observability → My Usage** |
| The provider | Who used what? | OpenShift AI, **Observe & monitor → Metrics → Usage**, as `ai-admin` |
| The owner of a budget | What did a subscription consume, and was anyone refused? | OpenShift console, **Observe → Metrics**, with the counters below |
| Who pays for the GPU | How long was it held, and was it busy? | [Showback queries](../../gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback) |

1. **Personal use** — As `ai-developer`, open [**My Usage**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-review_your_maas_usage) in the Portal and view it by API key. Find the request of step 7. Records can arrive late. An account that never sent a request may find an empty page, or none at all.
2. **Everyone’s use** — As `ai-admin`, open **Usage** in the dashboard. *Expect* the use of all accounts, by subscription and model. [Administrators of OpenShift AI](../../gitops/platform/components/openshift-ai/README.md#usage-dashboards) see who used what, but no prompt and no answer. Then show that both accounts find only their own records under **My Usage**, and that `ai-developer` has no tab **Usage**. Stop and report it if `ai-developer` sees a record of another person.
3. **Subscription accounting** — Compare the counters below for the developer subscription.
4. **GPU showback** — Compare two numbers for the same day: the hours that the project held the GPU, and how busy it was. On 2026-12-26 it had been held for 10.4 hours and was busy for a tenth of them. Ask who should pay for the rest. This works with the GPU paused, as long as the last use is within seven days.

| What to compare | [MaaS counter](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability) | What it can show |
| --- | --- | --- |
| Playground and API consumption in separate intervals | `authorized_hits` | Tokens by subscription and model |
| Successful requests | `authorized_calls` | Calls by subscription across models |
| The client’s HTTP 429 | `limited_calls` | A rise in refusals for the subscription |

Show the change between readings. The benchmarks of the evaluators [count with their input only](../../gitops/platform/components/models-as-a-service/README.md#limitations), so compare ordinary requests. Explain why the client record proves who received the 429 while the counter only names the subscription.

Return to the cost estimate from step 4. Compare the output tokens generated by the application with the per-million **output** token estimate at eight concurrent requests. Subscription usage includes input tokens too.

**Finish with the key** — In the Portal, open **API keys** and [revoke](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) the key of step 7. The Portal shows it as **Revoked** at once, but the gateway remembers a valid key [for up to 60 seconds](../../gitops/platform/components/openshift-ai/README.md#maas-portal) and may still answer. Use the time for the summary below. After 90 seconds, as in our [functional test](../../gitops/platform/components/models-as-a-service/README.md#verify), run the application once more. *Expect* HTTP 401. The usage records stay. Then remove the key from the terminal:

```bash
unset MAAS_API_KEY
```

**What you should see** — One request, seen by the person who sent it, by the provider and in the budget, and a GPU whose cost depends on more than tokens. Access ends with one click and about a minute of patience. These numbers attribute usage. Red Hat does not intend them for billing.

![Before promotion over the last seven days, ai-developer sees zero requests in the Portal’s My Usage above. In OpenShift AI below, ai-admin sees 11 requests, 184 tokens and one active user across all accounts.](media/maas-usage.jpg)

**About this visual** — It was captured before the promotion, with both views set to **Last 7 days**. The developer saw no requests, so the displayed 100% success rate tells us nothing about access. Repeat the comparison after the developer’s first request.

## Profile acceptance

The walkthrough complements the [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance). Require `platform-maas` and `platform-model-publication` to pass. Reuse valid evidence and record the date, deployed revision and observed result for each step. [Capture and review one step at a time](../README.md#visuals-and-live-evidence) in Chrome, with private details out of frame.

**Gateway transition, 2026-12-26 (CET)** — During the rollback at `c112f27`, Qwen was ready on the Foundation gateway while the MaaS model reference and both subscriptions reported **Failed**. The rollout team reported restored Foundation access, an empty HTTP 404 through MaaS and no model restart. After Qwen returned to MaaS at `198acb2`, the model reference was **Ready**, both subscriptions were **Active** and the gateway and model token policies reported `Enforced=True`. The GIF in step 1 shows the restricted candidate. Step 5 shows the later developer policy.

**Readiness, 2026-12-28** — *Now* means that the step works with the GPU paused. [Without a running Qwen](../../gitops/platform/models/model-publication/README.md#limitations) the governance pages show failed subscriptions, so resume it before you present steps 1 and 5.

| Step | Can be shown | Evidence still needed | One live visual |
| --- | --- | --- | --- |
| 1 | With Qwen | The developer’s Playground request succeeded in step 6. The API key check remains open. | Before the promotion. [Captured as ai-admin](#step-1--follow-qwen-from-private-inference-to-maas) on 2026-12-26 at `d997623`. One ready deployment, two subscriptions, one restricted policy and one listing in Demo sandbox. |
| 2 | Now, from MLflow | None. The run with eight users was repeated on the candidate on 2026-12-28. | [Captured as ai-admin](#step-2--measure-inference-performance) on 2026-12-28 at `0a092d2`. The 2026-12-26 MLflow runs show 50.43 and 311 output tokens per second. |
| 3 | Now | None. The run at `medium` scored 46% on 2026-12-28, with an estimated 22 of 50 problems cut. The visual shows the earlier run. | [Captured as ai-admin](#step-3--evaluate-coding-capabilities) on 2026-12-28 at `0a092d2`. The 2026-12-26 run scored 42% and recorded 56 truncated answers. |
| 4 | Now. Approved on 2026-12-28 and published separately at `3b206c0`. | A visual of the decision and of the separate publication | Before the promotion. [Captured as ai-admin](#step-4--review-the-decision-to-approve-and-publish-qwen) on 2026-12-28 at `0a092d2`. MLflow shows the December 26 cost comparison only. |
| 5 | With Qwen | None for the budget comparison. Test enforcement in step 8. | [Captured as ai-admin](#step-5--govern-access-and-consumption) on 2026-12-28 after promotion. Two policies and three subscriptions. |
| 6 | With Qwen | None for this cluster. | [Captured as ai-developer](#step-6--explore-the-approved-model) on 2026-12-28 at `5ef3faf`. Only Demo sandbox and Model evaluation appeared. Created the Playground in Demo sandbox. Before API traffic, Developers went from no Qwen series to one call and 349 tokens, matching Response metrics. |
| 7 | With Qwen | Call Qwen with a developer key. | [Captured as ai-developer](#step-7--discover-and-consume-ai-as-a-service) on 2026-12-28 at `5ef3faf`. One Ready model, one subscription, 6,000 tokens per minute and zero active keys. |
| 8 | With Qwen and the Platform checks subscription. | The 429 with the key of `ai-developer`. The check account passed again on 2026-12-28 at `a356eb3`: 429 after 3,536 tokens, then an answer with the same key | **Missing** — Screenshot of success, 429 and retry |
| 9 | Personal and provider views. The Playground debit is confirmed in step 6. | Compare both views after API use and verify revocation. | Before the promotion. [Captured both roles](#step-9--understand-usage-and-cost) on 2026-12-28 at `0a092d2`. Over seven days both personal views showed zero requests. The provider saw 11 requests and 184 tokens. The developer’s OpenShift AI tabs were **Models** and **My Usage** only. |

## Explore more

**The same gateway for a model that runs elsewhere.** This scene needs no GPU. It needs [external models](../../gitops/platform/models/external-models/README.md) and costs a fraction of a cent.

1. As `ai-admin`, open **Settings → MaaS governance** and compare **GPT-6 Luna (external)** with Qwen. Both have a restricted policy and a budget. Say plainly that OpenAI processes every request to Luna.
2. Create a key for the subscription **External model evaluators** with a short expiry and send one harmless request:

   > Explain in one sentence why a team would share one model service.

3. With a running Qwen, repeat it with a key of another subscription. The gateway should refuse it, and nothing leaves the cluster. This part has not been shown live yet.

**What you should see** — One address, one kind of key and one place for token budgets, wherever the model runs. A token budget is no limit on the bill of the provider, which needs [limits of its own](../../gitops/platform/models/external-models/README.md#limit-the-spending-at-openai). The private model keeps its data on the cluster, and the external one does not. Never use information about the cluster, credentials, source code or customer data here. The [status](../../gitops/platform/models/external-models/README.md) says whether this ran live. A visual is still to be captured.

## Wrap-up

Ask the developer what changed. The same Qwen deployment now serves the team through a subscription. They found it, got a key and used it by themselves, without seeing the private project. The provider can explain the decision, the budget and the cost.

Confirm that the temporary key of this session is revoked, close both sessions and preserve existing Playgrounds. Get owner approval before deleting even a session-created Playground. [Deletion removes shared resources](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_and_troubleshoot_a_playground), including the provisioned pgvector volume. Keep private evidence outside Git and repeat acceptance on the [fresh environment](../../BACKLOG.md#rhdp-validation).

## References

- Red Hat OpenShift AI 3.6 [evaluation collections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) and [credentials for evaluations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-securing_the_evaluation_platform)
- [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) and [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance)
- Red Hat OpenShift AI 3.6 [installation verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation), [subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard), [authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) and [observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability)
- Red Hat OpenShift AI 3.6 [model discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models), [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), [inference requests](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and the [playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground)
- [Red Hat AI Services MaaS guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/index.html) inspired the sequence. It covers 3.4 and 3.5, so use the 3.6 documentation for configuration.

## Next demo

Let the approved model work on a real change in [Enterprise AI Development](../enterprise-development/README.md). After the rebuild, return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) on the fresh environment and compare the two deployments.
