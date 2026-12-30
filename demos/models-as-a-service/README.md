# Models-as-a-Service

**Audience** — Platform engineers, AI administrators and application developers.

**Status** — The owner [approved Qwen for developer chat and demonstrations](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) on 2026-12-28. `ai-developer` used the Playground and a personal API key on the reference cluster and again on the fresh one. Step 1 follows the deployment. Steps 2–4 use the restricted candidate’s history. Steps 5–9 show the promoted service. Step 10 adds models of external providers, and steps 11 and 12 add governed tools. All three are deployed and passed their functional tests. Step 11 ran in the browser as `ai-developer` on 2026-12-29, after the owner [approved the tools for Qwen](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1). Step 10 still needs such a run. See [profile acceptance](#profile-acceptance) for the evidence, and the [fresh environment](#fresh-environment) for the results there and the owner’s acceptance.

## Why this matters

The order service still [leaks customer details](../README.md#start-with-the-decision) in an error message. In [Enterprise AI Platform](../enterprise-ai-platform/README.md#step-7--try-the-model-in-a-playground), the administrator could try Qwen privately. The developer who has to fix it saw no model. How can we give that developer a coding assistant without granting access to **Private models** or asking the team to run another GPU? How do we know the service is worth sharing?

## What you'll do

Follow one Qwen deployment from private inference to a shared service. First decide whether its speed, coding results and cost justify publication. Then change sides. Try the approved model as a developer, find it in the MaaS Portal, call it from an application, and track the tokens the application used. Finish with the wider offer: external models under the same rules, and an assistant that looks at the cluster with approved tools.

## The 15-minute path

One developer of the order service needs help today. Follow them from the publication decision to their first application response and usage record. This path needs a running Qwen. Rehearse once before presenting. Verify the developer’s subscription before you create a key.

| Minutes | Scene | Say | Where |
| --- | --- | --- | --- |
| 2 | **The decision** | A person approved this exact model for chat and demonstrations of coding assistance, with this evidence and these limits. | [Step 4](#step-4--review-the-decision-to-approve-and-publish-qwen) |
| 2 | **Try Qwen** | Ask about the order service in the shared Playground. | [Step 6](#step-6--explore-the-approved-model) |
| 2 | **Find the model** | The developer sees a service. The platform team manages the deployment and GPU. | [Step 7](#step-7--discover-and-consume-ai-as-a-service), Discover |
| 1 | **Know the budget** | The policy grants access. The subscription sets the budget. | Step 7, Know the budget |
| 2 | **Get a key** | Create a short-lived application key off screen. | Step 7, Get a key |
| 3 | **Ask from the application** | The order service gets its answer, and the tokens are counted. | [Step 8](#step-8--ask-qwen-from-an-application) |
| 2 | **See the use** | Check how many tokens the application used. | [Step 9](#step-9--understand-usage-and-cost), My Usage |
| 1 | **Take the key away** | Revoke the temporary key off screen when the demo ends. | [Step 9](#step-9--understand-usage-and-cost), Finish with the key |

Everything else is optional. Steps 1–3 prove how the model was measured, step 5 shows the rules of the provider, steps 10–12 widen the offer, and the provider can explain GPU costs in the optional discussion. Skip a page that has nothing to show, such as a usage page without records.

## Before you begin

### Reproducing this walkthrough on a fresh environment

Follow the [deployment guide](../../deployment/README.md#start-on-a-new-cluster), which deploys both profiles with one command. Keep these checks separate from the presentation.

- **Stage 08** — Verify enforcement and confirm that `ai-developer` sees no MaaS model in OpenShift AI. The Portal comes later.
- **Stage 09** — Brings usage, the Portal, and the MCP servers and the MCP Gateway for steps 11 and 12. Confirm that they are ready. Prepare a shared Playground in **Demo sandbox** if needed, with storage approval. Use an approved synthetic request to populate **My Usage**. Revoke the temporary key after the session.
- **Stage 10** — Git [grants developer access](../../deployment/README.md#who-gets-access-at-stage-10) to the approved model. Announce the service only after the mandatory MaaS tests have passed.
- **Stage 11** — Optional, for step 10. Set the [limits at each provider](../../gitops/platform/models/external-models/README.md#limit-the-spending) first.

A new MLflow instance has no reference runs. For steps 2–4, use the [recorded results and decision](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) for the approved candidate. Do not repeat benchmarks to populate a demo. For a new candidate, stop before granting developer access and follow the [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle).

### Presenter preparation

- **On both clusters**, the developer completed steps 6–9, including personal usage and key revocation. Steps 1, 5–8, 10 and 11 need a running Qwen. Use the [readiness table](#profile-acceptance) to select scenes.
- **For the full session**, use [separate private sessions](../README.md#visuals-and-live-evidence) in dark mode for `ai-admin` and `ai-developer`. The administrator acts as evaluator under the restricted policy, the developer uses the **Developers** subscription. Only administrators can [start evaluations](../../gitops/platform/components/evalhub/README.md#architecture) in `model-evaluation`.
- **Prepare the evidence** from the [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle). Use the existing runs, decision and bounded quota test for the same candidate. Agree on the evaluation budget in advance. A presentation needs no new load test, gateway change or access grant.
- **Keep the session private.** Use only approved synthetic prompts and public benchmark problems. Qwen processes them on the cluster. In step 10 the prompt goes to external providers. In steps 11 and 12 the answers describe the cluster, so check a recording for internal names and addresses before you share it. Tracing can retain prompts and answers in MLflow. Keep keys, addresses, raw traces and private data off screen. Send live requests only with approval.
- **Preview features** include the [MaaS Portal](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-access_models_with_maas), the [MaaS governance flag](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference), the metrics dashboard and the Playground database. Confirm which views the presenter can open before the session.

## Step 1 — Follow Qwen from private inference to MaaS

Turning on Models-as-a-Service gave nobody access. From 2026-12-26 until the promotion on 2026-12-28 the candidate was open to evaluators and automated checks only. Today developers may call it as well, through a policy and a subscription of their own.

Follow the model across three views as `ai-admin`. You can show the budgets in [step 5](#step-5--govern-access-and-consumption) alongside this step.

1. In **AI hub → Models → Deployments**, select **Private models**. Find the single running **Qwen3.8 27B** deployment.
2. In **Settings → MaaS governance → Overview**, expand Qwen. Point out the subscriptions **Evaluators**, **Platform checks** and **Developers**, the policy **Qwen3.8 27B, restricted** and the separate one for the developers. The list also shows **Coding assistants** and **OpenShift Lightspeed** as budgets of their own.
3. In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen once, marked **Ready**. The administrator can see the shared endpoint here without deploying another model.

**What you should see** — One deployment in **Private models** and one entry for the same model in the administrator’s **Demo sandbox** view. Access depends on the signed-in user.

<details>
<summary>Before the promotion, watch the restricted candidate move from the deployment list to MaaS governance and AI asset endpoints (12 seconds)</summary>

![As ai-admin, follow Qwen3.8 27B from Private models to two subscriptions and one restricted policy, then find it listed once in Demo sandbox.](media/qwen-restricted.gif)

</details>

## Step 2 — Measure inference performance

On a fresh cluster, show the recorded comparison below. Where the original runs exist, stay signed in as `ai-admin`. Open **Develop & train → Evaluations**, choose `model-evaluation` and open **Runs**. Compare the three [GuideLLM runs](../../gitops/platform/components/evalhub/README.md#architecture) with the same 2,000-token input and 256-token output target.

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
2. Use the recording below on a fresh cluster. Where the original runs exist, open the completed **Coding** evaluation in **Runs**. In **Overview → Metrics**, filter by `problems` to see how many were scored and solved. Match the MLflow tags to the candidate from step 2.
3. Filter by `model_answers`. Compare the total number of generated answers with the number cut short at the token limit.

**What you should see** — At the highest reasoning effort, Qwen solved 21 of 50 problems on the first attempt against hidden tests. The result of 42% exceeds the collection’s 30% threshold. Treat it as a [lower bound](../../gitops/platform/models/qwen3-8-27b/README.md#qualification). Of 81 generated answers, 56 reached the token limit.

<details>
<summary>Follow Coding v1 from the Gallery to the score and the token limit (16 seconds)</summary>

![As ai-admin in model-evaluation, inspect LiveCodeBench v6 and the December 26 result. Qwen solved 21 of 50 problems and 56 of 81 generated answers were cut short.](media/qwen-coding.gif)

</details>

The 30% threshold is a diagnostic reference. The [agreed criterion](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) is 40%. At `medium`, Qwen solved 23 of the same 50 problems on 2026-12-28, 46%. With 50 problems that is no reliable improvement. By our estimate another 22 ended at the token limit. That number is [inferred from the total counters](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28), because no report names single problems. Applying Qwen to an actual code change comes later in [Enterprise AI Development](../enterprise-development/README.md).

## Step 4 — Review the decision to approve and publish Qwen

Use the [recorded scorecard](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) or the original MLflow experiment. Compare the evidence with the [criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) agreed by the owner before the decision.

| Decision | Evidence to show |
| --- | --- |
| Are the access rules and token limits enforced? | Restricted access, denial, metering, throttling and the closed direct route |
| Is it fast and capable enough for coding assistance? | The eight-request latency and the coding result |
| Does it match what Red Hat published? | [AIME 2025 and MATH-500](../../gitops/platform/models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28). MATH-500 agrees. AIME is inconclusive, because our evaluation ends an answer at 11,000 tokens and an estimated 7 of 30 problems needed more. |
| Can we afford it? | Estimated [GPU cost per million generated tokens](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) at eight concurrent requests, $3.03 for the approved candidate. At maximum throughput, about $1.49 in the baseline. |

Then show how the decision became access. These are three separate things, and a person made the second one.

| | What to show |
| --- | --- |
| **The evidence** | The two runs that decided, with eight users and with the coding problems. In the original MLflow instance [both carry](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) the tags `promotion_decision`, `promotion_decided_on` and `promotion_scope`. Choose **Columns** to see them. The two mathematics runs only support the comparison. |
| **The decision** | The [record](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) of 2026-12-28 names one artifact digest, one serving configuration, one use and one audience. It also names what the owner knew: an estimated 22 cut problems count as unsolved. |
| **The publication** | [Commit `3b206c0`](https://github.com/adnan-drina/rhai-demo/commit/3b206c0) adds the policy and the subscription for `ai-developers`. It changes nothing in the deployment of the model. |

For any other candidate, **stop here** while evidence is missing, failed or mismatched, or the owner has yet to approve, and keep it restricted. Advanced security evaluation and application guardrails belong to [later solution work](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion).

**What you should see** — The commit names the approval, its scope and the budget. Before it, only evaluators and checks could call Qwen.

![The commit that published Qwen. Its message says that the project owner approved the promotion on 2026-12-28, and that it adds one policy and one subscription for ai-developers with 6,000 tokens a minute.](media/qwen-promotion.jpg)

<details>
<summary>What the decision weighed: the cost per million output tokens in two baseline runs</summary>

In **Compare Runs**, the eight-user baseline of December 26 on the left costs about $3 per million output tokens. The maximum throughput run on the right costs $1.49 but includes 10 refusals. Ask whether the lower cost justifies that trade-off.

![As ai-admin in Model evaluation, compare the cost per million output tokens for Qwen in the concurrent and throughput runs. Both runs use the same private model.](media/qwen-cost.jpg)

</details>

Close with the point of this step: the audience changed, and the deployment stayed the same.

## Step 5 — Govern access and consumption

As `ai-admin`, return to **Settings → MaaS governance**. This is the provider’s side of the service. Ask the team why the same model needs several budgets.

| Question of the provider | Where the answer is |
| --- | --- |
| Who may call the model? | The authorization policy |
| How much may they use? | The token limit of the subscription |
| Who goes first when the model is full? | The inference priority of the subscription |
| Who changed it, and when? | The history in Git |

1. Under **Authorization policies**, open **Qwen3.8 27B, restricted**. Find `rhods-admins` under **Groups** and Qwen under **Models**. Then open the policy of the developers and find `ai-developers`.
2. Under **Subscriptions**, open **Evaluators**, **Platform checks** and **Developers**. **Coding assistants** and **OpenShift Lightspeed** are budgets of the solutions. Compare **Token limits** for Qwen. Then compare **Inference priority**: 100 for the developers, 50 for the evaluators, none for the checks. The scheduler can favor queued developer requests. This does not guarantee a response time. Keep it apart from the [priority of the subscription](../../gitops/platform/models/model-publication/README.md#two-kinds-of-priority), which only chooses a budget for a new key. Leave all settings unchanged.
3. Under **Overview**, expand Qwen and choose **Expand all** under **Subscriptions**. Compare the allowances side by side. **Platform checks** shows no group because it belongs to the [check service account](../../gitops/platform/models/model-publication/instance/platform-checks-subscription.yaml).
4. Show the same budget as [a file in Git](../../gitops/platform/models/model-publication/instance/evaluators-subscription.yaml). The page explains the rules, and Git changes them. Argo CD reverts a change made in the page.

**What you should see** — Evaluators have 1,000,000 tokens per minute for the benchmarks. The automated checks have a separate 3,000 tokens per minute so they can demonstrate throttling without exhausting the evaluator budget. Each developer has 6,000 tokens per minute. Nobody gets access by finding the model. It takes a policy and a subscription.

![Ready Qwen with Developers at 6,000 tokens per minute, Evaluators at 1,000,000 and separate authorization policies.](media/qwen-developer-budget.jpg)

*Captured on 2026-12-28, before the budgets of the two solutions.*

**Say what the priority does not do** — It keeps no part of the GPU free and promises no speed. With room on the model, nobody waits and it changes nothing. It is a Technology Preview.

**Before you continue** — Subscription priority helps select a subscription when a key is created without an explicit choice. Confirm the developer still has no access to **Private models** before continuing.

## Step 6 — Explore the approved model

Switch to `ai-developer`. Open **Projects** and confirm **Private models** is still absent. Developers who already work in OpenShift AI try the model where they build, in Gen AI Studio.

1. Open **Gen AI studio → AI asset endpoints** in **Demo sandbox**. Find Qwen and select **Try in playground**. If the button is disabled and there is no shared Playground, select **Create playground** with approval, check that only Qwen is selected and choose **Create**.
2. In **Settings → Model**, confirm **Qwen3.8 27B** and **Developers**. If **Coding assistants** is offered too, leave it to the assistants in an IDE. No API key is needed here. Send the prompt from Foundation, now as the developer.

> Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.

3. Open **Response metrics** and read the token count for this reply. Which subscription did you select?

**What you should see** — The developer who saw no model in Foundation gets a reply in `demo-sandbox` without running a model there. The model settings show **Developers**. The reply suggests how to keep customer details out of the error message.

<details>
<summary>From two visible projects to a metered Qwen answer in Demo sandbox (18 seconds)</summary>

![The developer finds Qwen in AI asset endpoints, selects Developers and receives a generic 404 recommendation. The Playground and MaaS both reported 349 tokens.](media/qwen-playground.gif)

</details>

## Step 7 — Discover and consume AI as a service

The order service needs a model ID, an endpoint and an API key. Stay `ai-developer` and open the [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal), at `/maas-portal/` behind the address of the dashboard. The login is the same.

1. **Discover** — Open [**Model endpoints**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models). Find Qwen with its address and model ID. There is no project, no GPU and no deployment on this page.
2. **Know the budget** — Open **API keys** and its tab [**My subscriptions**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-maas_subscription_access_level). Find **Developers**, its models and its token limit. The second budget, [**Coding assistants**](../../gitops/platform/models/model-publication/README.md#coding-assistants), appears here too. Red Hat says that the Portal may not show every limit. If it is missing, take it from step 5.
3. **Get a key** — Pause sharing and recording. Under [**API keys**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), create a key for **Developers** that expires tomorrow, the shortest time on offer. The Portal shows it once. For a shorter life, the dashboard offers a [key for one hour](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) under **Gen AI studio → AI asset endpoints → View**. Put it straight into the terminal of the application, then resume:

   ```bash
   read -rs MAAS_API_KEY && export MAAS_API_KEY
   ```

**What you should see** — One ready Qwen endpoint and the subscription **Developers**. Expand **Developers** to see the allowance of 6,000 tokens per minute. Keep your key private until you revoke it after step 9.

![In My subscriptions, the developer expands Developers to see Qwen3.8 27B and the 6,000-token allowance for one minute. No key has been issued yet.](media/developers-subscription.jpg)

## Step 8 — Ask Qwen from an application

1. As `ai-developer`, use the key from step 7. Use a client that supports streaming Chat Completions. Set `MAAS_BASE_URL` to the address from the Portal up to and including `/v1`, and `MODEL` to the model ID, and export both. Save this as `ask.py` and run it with the Python package `openai`, outside the cluster. It reads the address and key from the environment.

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

2. Show only the answer and the token counts, which come at the end. Qwen reasons first, so nothing appears for a while. The program streams, because the public address [cuts a connection that is silent for too long](../../gitops/platform/components/redhat-connectivity-link/README.md#limitations).

**What you should see** — Qwen suggests a response for a missing order. The application receives HTTP 200 from MaaS. The 404 in the answer is the status Qwen recommends for the order service. The final usage record shows how many tokens the request used.

![Formatted excerpt of the live developer response. Qwen suggests ORDER_NOT_FOUND and a generic message. The request used 39 input and 513 output tokens.](media/developer-reply.png)

The answer avoids customer details but adds a message our [team standard](../README.md#start-with-the-decision) omits. How would the developer know which fields the team allows?

## Step 9 — Understand usage and cost

Stay signed in as `ai-developer`. What did that answer cost in tokens?

1. In the MaaS Portal, open **Observability → [My Usage](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-review_your_maas_usage)**. Choose a period that includes step 8 and expand **Overview**.
2. Select Qwen and filter by the application’s key. Compare the usage with the token count at the end of the reply. Allow time for the dashboard to refresh.

**What you should see** — **Total tokens** and **Total requests** show your own consumption. Use a short time range to isolate the application call. Token counts measure use, while GPU charges depend on how long the worker runs.

![The developer’s My Usage overview in the MaaS Portal shows 7K tokens and four requests over the selected period, including the separate budget check.](media/developer-usage.jpg)

**Finish with the key** — Stop sharing, revoke the temporary key under **API keys** and follow the [private check](#profile-acceptance).

**Optional provider discussion** — As `ai-admin`, open **Observe & monitor → Metrics → Usage** in OpenShift AI. Select the same time range and find the developer’s row for Qwen. Compare the tokens with [GPU showback](../../gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback). On December 26 the project had held its GPU for 10.4 hours at about 10% average utilization. Who pays for idle capacity?

## Step 10 — Compare private and external models

Some tasks may need a model that the team cannot run itself. Do developers then need a second kind of key and a bill of their own? Sign in as `ai-admin`, who evaluates the external models. Developers have no access to them.

**Before you start** — Stage 11 is optional. Present this step only with the [limits at each provider](../../gitops/platform/models/external-models/README.md#limit-the-spending) in place and approval for a few paid requests, less than a cent together. **Everything you type here leaves the cluster.** Use only the prompt below.

1. **Find them in one place** — In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen beside **GPT-6 Luna (external)**, **Claude Sonnet 5.5 (external)** and **Nemotron 3.5 Super (external)**. Their descriptions say where each one runs.
2. **Compare the rules** — In **Settings → MaaS governance**, open the subscription **External model evaluators**. Each model has its own budget for 24 hours. The policy **External models, restricted** admits evaluators and automated checks only.
3. **Ask one of them** — Pause sharing. Under **AI asset endpoints → View**, create a key for **External model evaluators** that lasts one hour. Run the program of [step 8](#step-8--ask-qwen-from-an-application) with this key, the [address for all models](../../gitops/platform/models/external-models/README.md#architecture), the ID of the external model, and this prompt in place of the one about the orders API:

   > Explain in one sentence why a team would share one model service.

4. **Find the tokens** — In **Observe & monitor → Metrics → Usage**, select the external model. Its tokens stand in the same place as those of Qwen. Use Claude or Nemotron for this. MaaS counts only [streamed chats](../../gitops/platform/models/external-models/README.md#limitations) of GPT-6 Luna.

| | Private Qwen | External models |
| --- | --- | --- |
| Where the prompt goes | Stays on the cluster | To OpenAI, Anthropic or NVIDIA. NVIDIA’s trial may use it to improve its products. |
| What it costs | The GPU, also while nobody asks | Each token, at the [price of the provider](../../gitops/platform/models/external-models/README.md) |
| What the token budget does | Shares the GPU among the users | Slows the use down. Only the provider can limit its bill. |
| Who has access today | Evaluators, developers and both demo users in OpenShift Lightspeed | Evaluators only |

**What you should see** — One catalog, one kind of key and one usage page for four models. The rules are the same, and the data boundary is not. Revoke the key at the end.

![As ai-admin in Demo sandbox, AI asset endpoints lists Claude Sonnet 5.5, GPT-6 Luna, Nemotron 3.5 Super and Qwen3.8 27B, all Ready. Three of them are marked external.](media/four-models.jpg)

## Step 11 — Give Qwen access to OpenShift

Ask Qwen which models run on our platform, and it can only guess. A model needs tools to look, and tools need rules of their own. Sign in as `ai-developer` and work in **Demo sandbox**.

1. **See what an administrator approved** — In **Gen AI studio → AI asset endpoints**, open the tab **MCP servers**. Red Hat’s catalog under **AI hub → MCP servers** holds many more servers. Only the ones that the Platform registered for this project appear here.
2. **Choose one server** — Select OpenShift-MCP, listed as `io.github.openshift/openshift-mcp` and **Ready**, and then **Try in Playground**. It offers five tools, and all of them only read.
3. **Set up the assistant** — Use the settings below. The [prompt](prompts/openshift-ops-assistant.md) tells Qwen where to look, and to state nothing without a tool call.

   | Setting | Value |
   | --- | --- |
   | Model | **Qwen3.8 27B** with the subscription **Coding assistants** |
   | Prompt | `openshift-ops-assistant`, latest version. If it is missing, paste the [text](prompts/openshift-ops-assistant.md) and save it under this name. |
   | MCP | **OpenShift-MCP** only, with its five tools. It asks for no token. |
   | Temperature | 0.2 |
   | Knowledge, guardrails | Off |

4. **Ask about the platform**, and open the tool calls above the answer.

   > Which private models are deployed on our platform? Check their actual status and tell me whether they are ready to serve requests.

5. Ask who may use what you just found.

   > Who can use Qwen, and what are their token budgets?

**What you should see** — Qwen calls the tools first and answers from their results: one private model, its state, and the budgets that you saw in [step 5](#step-5--govern-access-and-consumption). A statement without a tool call behind it is a guess, so say so.

**Whose permission was that?** — Not the developer’s, who cannot open **Private models**. OpenShift-MCP reads with an account of its own, which the Platform limited to this information. Everybody who may use this project gets the same answer. Step 12 shows the other way.

**Why another subscription** — Each look at the cluster goes back to the model as text. Our two questions used 18,745 and 16,483 tokens, while **Developers** allows 6,000 a minute.

**Keep it private** — Never choose an external model here. The tool results describe the cluster and would go to its provider. The Playground, the catalog, the registry and this discovery are Technology Previews. The assistant is a set of settings and no saved agent, so it ends with the session.

![As ai-developer, find two approved MCP servers in Demo sandbox. Qwen reports one private model as ready, shows the two tool calls behind the answer, and lists five callers with their token budgets.](media/ops-assistant.gif)

*Captured as `ai-developer` on 2026-12-29 at `577ed49`. Every statement matched the cluster. The second server in the picture has since moved behind the MCP Gateway.*

## Step 12 — Govern access to tools

Which tools may an assistant use, and whose permissions count? The MCP Gateway answers both at one shared entrance. This step needs no running model and no GPU.

1. **Show the selection** — Open the [virtual server](../../gitops/platform/components/openshift-mcp-servers/instance/gateway-extension.yaml) in Git. `lightspeed` names the six tools that an assistant finds at the gateway to investigate. All of them only read. The one tool that changes something stands apart in `lightspeed-remediation`, for [AI Ops](../ai-ops/README.md).
2. **Knock at the door** — An operator of the Platform runs the functional test in a terminal. It calls the gateway as three accounts with different permissions.

   ```bash
   ./deployment/deploy.sh test --component platform-mcp-servers
   ```

**What you should see** — Two lines tell the story. The gateway refuses a caller without a token and an account outside the audience. Then it offers the tools of the virtual server, and one of them returns the published model to a permitted account. The other lines show [what stays closed](../../gitops/platform/components/openshift-mcp-servers/README.md#verify): Secrets, other projects and callers without permission.

```text
PASS     The MCP Gateway refuses a caller without a token and an account outside the audience
PASS     It offers the tools of the virtual server, and one returns the published model to a permitted account
```

![The virtual server in the public repository. It lists six tools of OpenShift, all of them for reading.](media/virtual-server.jpg)

*Test result and [file](https://github.com/adnan-drina/rhai-demo/blob/05ce039/gitops/platform/components/openshift-mcp-servers/instance/gateway-extension.yaml) of 2026-12-29 at `05ce039`.*

| Who decides | What it checks |
| --- | --- |
| The gateway | Is the OpenShift token of the caller valid, and may this caller use the tools at all? |
| The selection | Which tools does an assistant see? |
| OpenShift | May this caller read this object? The same rules apply as with `oc`. |

**Compare it with step 11** — There the server had one account for everybody. Here it has no permission of its own, so the answer depends on who asks.

**Where Lightspeed fits** — OpenShift Lightspeed reads with the token of the person who asks too. It calls the same server directly, because the gateway still drops what its charts need. That is an [exception](../../gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway) with an end.

[AI Ops with OCP5](../ai-ops/README.md) continues from here and investigates a fault.

## Profile acceptance

| What to compare | [MaaS counter](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability) | What it can show |
| --- | --- | --- |
| Playground and API consumption in separate intervals | `authorized_hits` | Tokens by subscription and model |
| Successful requests | `authorized_calls` | Calls by subscription across models |
| The client’s HTTP 429 | `limited_calls` | A rise in refusals for the subscription |

Show the change between readings. The benchmarks of the evaluators [count with their input only](../../gitops/platform/components/models-as-a-service/README.md#limitations), so compare ordinary requests. Explain why the client record proves who received the 429 while the counter only names the subscription.


**Usage isolation** — Check that `ai-developer` sees only personal usage. Compare with the provider’s row over the same period. Stop if another user’s records appear.

**Verify access separately.** A visible endpoint alone cannot prove who can call it. The evidence for [restricted access](../../gitops/platform/models/README.md#model-lifecycle), metering and rollback had to be complete before the qualification.

1. Match the registry version, artifact digest and deployment identity to Foundation. Show the [gateway change](../../gitops/platform/ARCHITECTURE.md#private-model-serving) from `openshift-ai-inference` to `maas-default-gateway`.
2. Verify `ModelsAsAServiceReady=True` and `Enforced=True` on the required authentication and token policies. Show each subscription with its matching authorization policy.
3. Compare the evaluator’s successful request with the refusals for an account outside every audience and for missing or invalid credentials. `ai-developer` was such an account until the promotion. Show that the former route no longer answers even for a previously authorized caller.

If one of these checks fails, stop and [close the access](../../gitops/platform/models/model-publication/README.md#recovery-and-removal).

**Before presenting** — Review the evidence for the developer paths. In OpenShift AI 3.6, [only Chat Completions enforces token limits](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference). Verify that `/v1/responses`, `/v1/messages` and every unmetered inference path are closed to consumers. If one is reachable, stop. If the Playground needs an unmetered path, keep it blocked, mark this step pending and use the metered API in step 8.

**Outside the presentation** — Use the [profile tests](../../gitops/platform/ARCHITECTURE.md#acceptance) to check enforcement and recovery. Confirm the Playground debit before sending API traffic. Check the developer’s own limit separately with approval, using a bounded synthetic request and a retry. The check account has a different budget.

**Finish with the key** — In the Portal, open **API keys** and [revoke](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) the key of step 7. The key leaves the active list, but the gateway remembers a valid key [for up to 60 seconds](../../gitops/platform/components/openshift-ai/README.md#maas-portal) and may still answer. Use the time for the summary below. After 90 seconds, as in our [functional test](../../gitops/platform/components/models-as-a-service/README.md#verify), run the application once more. *Expect* HTTP 401 or 403 and no model answer. The usage records stay. Then remove the key from the terminal:

```bash
unset MAAS_API_KEY
```

The walkthrough complements the [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance). Require every test of the profile to pass. Reuse valid evidence and record the date, deployed revision and observed result for each step. [Capture and review one step at a time](../README.md#visuals-and-live-evidence) in an isolated browser session, with private details out of frame.

**Playground usage before API traffic, 2026-12-28** — Over the same seven days, the Portal and OpenShift AI showed `ai-developer` one request, 349 tokens and no refusals. The cluster administrator saw that same row under **Developers** across three users. The developer saw no other user’s records. This was the Playground request in step 6.

**Developer API, 2026-12-28 at `0772e99`** — On the reference cluster, `ai-developer` created a temporary **Developers** key, discovered Qwen and received a streamed answer (552 tokens). A separate 6,136-token check exhausted the budget. The next request returned HTTP 429. The same key worked again 69 seconds later (27 tokens). After revocation and the cache wait, the same short request returned HTTP 403.

**Usage comparison** — The Portal’s 30-minute view showed four requests, one rate limited and 7K tokens. Three API calls succeeded, using 6,715 tokens. The provider’s seven-day view also included the earlier 349-token Playground call. It showed 7.06K tokens and four successful calls, with one refusal listed separately. The Developers counters confirmed 7,064 tokens, four authorized calls and one limited call. The two views cover different periods.

**Gateway transition, 2026-12-26 (CET)** — During the rollback at `c112f27`, Qwen was ready on the Foundation gateway while the MaaS model reference and both subscriptions reported **Failed**. The rollout team reported restored Foundation access, an empty HTTP 404 through MaaS and no model restart. After Qwen returned to MaaS at `198acb2`, the model reference was **Ready**, both subscriptions were **Active** and the gateway and model token policies reported `Enforced=True`. The GIF in step 1 shows the restricted candidate. Step 5 shows the later developer policy.

**Readiness on the reference cluster, 2026-12-28** — *Now* means that the step works with the GPU paused. [Without a running Qwen](../../gitops/platform/models/model-publication/README.md#limitations) the governance pages show failed subscriptions, so resume it before you present steps 1 and 5.

| Step | Can be shown | Evidence still needed | One live visual |
| --- | --- | --- | --- |
| 1 | With Qwen | None for this cluster. See steps 6 and 8. | Before the promotion. [Captured as ai-admin](#step-1--follow-qwen-from-private-inference-to-maas) on 2026-12-26 at `d997623`. One ready deployment, two subscriptions, one restricted policy and one listing in Demo sandbox. |
| 2 | Now, from MLflow | None. The run with eight users was repeated on the candidate on 2026-12-28. | [Captured as ai-admin](#step-2--measure-inference-performance) on 2026-12-28 at `0a092d2`. The 2026-12-26 MLflow runs show 50.43 and 311 output tokens per second. |
| 3 | Now | None. The run at `medium` scored 46% on 2026-12-28, with an estimated 22 of 50 problems cut. The visual shows the earlier run. | [Captured as ai-admin](#step-3--evaluate-coding-capabilities) on 2026-12-28 at `0a092d2`. The 2026-12-26 run scored 42% and recorded 56 truncated answers. |
| 4 | Now. Approved on 2026-12-28 and published separately at `3b206c0`. | None. The MLflow tags exist on the reference cluster only. | [The public commit](#step-4--review-the-decision-to-approve-and-publish-qwen), captured on 2026-12-28 without a login. The cost comparison was captured as ai-admin on the same day at `0a092d2`. |
| 5 | With Qwen | None for the budget comparison. Review enforcement separately. | [Captured as ai-admin](#step-5--govern-access-and-consumption) on 2026-12-28 after promotion. Two policies and three subscriptions. |
| 6 | With Qwen | None for this cluster. | [Captured as ai-developer](#step-6--explore-the-approved-model) on 2026-12-28 at `5ef3faf`. Only Demo sandbox and Model evaluation appeared. Created the Playground in Demo sandbox. Before API traffic, Developers went from no Qwen series to one call and 349 tokens, matching Response metrics. |
| 7 | With Qwen | Key created off screen at `0772e99`. | [Captured as ai-developer](#step-7--discover-and-consume-ai-as-a-service) on 2026-12-28 at `5ef3faf`. One Ready model, one subscription, 6,000 tokens per minute and zero active keys. |
| 8 | With Qwen | None for this cluster. | [Live response excerpt](#step-8--ask-qwen-from-an-application) at `0772e99`. The client reported 552 tokens. |
| 9 | With recent traffic | None for this cluster. | [Developer Portal](#step-9--understand-usage-and-cost) at `0772e99`. Personal usage, limit recovery and key revocation confirmed. [Before promotion](media/maas-usage.jpg), this developer had no usage. |
| 10 | With Qwen, and approval for a few paid requests | The walkthrough by a person, with a request to an external model. The [automated account](../../gitops/platform/models/external-models/README.md#verify) got an answer of each provider on 2026-12-28. Show the tokens of Claude or Nemotron, because MaaS does not count [plain chats of GPT-6 Luna](../../gitops/platform/models/external-models/README.md#limitations). | [Captured as ai-admin](#step-10--compare-private-and-external-models) on 2026-12-29 at `9a00c9e`. The list only, without a request. |
| 11 | With Qwen, under the [conditions of MCP-1](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1) | None for this cluster. | [Captured as ai-developer](#step-11--give-qwen-access-to-openshift) on 2026-12-29 at `577ed49`. Four tool calls, two answers that match the cluster, 35,228 tokens and no refusal. |
| 12 | Always, after stage 09 | None for this cluster. | [The virtual server in the public repository](#step-12--govern-access-to-tools), captured on 2026-12-29 at `05ce039` without a login. The functional test passed at the same commit. |

### Fresh environment

The publication, the usage logs and the Portal were deployed from Git on 2026-12-28 at `ec16f9c`, after the owner accepted the [Foundation](../enterprise-ai-platform/README.md#fresh-environment). **The owner accepted this profile on 2026-12-28 at `d3514ad`.**

**Before the publication** — Artifact, serving configuration, images, hardware, audience and budget were [the same as approved](../../deployment/README.md#who-gets-access-at-stage-10), so no benchmark was repeated.

| Check | Result |
| --- | --- |
| Deployment | All 19 Applications Synced and Healthy. No check failed or stayed pending. |
| Both [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance) | Passed right after the publication and again with the usage logs |
| Limit | After 3,536 tokens the check account got 429, and the same key worked again a minute later |
| Keys | A revoked key and an expired key are refused |
| Former gateway | Answers 404 for Qwen |
| Subscription **Developers** | Active for `ai-developers` with 6,000 tokens a minute |
| Accounting | Prometheus counted the tokens for the subscription and the model |
| Usage records | Loki holds account, subscription, model and result. An account got only its own records. |
| MaaS Portal | Available. Without a login it leads to the login page. |

**Walkthrough as `ai-developer`** — Done independently on 2026-12-28 at `65c2e82`, after the deployment. These are results of this cluster. The results [above](#profile-acceptance) come from the reference cluster.

| Step | Result |
| --- | --- |
| [6](#step-6--explore-the-approved-model), Playground | Shared Playground created in **Demo sandbox** with 5 GiB of storage. Qwen answered through **Developers** with 380 tokens. |
| [7](#step-7--discover-and-consume-ai-as-a-service), Portal | Found Qwen and the subscription with 6,000 tokens per minute. Created a temporary key. |
| [8](#step-8--ask-qwen-from-an-application), application | The streamed request succeeded with 655 tokens. |
| Limit | One request used 6,136 tokens. The next one got HTTP 429. |
| Recovery | The same key worked again after 66 seconds, with 33 tokens. |
| Revocation | HTTP 403, 90 seconds after the key was revoked |
| [9](#step-9--understand-usage-and-cost), usage | The gateway counted 7,204 tokens, four successful calls and one refusal. The developer’s Portal showed the same. |

The four requests add up to 7,204 tokens. Loki holds exactly these four and the refusal for `ai-developer`. In the same hours the check account used 3,590 tokens, which the developer’s Portal did not include.

**As `ai-admin`** — Checked on 2026-12-28 at `d3514ad`. In the dashboard, **Usage** over six hours showed 11K tokens, 20 requests and 13 refusals of both accounts. Filtered for `ai-developer`, it showed 7.2K tokens, four successful requests and one refusal. The Portal offered only Qwen with the subscription **Evaluators**, and **My Usage** was empty, because this account had sent nothing.

**One repair after the deployment** — **Usage** showed an error in every panel, because its data source had [lost its login](../../gitops/platform/components/openshift-ai/README.md#login-of-the-page-usage). It answers since a repair by hand on 2026-12-28. Stage 09 now does the same by itself, but that has not run on a fresh cluster yet.

**Two further defects of the product** — The cleanup of old API keys fails, and `maas-api` delivers no metrics of its own. Neither affects access, limits or accounting. See the [limitations](../../gitops/platform/components/models-as-a-service/README.md#limitations).

**Known when accepting** — The [limitations MAAS-2 and MAAS-3](../../gitops/platform/components/models-as-a-service/README.md#limitations) stay, and the automated repair of **Usage** still has to prove itself on the next fresh deployment. The visuals of this guide come from the reference cluster.

## Wrap-up

Ask the developer what changed. The same Qwen deployment now serves the team through a subscription, and an external model would follow the same path. Which parts could they do themselves without access to the private project? The provider can explain the decision, the budget and the cost.

Confirm that the temporary key of this session is revoked, close both sessions and preserve existing Playgrounds. Get owner approval before deleting even a session-created Playground. [Deletion removes shared resources](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_and_troubleshoot_a_playground), including the provisioned pgvector volume. Keep private evidence outside Git.

## References

- Red Hat OpenShift AI 3.6 [evaluation collections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) and [credentials for evaluations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-securing_the_evaluation_platform)
- [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) and [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance)
- Red Hat OpenShift AI 3.6 [installation verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation), [subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard), [authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) and [observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability)
- Red Hat OpenShift AI 3.6 [model discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models), [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), [inference requests](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and the [playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground)
- [Red Hat Developer on self-service model access](https://developers.redhat.com/articles/2026/06/12/model-service-how-run-your-own-private-ai-api) gives the provider and developer perspectives.
- [Red Hat AI Services MaaS guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/index.html) inspired the sequence. It covers 3.4 and 3.5, so use the 3.6 documentation for configuration.

## Next demo

Let the approved model work on a real change in [Enterprise AI Development](../enterprise-development/README.md). On the next fresh environment, return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) and compare the deployments.
