# Models-as-a-Service

**Audience** — Application developers, AI administrators and platform engineers.

**Status** — [Developer journey demonstrated](#fresh-environment). In [step 10](#step-10--compare-private-and-external-models), only model discovery has been shown in the browser.

## Why this matters

Our order service [exposes customer details](../README.md#start-with-the-decision) when an order is missing. A developer wants Qwen’s help. The operations team also wants to use Qwen to investigate incidents.

In [Enterprise AI Platform](../enterprise-ai-platform/README.md#step-7--try-the-model-in-a-playground), only the administrator could try Qwen. If every team deploys its own copy, who keeps track of the GPUs and decides who can use each model?

**Can we give teams self-service access to one private model and a separate token budget for each workload?**

Red Hat describes this shift as moving from [token consumer to token provider](https://developers.redhat.com/articles/2026/09/10/from-token-consumer-to-token-provider-building-your-orgs-ai-api). With Models-as-a-Service (MaaS) in Red Hat OpenShift AI, the platform team offers Qwen through a shared API. It keeps control of the deployment and GPU.

## What you'll do

Review the decision to share Qwen. As a developer, try it in the Playground and get a key from the MaaS Portal. Call Qwen from an application and check how many tokens you used.

## The 15-minute path

**Start at [step 4](#step-4--review-the-decision-to-approve-and-publish-qwen), then follow steps 6–9.** Rehearse with Qwen running. Confirm the developer’s subscription before you create a key.

| Minutes | Scene | What to ask or show | Where |
| --- | --- | --- | --- |
| 2 | **The decision** | Who approved Qwen for developer chat and coding demonstrations? What changed in Git? | [Step 4](#step-4--review-the-decision-to-approve-and-publish-qwen) |
| 2 | **Try Qwen** | Ask about the order service in the shared Playground. | [Step 6](#step-6--explore-the-approved-model) |
| 2 | **Find the model** | The developer sees a service. The platform team manages the deployment and GPU. | [Step 7](#step-7--discover-and-consume-ai-as-a-service), Discover |
| 1 | **Know the budget** | The policy grants access. The subscription sets the budget. | Step 7, Know the budget |
| 2 | **Get a key** | Create a short-lived application key off screen. | Step 7, Get a key |
| 3 | **Ask from the application** | How can a successful request produce an answer that says 404? | [Step 8](#step-8--ask-qwen-from-an-application) |
| 2 | **Check usage** | How many tokens did that answer use? | [Step 9](#step-9--understand-usage-and-cost), My Usage |
| 1 | **Revoke the key** | Stop sharing before you revoke the temporary key. | [Step 9](#step-9--understand-usage-and-cost), Finish with the key |

**If you have more time**, show the deployment and benchmarks in steps 1–3. Compare budgets in step 5. Explore external models and tools in steps 10–12. If **My Usage** has no records yet, use the recorded example.

## Before you begin

<details>
<summary>Prepare a fresh cluster before the presentation</summary>

### Reproducing this walkthrough on a fresh environment

Follow the [deployment guide](../../deployment/README.md#start-on-a-new-cluster), which deploys both profiles with one command. Keep these checks separate from the presentation.

- **Stage 08** — Verify enforcement and confirm that `ai-developer` sees no MaaS model in OpenShift AI. The Portal comes later.
- **Stage 09** — Check usage reporting, the Portal, the MCP servers and the MCP Gateway. If needed, prepare a shared Playground in **Demo sandbox** with storage approval.
- **Stage 10** — Git [grants developer access](../../deployment/README.md#who-gets-access-at-stage-10) to the approved model. Wait for the mandatory MaaS tests to pass before announcing the service. Use an approved synthetic request to populate **My Usage**. Revoke the temporary key after the session.
- **Stage 11** — Optional, for step 10. Set the [limits at each provider](../../gitops/platform/models/external-models/README.md#limit-the-spending) first.

A new MLflow instance has no reference runs. For steps 2–4, use the [recorded results and decision](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) for the approved candidate. Do not repeat benchmarks to populate a demo. For a new candidate, stop before granting developer access and follow the [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle).

</details>

### Presenter preparation

- **Choose the scenes.** Run Qwen for steps 1, 5–8, 10 and 11. [When Qwen is paused](../../gitops/platform/models/model-publication/README.md#limitations), subscriptions can appear as failed. Use the recorded results for steps 2–4 on a new cluster. Step 9 needs recent traffic. Step 12 uses Git.
- **Prepare the sessions.** Use [separate private sessions](../README.md#visuals-and-live-evidence) in dark mode. Use `ai-admin` for the provider and evaluator views. Only administrators can [start evaluations](../../gitops/platform/components/evalhub/README.md#architecture) in `model-evaluation`. Use `ai-developer` with **Developers** for the application.
- **Prepare the evidence.** Follow the [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle). Match the model and serving revision across the recorded runs, decision and quota test. Agree on any evaluation budget in advance. Leave the gateway and access policies unchanged. Run no load tests during the demo.
- **Protect the data.** Send live requests only with approval. Use approved synthetic prompts and public benchmark problems. Qwen processes them on the cluster. In step 10, your prompt goes to an external provider. MLflow traces can retain prompts and answers. Keep keys, addresses, raw traces and private data off screen. Check recordings for internal names and addresses, especially in steps 11 and 12.
- **Preview features** include the [MaaS Portal](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-access_models_with_maas), the [MaaS governance flag](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference), the metrics dashboard and the Playground database. Confirm which views the presenter can open before the session.

## Step 1 — Follow Qwen from private inference to MaaS

How many copies of Qwen do we need to serve three teams? Follow one model as `ai-admin`.

1. In **AI hub → Models → Deployments**, select **Private models**. Find the single running **Qwen3.8 27B** deployment.
2. In **Settings → MaaS governance → Overview**, expand Qwen. Compare **Qwen3.8 27B, restricted** with the developer policy. Find **Evaluators**, **Platform checks** and **Developers**. [Step 5](#step-5--govern-access-and-consumption) explains the budgets.
3. In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen.

**What you should see** — One deployment in **Private models** serves the endpoint marked **Ready** in **Demo sandbox**.

<details>
<summary>Before the promotion, watch the restricted candidate move from the deployment list to MaaS governance and AI asset endpoints (12 seconds)</summary>

![As ai-admin, follow Qwen3.8 27B from Private models to two subscriptions and one restricted policy, then find it listed once in Demo sandbox.](media/qwen-restricted.gif)

</details>

The recording shows access before promotion. From 2026-12-26 until 2026-12-28, only evaluators and automated checks could call Qwen. What evidence would you want before opening it to developers?

## Step 2 — Measure inference performance

How much longer will you wait when seven colleagues join you?

Show the recorded [GuideLLM runs](../../gitops/platform/components/evalhub/README.md#architecture). Each used 2,000 input tokens and a target of 256 output tokens.

| Run | Ask the audience | Show |
| --- | --- | --- |
| **Latency with one user** | How long do I wait for an answer? | About 5.3 seconds for each answer and 50 tokens per second |
| **Latency with eight users** | What changes when the team joins? | 6.6 seconds on average, 6.7 seconds at P95 and 311 tokens per second across the team |
| **Maximum throughput** | How much can the GPU deliver? | 627 tokens per second with up to 16 requests at once, and a busy GPU |

**What you should see** — Compare one user on the left with eight on the right. The average answer took about 25% longer. The GPU produced six times as many tokens per second. Both runs completed every request.

![As ai-admin in Model evaluation, MLflow compares Qwen at one and eight concurrent requests. Throughput rose from 50.43 to 311 output tokens per second and mean latency rose from 5.312 to 6.589 seconds.](media/qwen-concurrency.jpg)

In a separate run at maximum throughput, the gateway refused 10 of 128 requests. Would you choose it for your team?

<details>
<summary>Read the original MLflow results and compare the later run</summary>

As `ai-admin`, open **Develop & train → Evaluations**. Select `model-evaluation` and open **Runs**.

In **Develop & train → Experiments**, choose **Model evaluation** and open `qwen3-8-27b-qualification`. The **Runs** list in Evaluations displays throughput as a percentage. Use the units in MLflow instead.

1. Select the GuideLLM result for one user first, then eight users. In the December 26 baseline, the rows with metrics have names ending in `_0`. Verify the run identities under **Run details**.
2. Choose **Compare** and expand **Metrics**. Look for `output_tokens_per_second`, `request_latency_mean_s` and `request_latency_p95_s`.
3. Check that all three runs carry the same model digest and serving commit. The [complete table](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) includes failures, GPU use and [first-token timing from vLLM](../../gitops/platform/components/evalhub/README.md#architecture).

In the separate maximum throughput run, the gateway refused 10 of 128 requests at its [limit of eight for each pod](../../gitops/platform/components/redhat-connectivity-link/README.md#limitations). These are the 2026-12-26 baseline results with [kernel tuning disabled](../../gitops/platform/models/qwen3-8-27b/README.md#limitations), before flow control and the change to `medium` reasoning. The [repeated run](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) with eight users on 2026-12-28 had the same latency at 308 tokens per second.

</details>

## Step 3 — Evaluate coding capabilities

Would you trust a passing score if the model hit the token limit before it finished?

1. As `ai-admin`, open **Evaluations → Gallery** in `model-evaluation`. Choose **Coding v1**.
2. Select **Customize**, then **Next** twice. Find **LiveCodeBench v6**, `pass@1` and the 0.30 threshold. Choose **Cancel**.
3. Show the recorded **Coding** run. In **Overview → Metrics**, find `problems` and `model_answers`. Compare solved problems with answers that hit the token limit.

**What you should see** — At the highest reasoning effort, Qwen solved 21 of 50 problems on the first attempt. That’s 42%, above the Gallery’s 30% threshold. But 56 of 81 generated answers hit the token limit. Treat the score as a [lower bound](../../gitops/platform/models/qwen3-8-27b/README.md#qualification).

<details>
<summary>Follow Coding v1 from the Gallery to the score and the token limit (16 seconds)</summary>

![As ai-admin in model-evaluation, inspect LiveCodeBench v6 and the December 26 result. Qwen solved 21 of 50 problems and 56 of 81 generated answers were cut short.](media/qwen-coding.gif)

</details>

Our [promotion criterion](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) was 40%. On 2026-12-28, Qwen at `medium` solved 23 of the same 50 problems (46%). We [estimate](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) that 22 problems hit the limit. The counters cover the whole run. They cannot identify individual problems. Two extra solutions in this sample do not establish an improvement.

[Enterprise AI Development](../enterprise-development/README.md) shows what happens when we ask Qwen to change real code.

## Step 4 — Review the decision to approve and publish Qwen

What did we change to let developers use Qwen?

1. Show the [recorded scorecard](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28). With eight users, 95% of requests finished within 6.7 seconds. Qwen solved 23 of 50 coding problems. The token limit cut some answers short.
2. Open the [owner’s decision](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) of 2026-12-28. Find the approved model, settings, audience and use.
3. Open [commit `3b206c0`](https://github.com/adnan-drina/rhai-demo/commit/3b206c0). Find the policy and subscription for `ai-developers`.

For a new candidate, **stop here** if any evidence is missing, failed or mismatched. Keep access restricted until the checks pass and the owner approves. Advanced security evaluation and application guardrails belong to [later solution work](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation).

**What you should see** — The commit grants developers access with a budget of 6,000 tokens per minute. The model deployment stayed the same.

![The commit that published Qwen. Its message says that the project owner approved the promotion on 2026-12-28, and that it adds one policy and one subscription for ai-developers with 6,000 tokens a minute.](media/qwen-promotion.jpg)

**For the 15-minute path**, [switch to the developer](#step-6--explore-the-approved-model). Can you try Qwen without seeing its private project?

<details>
<summary>Explore the evidence behind the decision</summary>

Compare the results with the [criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) the owner set before the decision.

| Decision | Evidence to show |
| --- | --- |
| Are the access rules and token limits enforced? | Restricted access, denial, metering, throttling and the closed direct route |
| Is it fast and capable enough for coding assistance? | The eight-request latency and the coding result |
| Does it match what Red Hat published? | [AIME 2025 and MATH-500](../../gitops/platform/models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28). MATH-500 agrees. AIME is inconclusive, because our evaluation ends an answer at 11,000 tokens and an estimated 7 of 30 problems needed more. |
| Can we afford it? | Estimated [GPU cost per million generated tokens](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) at eight concurrent requests, $3.03 for the approved candidate. At maximum throughput, about $1.49 in the baseline. |

The original MLflow runs for eight users and coding [recorded](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) the tags `promotion_decision`, `promotion_decided_on` and `promotion_scope`. Use **Columns** to find them. Match the artifact digest and serving configuration to the decision. The owner accepted the result with an estimated 22 problems counted as unsolved because of the limit. The math runs supported the comparison only.

[Compare the costs and refusals](#profile-acceptance) before recommending the cheapest run.

</details>

## Step 5 — Govern access and consumption

Developers want quick answers while evaluators run hundreds of requests against the same model. Should a benchmark use up the team’s chat budget?

1. As `ai-admin`, open **Settings → MaaS governance → Authorization policies**. Under **Qwen3.8 27B, restricted**, find `rhods-admins` and Qwen. Find `ai-developers` in the developer policy.
2. In **Overview**, expand Qwen. Under **Subscriptions**, choose **Expand all**. Compare the **Token limits**.
3. Find the [same budget in Git](../../gitops/platform/models/model-publication/instance/evaluators-subscription.yaml). Leave the page unchanged. Argo CD restores the settings from Git.

**What you should see** — The policy controls access. Each developer gets 6,000 tokens per minute. Evaluators get 1,000,000 for benchmarks. Platform checks use a separate 3,000.

![Ready Qwen with Developers at 6,000 tokens per minute, Evaluators at 1,000,000 and separate authorization policies.](media/qwen-developer-budget.jpg)

*Captured on 2026-12-28, before the budgets of the two solutions.*

**Which request goes first?** Under **Subscriptions**, compare **Inference priority**. Developers have 100, evaluators 50 and platform checks no assigned priority. The scheduler can favor queued developer requests. This Technology Preview reserves no GPU capacity and guarantees no response time.

<details>
<summary>Explain the other budgets and the two priorities</summary>

**Platform checks** shows no group because it belongs to a [service account](../../gitops/platform/models/model-publication/instance/platform-checks-subscription.yaml). **Coding assistants** and **OpenShift Lightspeed** have their own budgets.

[Subscription priority](../../gitops/platform/models/model-publication/README.md#two-kinds-of-priority) helps select a budget when you create a key without choosing a subscription. Inference priority applies to queued requests.

</details>

## Step 6 — Explore the approved model

Switch to `ai-developer`. Open **Projects**. If you see **Private models**, stop and report the unexpected access.

1. In **Demo sandbox**, open **Gen AI studio → AI asset endpoints**. Select **Try in playground** for Qwen.
2. If the button is disabled, check for a shared Playground. Create one only with storage approval. Choose **Create playground**, select only Qwen and choose **Create**.
3. In **Settings → Model**, select **Qwen3.8 27B** and **Developers**. Leave **Coding assistants** for the IDE.
4. Send the order-service prompt from Foundation. You need no API key here.

> Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.

Open **Response metrics**. How many tokens did this reply use?

**What you should see** — Qwen suggests how to keep customer details out of the error message. The settings show **Developers**. The team runs no model in `demo-sandbox`.

<details>
<summary>From two visible projects to a metered Qwen answer in Demo sandbox (18 seconds)</summary>

![The developer finds Qwen in AI asset endpoints, selects Developers and receives a generic 404 recommendation. The Playground and MaaS both reported 349 tokens.](media/qwen-playground.gif)

</details>

## Step 7 — Discover and consume AI as a service

The Playground handled access for us. Can you connect an application without asking the platform team to set up another endpoint?

Stay signed in as `ai-developer`. Open the [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal) at `/maas-portal/` on the dashboard host.

1. **Discover** — Open [**Model endpoints**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models). Find Qwen’s address and model ID.
2. **Know the budget** — Under **API keys**, open [**My subscriptions**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-maas_subscription_access_level). Expand **Developers**. Check the models and token limit. If the Portal omits the limit, use step 5. [**Coding assistants**](../../gitops/platform/models/model-publication/README.md#coding-assistants) has a separate budget.
3. **Get a key** — **Pause sharing and recording.** Under [**API keys**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), create a **Developers** key that expires tomorrow. This is the shortest Portal option. For a [one-hour key](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), use **Gen AI studio → AI asset endpoints → View** instead.
4. The Portal shows the key once. Run the command below in the application terminal. Paste the key at the hidden prompt. Resume sharing only when the key is out of view.

   ```bash
   read -rs MAAS_API_KEY && export MAAS_API_KEY
   ```

**What you should see** — Qwen is ready. The screenshot of **My subscriptions** shows the **Developers** allowance of 6,000 tokens per minute. Revoke the key at the end of step 9.

![In My subscriptions, the developer expands Developers to see Qwen3.8 27B and the 6,000-token allowance for one minute. No key has been issued yet.](media/developers-subscription.jpg)

## Step 8 — Ask Qwen from an application

Can our application get the same advice? Stay signed in as `ai-developer`. Use the key from step 7.

**Before you run the client**, check the MaaS address privately. Without an explicit base URL, a client could send the key to OpenAI. This example stops if a required variable is missing.

1. Set `MAAS_BASE_URL` to the Portal endpoint up to and including `/v1`.
2. Set `MODEL` to the model ID. Export both variables.
3. Save the example as `ask.py` outside the cluster. Use the Python `openai` package for streaming Chat Completions.

   <details>
   <summary>Show the Python client</summary>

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

   </details>

4. Keep `stream_options` as shown. With `continuous_usage_stats`, the output [would not count](../../gitops/platform/components/models-as-a-service/README.md#limitations). Run `python3 ask.py` once. The client disables retries.
5. Show only the reply and final token counts. Qwen may pause while it reasons. Streaming helps avoid [idle connection timeouts](../../gitops/platform/components/redhat-connectivity-link/README.md#limitations).

**What you should see** — The MaaS request succeeds with HTTP 200. Qwen recommends HTTP 404 for the missing order. The client prints the token counts at the end.

![Formatted excerpt of the live developer response. Qwen suggests ORDER_NOT_FOUND and a generic message. The request used 39 input and 513 output tokens.](media/developer-reply.png)

The recorded answer adds a message our [team standard](../README.md#start-with-the-decision) omits. How would a developer know which fields the team allows?

## Step 9 — Understand usage and cost

Finance asks, “Several teams share Qwen. Can we tell how much each team uses?”

Start with your own application. The recorded request used 39 input tokens and 513 output tokens. Can you find your request in the Portal?

1. As `ai-developer`, open **Observability → [My Usage](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-review_your_maas_usage)** in the MaaS Portal.
2. Select a short period that includes your call. Expand **Overview**.
3. Select Qwen and filter by the application key. Allow time for the dashboard to refresh.
4. Compare the total with your client’s token count.

**What you should see** — **Total tokens** and **Total requests** show your own usage. The screenshot includes four requests and a separate budget check. Your totals can differ.

![The developer’s My Usage overview in the MaaS Portal shows 7K tokens and four requests over the selected period, including the separate budget check.](media/developer-usage.jpg)

**Finish with the key** — Stop sharing and recording. Revoke the temporary key under **API keys**. Follow the [private check](#profile-acceptance), including the cache wait and cleanup.

You can see your own usage. The platform team can compare subscriptions. To estimate spending, Finance also needs the GPU hourly rate and the hours it ran.

**Ask the team** — A team’s token use doubles. Did they do more work, send longer prompts or retry the same question? What else would you need to know?

[Wrap up the short demo](#wrap-up) here.

<details>
<summary>Optional provider discussion · Who pays for idle capacity?</summary>

As `ai-admin`, open **Observe & monitor → Metrics → Usage** in OpenShift AI. Select the same time range and find the developer’s row for Qwen. Compare the tokens with [GPU showback](../../gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback). On December 26 the project held its GPU for 10.4 hours at about 10% average utilization. The GPU costs money even when idle. How would you divide that cost among teams?

</details>

## Step 10 — Compare private and external models

Four models appear on one page. Where does your prompt go?

**Before you start** — This optional scene requires stage 11. The external request still needs a live walkthrough. Confirm [provider spending limits](../../gitops/platform/models/external-models/README.md#limit-the-spending) and approval for paid requests first. The estimated total is less than one cent. **The external provider receives your prompt.** Use only the approved text below.

Sign in as `ai-admin`, an evaluator. Developers have no access to the external models.

1. **Find them in one place** — In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen beside **GPT-6 Luna (external)**, **Claude Sonnet 5.5 (external)** and **Nemotron 3.5 Super (external)**. Their descriptions say where each one runs.
2. **Compare the rules** — In **Settings → MaaS governance**, open the subscription **External model evaluators**. Each model has its own budget for 24 hours. The policy **External models, restricted** admits evaluators and automated checks only.
3. **Ask one model** — Pause sharing and recording. Under **AI asset endpoints → View**, create a one-hour key for **External model evaluators**. Use Claude or Nemotron for the usage comparison. Set the [address for all models](../../gitops/platform/models/external-models/README.md#architecture) and the external model ID. Run the [step 8 client](#step-8--ask-qwen-from-an-application) with the new key and only this prompt.

   > Explain in one sentence why a team would share one model service.

4. **Find the tokens** — In **Observe & monitor → Metrics → Usage**, select the external model. Compare its usage with Qwen’s. For GPT-6 Luna, MaaS counts only [streamed chats](../../gitops/platform/models/external-models/README.md#limitations). Revoke the key off screen. Clear it from the terminal.

| | Private Qwen | External models |
| --- | --- | --- |
| Where the prompt goes | Stays on the cluster | To OpenAI, Anthropic or NVIDIA. NVIDIA’s trial may use it to improve its products. |
| What it costs | The GPU, also while nobody asks | Each token, at the [price of the provider](../../gitops/platform/models/external-models/README.md) |
| What the token budget does | Shares the GPU among the users | Slows the use down. Only the provider can limit its bill. |
| Who can use the model in this demo | Evaluators, developers and both demo users in OpenShift Lightspeed | Evaluators only |

**What you should see** — Qwen and the three external models share one catalog. The labels show which models send your prompt outside the cluster.

![As ai-admin in Demo sandbox, AI asset endpoints lists Claude Sonnet 5.5, GPT-6 Luna, Nemotron 3.5 Super and Qwen3.8 27B, all Ready. Three of them are marked external.](media/four-models.jpg)

## Step 11 — Give Qwen access to OpenShift

How could Qwen know which models are running right now?

**Keep it private.** Follow the [conditions of MCP-1](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1). Use only private Qwen. An external provider would receive the cluster details in the tool results. The Playground, catalog, registry and MCP discovery are Technology Previews.

1. As `ai-developer` in **Demo sandbox**, open **Gen AI studio → AI asset endpoints → MCP servers**. This list shows the servers registered for the project. Compare it with the wider catalog under **AI hub → MCP servers**.
2. Find **OpenShift-MCP** (`io.github.openshift/openshift-mcp`). Check for **Ready**. Select **Try in Playground**.
3. Use these settings for this session. The [prompt](prompts/openshift-ops-assistant.md) asks Qwen to support each claim with a tool result. The assistant ends with this session.

   | Setting | Value |
   | --- | --- |
   | Model | **Qwen3.8 27B** with the subscription **Coding assistants** |
   | Prompt | `openshift-ops-assistant`, latest version. If it is missing, paste the [text](prompts/openshift-ops-assistant.md) and save it under this name. |
   | MCP | **OpenShift-MCP** only, with its five tools. It asks for no token. |
   | Temperature | 0.2 |
   | Knowledge, guardrails | Off |

4. Ask about the cluster. Open the tool calls above the reply.

   > Which private models are deployed on our platform? Check their actual status and tell me whether they are ready to serve requests.

5. Ask who may use what you just found.

   > Who can use Qwen, and what are their token budgets?

**What you should see** — Qwen calls the tools first. Compare its report with the model status and the [step 5 budgets](#step-5--govern-access-and-consumption). Identify any claim without a tool result as unverified.

<details>
<summary>Watch the developer check the model and its budgets</summary>

![As ai-developer, find two approved MCP servers in Demo sandbox. Qwen reports one private model as ready, shows the two tool calls behind the answer, and lists five callers with their token budgets.](media/ops-assistant.gif)

*Captured as `ai-developer` on 2026-12-29 at `577ed49`. Every statement matched the cluster. The second server in the picture has since moved behind the MCP Gateway.*

</details>

**Ask the team** — The developer cannot open **Private models**. Whose permissions did the server use?

OpenShift-MCP used its own account. The Platform limits what that account can read. Everyone with access to the project can retrieve the same information.

**Why use Coding assistants?** Tool results go back to Qwen as text. Our questions used 18,745 and 16,483 tokens. **Developers** allows 6,000 per minute.

## Step 12 — Can the assistant change the cluster?

Suppose the assistant finds a fault. Can it fix the fault with the same tools? Show this as the platform engineer. You can use Git with Qwen and the GPU stopped.

1. Open the [MCP Gateway configuration](../../gitops/platform/components/openshift-mcp-servers/instance/gateway-extension.yaml) in Git.
2. Find the virtual server `lightspeed`. Point out the tools for listing pods and reading logs.
3. Ask the audience to find a tool that can change a Service.
4. Find `lightspeed-remediation`. Show the separate tool that can make changes.

**What you should see** — The first list contains six read-only tools. The second contains one tool for changes.

![The virtual server in the public repository. It lists six tools of OpenShift, all of them for reading.](media/virtual-server.jpg)

**Ask the team** — If two people ask for the same fix, do they have the same permissions?

Here OpenShift checks the caller’s permissions. The gateway controls access to the tools. Lightspeed reads directly from the server to [support charts](../../gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway). It uses the gateway for changes.

In [AI Ops with OCP5](../ai-ops/README.md), we’ll ask as a developer and then as an administrator. Watch who can approve the change in Lightspeed.

## Wrap-up

How many new model deployments did the developer need? **None.**

The platform team made one private Qwen deployment available as a service. The access policy determined who could use Qwen. The **Developers** subscription gave each developer a budget of 6,000 tokens per minute.

The developer got a key, called Qwen and checked personal usage without access to **Private models**. The platform team could compare token use across subscriptions.

Qwen suggested a safer error response. The development team still has to check it against the [order service standard](../README.md#start-with-the-decision).

Confirm that you revoked all temporary keys. Close both sessions. Keep private evidence outside Git. Leave shared Playgrounds in place. Get owner approval before deleting even a Playground you created for this session. [Deletion removes shared resources](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_and_troubleshoot_a_playground), including the pgvector volume.

## Profile acceptance

<details>
<summary>Step 4 · Compare baseline costs and refusals</summary>

In **Compare Runs**, the eight-user baseline of December 26 on the left costs about $3 per million output tokens. The maximum throughput run on the right costs $1.49 but includes 10 refusals. Ask whether the lower cost justifies that trade-off.

![As ai-admin in Model evaluation, compare the cost per million output tokens for Qwen in the concurrent and throughput runs. Both runs use the same private model.](media/qwen-cost.jpg)

</details>

<details>
<summary>Step 12 · Check MCP Gateway enforcement outside the presentation</summary>

A platform operator runs the functional test with three accounts. Check that the gateway refuses unauthorized access. Verify that [Secrets and other projects remain protected](../../gitops/platform/components/openshift-mcp-servers/README.md#verify).

```bash
./deployment/deploy.sh test --component platform-mcp-servers
```

Look for both results.

```text
PASS     The MCP Gateway refuses a caller without a token and an account outside the audience
PASS     It offers the tools of the virtual server, and one returns the published model to a permitted account
```

*Test result and [file](https://github.com/adnan-drina/rhai-demo/blob/05ce039/gitops/platform/components/openshift-mcp-servers/instance/gateway-extension.yaml) of 2026-12-29 at `05ce039`.*

| Who decides | What it checks |
| --- | --- |
| The gateway | Is the OpenShift token of the caller valid, and may this caller use the tools at all? |
| The selection | Which tools does an assistant see? |
| OpenShift | May this caller read this object? The same rules apply as with `oc`. |

</details>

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

**Reference cluster evidence** — The visuals cover the period before and after promotion. Steps 10–12 passed their functional tests.

| Step | What the team recorded |
| --- | --- |
| 1 | Before the promotion. [Captured as ai-admin](#step-1--follow-qwen-from-private-inference-to-maas) on 2026-12-26 at `d997623`. One ready deployment, two subscriptions, one restricted policy and one listing in Demo sandbox. |
| 2 | [Captured as ai-admin](#step-2--measure-inference-performance) on 2026-12-28 at `0a092d2`. The 2026-12-26 MLflow runs show 50.43 and 311 output tokens per second. We repeated the eight-user run on the candidate on 2026-12-28. |
| 3 | [Captured as ai-admin](#step-3--evaluate-coding-capabilities) on 2026-12-28 at `0a092d2`. The 2026-12-26 run scored 42% and recorded 56 truncated answers. The later run at `medium` scored 46% on 2026-12-28. An estimated 22 of 50 problems hit the limit. |
| 4 | [The public commit](#step-4--review-the-decision-to-approve-and-publish-qwen), captured on 2026-12-28 without a login. The cost comparison was captured as ai-admin on the same day at `0a092d2`. The owner [approved Qwen for developer chat and demonstrations](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) that day. Commit `3b206c0` published it. Only the reference cluster had the original MLflow tags. |
| 5 | [Captured as ai-admin](#step-5--govern-access-and-consumption) on 2026-12-28 after promotion. Two policies and three subscriptions. Verify enforcement separately. |
| 6 | [Captured as ai-developer](#step-6--explore-the-approved-model) on 2026-12-28 at `5ef3faf`. Only Demo sandbox and Model evaluation appeared. Created the Playground in Demo sandbox. Before API traffic, Developers went from no Qwen series to one call and 349 tokens, matching Response metrics. |
| 7 | [Captured as ai-developer](#step-7--discover-and-consume-ai-as-a-service) on 2026-12-28 at `5ef3faf`. One Ready model, one subscription, 6,000 tokens per minute and zero active keys. The developer created a key off screen at `0772e99`. |
| 8 | [Live response excerpt](#step-8--ask-qwen-from-an-application) at `0772e99`. The client reported 552 tokens. |
| 9 | [Developer Portal](#step-9--understand-usage-and-cost) at `0772e99`. Personal usage, limit recovery and key revocation confirmed. [Before promotion](media/maas-usage.jpg), this developer had no usage. |
| 10 | [Captured as ai-admin](#step-10--compare-private-and-external-models) on 2026-12-29 at `9a00c9e`. The [automated account](../../gitops/platform/models/external-models/README.md#verify) received an answer from each provider on 2026-12-28. The presenter showed discovery only. |
| 11 | [Captured as ai-developer](#step-11--give-qwen-access-to-openshift) on 2026-12-29 at `577ed49`. Four tool calls, two answers that match the cluster, 35,228 tokens and no refusal. The session followed the [conditions of MCP-1](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1), which the owner had approved. |
| 12 | [The virtual server in the public repository](#step-12--can-the-assistant-change-the-cluster), captured on 2026-12-29 at `05ce039` without a login. The functional test passed at the same commit. |

### Fresh environment

The publication, the usage logs and the Portal were deployed from Git on 2026-12-28 at `ec16f9c`, after the owner accepted the [Foundation](../enterprise-ai-platform/README.md#fresh-environment). **The owner accepted this profile on 2026-12-28 at `d3514ad`.**

**Before the publication** — Artifact, serving configuration, images, hardware, audience and budget were [the same as approved](../../deployment/README.md#who-gets-access-at-stage-10), so no benchmark was repeated.

| Check | Result |
| --- | --- |
| Deployment | All 19 Applications Synced and Healthy. No check failed or stayed pending. |
| Both [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance) | Passed right after the publication and again with the usage logs |
| Limit | After 3,536 tokens the check account got 429, and the same key worked again a minute later |
| Keys | The gateway refused a revoked key and an expired key |
| Former gateway | Returned 404 for Qwen |
| Subscription **Developers** | Active for `ai-developers` with 6,000 tokens a minute |
| Accounting | Prometheus counted the tokens for the subscription and the model |
| Usage records | Loki recorded the account, subscription, model and result. Each account saw only its own records. |
| MaaS Portal | The Portal redirected signed-out users to the login page. |

**Walkthrough as `ai-developer`** — An independent check on the second cluster confirmed the developer journey on 2026-12-28 at `65c2e82`.

| Step | Result |
| --- | --- |
| [6](#step-6--explore-the-approved-model), Playground | Shared Playground created in **Demo sandbox** with 5 GiB of storage. Qwen answered through **Developers** with 380 tokens. |
| [7](#step-7--discover-and-consume-ai-as-a-service), Portal | Found Qwen and the subscription with 6,000 tokens per minute. Created a temporary key. |
| [8](#step-8--ask-qwen-from-an-application), application | The streamed request succeeded with 655 tokens. |
| Limit | One request used 6,136 tokens. The next one got HTTP 429. |
| Recovery | The same key worked again after 66 seconds, with 33 tokens. |
| Revocation | HTTP 403, 90 seconds after the key was revoked |
| [9](#step-9--understand-usage-and-cost), usage | The gateway counted 7,204 tokens, four successful calls and one refusal. The developer’s Portal showed the same. |

Loki recorded all four requests and the refusal for `ai-developer`. In the same hours the check account used 3,590 tokens, which the developer’s Portal did not include.

**As `ai-admin`** — Checked on 2026-12-28 at `d3514ad`. In the dashboard, **Usage** over six hours showed 11K tokens, 20 requests and 13 refusals of both accounts. Filtered for `ai-developer`, it showed 7.2K tokens, four successful requests and one refusal. The Portal offered only Qwen with the subscription **Evaluators**, and **My Usage** was empty, because this account had sent nothing.

**Usage dashboard** — All panels failed when the data source [lost its login](../../gitops/platform/components/openshift-ai/README.md#login-of-the-page-usage). A manual repair restored the panels on 2026-12-28. On 2026-12-30 stage 09 repaired the login by itself on a new cluster. Open the page there to confirm that it shows data.

**Accepted limitations** — Cleanup of old API keys failed and `maas-api` produced no metrics of its own. Neither affected access, limits or accounting. See [MAAS-2 and MAAS-3](../../gitops/platform/components/models-as-a-service/README.md#limitations).

## References

- Red Hat OpenShift AI 3.6 [evaluation collections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) and [credentials for evaluations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-securing_the_evaluation_platform)
- [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) and [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance)
- Red Hat OpenShift AI 3.6 [installation verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation), [subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard), [authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) and [observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability)
- Red Hat OpenShift AI 3.6 [model discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models), [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), [inference requests](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and the [playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground)
- Red Hat Developer explains [how to run a private AI API](https://developers.redhat.com/articles/2026/06/12/model-service-how-run-your-own-private-ai-api) from the platform team’s and developer’s perspectives.
- Step 5 draws on the Red Hat Blog’s explanation of [model access and token quotas](https://www.redhat.com/en/blog/models-service-maas-governance-managing-ai-access-and-token-quotas).
- Red Hat Developer’s [What did AI cost you this quarter?](https://developers.redhat.com/articles/2026/09/18/what-did-ai-cost-you-this-quarter) inspired the discussion in step 9. Its example uses separate pricing assumptions.
- [Red Hat AI Services MaaS guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/index.html) inspired the sequence. It covers 3.4 and 3.5, so use the 3.6 documentation for configuration.

## Next demo

Let the approved model work on a real change in [Enterprise AI Development](../enterprise-development/README.md). On the next fresh environment, return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) and compare the deployments.
