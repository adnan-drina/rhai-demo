# Models-as-a-Service

**Who this is for** — Application developers, AI administrators and platform engineers.

## Why this matters

Your developers want Qwen’s help with an API. The operations team wants to use it to investigate incidents. Both teams need a way to get started, and each workload needs a budget.

**How can teams get self-service access to a private model while you keep control of usage?**

With Models-as-a-Service (MaaS) in Red Hat OpenShift AI, the platform team can offer [the existing Qwen deployment](../enterprise-ai-platform/README.md#step-6--try-the-model-in-a-playground) through an API. The team decides who can use it and sets token limits. Developers can obtain their own keys and check their usage in the MaaS Portal.

Red Hat describes this shift as moving from [token consumer to token provider](https://developers.redhat.com/articles/2026/09/10/from-token-consumer-to-token-provider-building-your-orgs-ai-api).

## What you'll do

Review the decision to share Qwen. As a developer, try it in the Playground and get a key from the MaaS Portal. Call Qwen from an application and check how many tokens you used.

## How it works

Your application uses a key to call Qwen. If you also let Qwen use tools, the platform checks tool access separately.

| Component | What it does for you |
| --- | --- |
| [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal) | You can see which models your subscription covers, create a key and check your usage. |
| [Red Hat Connectivity Link](../../gitops/platform/components/redhat-connectivity-link/README.md) | The model gateway checks your key and enforces your subscription’s limits before it forwards a request to Qwen. |
| [Gen AI Studio](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio) | You can try Qwen in the Playground and inspect the tools it calls. |
| [Model Context Protocol (MCP) servers and gateway](../../gitops/platform/components/openshift-mcp-servers/README.md#mcp-gateway-for-assistants) | Servers provide tools to query OpenShift. The MCP Gateway controls access to the tools it exposes. |

## Before you begin

- **Reading along?** Every step includes a screenshot or recording. You can compare the results without a cluster. If you’re building an application, go straight to [step 6](#step-6--explore-the-approved-model) and follow the developer workflow through step 9.
- **Trying it yourself?** Use the [MaaS environment](../../deployment/README.md#continue-with-models-as-a-service) with Qwen running and approved for developers. Start as `ai-admin`. Use a separate browser profile for `ai-developer`. If [Qwen is paused](../../gitops/platform/models/model-publication/README.md#limitations), subscriptions can appear to have failed. Use the recordings instead.
- **Protect your data.** Send only approved sample requests. Qwen processes them on the cluster. MLflow traces can retain prompts and answers. Keep keys, private addresses and traces private. Step 10 uses an external provider only with separate approval.
- The [MaaS Portal](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-access_models_with_maas), [MaaS governance flag](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference), metrics dashboard and Playground database are preview features.

Steps 2–4 use [recorded results](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is). A new cluster won’t have these runs. Leave the model, policies and gateway unchanged. Do not start a benchmark or load test during this walkthrough.

## Step 1 — Follow Qwen from private inference to MaaS

The MaaS gateway gives applications a common address for model requests. [Red Hat Connectivity Link](../../gitops/platform/components/redhat-connectivity-link/README.md#architecture) checks access at that gateway. As `ai-admin`, follow Qwen from the project that runs it to the team that uses it.

1. In **AI hub → Models → Deployments**, select **Private models**. Find the single running **Qwen3.8 27B** deployment.
2. In **Settings → MaaS governance → Overview**, expand Qwen. Compare **Qwen3.8 27B, restricted** with the developer policy. Find **Evaluators**, **Platform checks** and **Developers**. [Step 5](#step-5--govern-access-and-consumption) explains the budgets.
3. In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen.

**What you should see** — One deployment in **Private models** serves the endpoint marked **Ready** in **Demo sandbox**. The recording shows the earlier, restricted policy. From December 26 to 28, 2026, only evaluators and automated checks could call Qwen.

![As ai-admin, follow Qwen3.8 27B from Private models to two subscriptions and one restricted policy, then find it listed once in Demo sandbox.](media/qwen-restricted.gif)

What would convince you that Qwen was ready for developers?

## Step 2 — Measure inference performance

How much longer will you wait for an answer when seven colleagues join you?

[GuideLLM](https://developers.redhat.com/articles/2025/06/20/guidellm-evaluate-llm-deployments-real-world-inference) measured how fast Qwen replied as the number of simultaneous requests increased. Each request used 2,000 input tokens and targeted 256 output tokens. Compare the two runs in [MLflow](../../gitops/platform/components/mlflow/README.md).

| Load | How long did an answer take? | Output tokens per second across all users |
| --- | --- | --- |
| One user | 5.3 seconds on average | 50 |
| Eight users | 6.6 seconds on average, with 95% of requests finishing within 6.7 seconds | 311 |

**What you should see** — With eight users, the average answer took about 25% longer. The GPU produced six times as many tokens per second. Every request succeeded in both runs.

![As ai-admin in Model evaluation, MLflow compares Qwen at one and eight concurrent requests. Throughput rose from 50.43 to 311 output tokens per second and mean latency rose from 5.312 to 6.589 seconds.](media/qwen-concurrency.jpg)

At up to 16 simultaneous requests, throughput reached 627 tokens per second. The gateway refused 10 of 128 requests. Would you accept that trade-off?

### Find the same measurements in MLflow

If the original runs are available, open **Develop & train → Evaluations** as `ai-admin`. Select `model-evaluation` and open **Runs**. The list displays throughput as a percentage. Use MLflow for the token counts per second.

1. In **Develop & train → Experiments**, choose **Model evaluation**. Open `qwen3-8-27b-qualification`.
2. Select the one-user and eight-user GuideLLM runs. The December 26 baseline rows with metrics end in `_0`. Compare the model digest and serving commit under **Run details**.
3. Choose **Compare** and expand **Metrics**. Find `output_tokens_per_second`, `request_latency_mean_s` and `request_latency_p95_s`.

The [baseline](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) ran [without kernel tuning](../../gitops/platform/models/qwen3-8-27b/README.md#limitations) and a [gateway limit of eight requests per pod](../../gitops/platform/components/redhat-connectivity-link/README.md#limitations). The [later eight-user run](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) used flow control and `medium` reasoning. Throughput was 308 tokens per second, with the same 6.7-second P95 latency.

## Step 3 — Evaluate coding capabilities

Would you trust a passing score if the model hit the token limit before it finished?

[EvalHub](../../gitops/platform/components/evalhub/README.md#architecture) groups benchmarks into collections such as **Coding v1**. In this collection, LiveCodeBench checks generated code against tests. The `pass@1` score tells you how often the first solution passed.

1. As `ai-admin`, open **Evaluations → Gallery** in `model-evaluation`. Choose **Coding v1**.
2. Select **Customize**, then **Next** twice. Find **LiveCodeBench v6**, `pass@1` and the 0.30 threshold. Choose **Cancel**.
3. In the recording below, find the **Coding** run. In **Overview → Metrics**, find `problems` and `model_answers`. Compare solved problems with answers that hit the token limit.

**What you should see** — At the highest reasoning effort, Qwen solved 21 of 50 problems on the first attempt. That’s 42%, above the Gallery’s 30% threshold. The run generated about 81 answers, including retries. Of those, about 56 reached the token limit. Treat the score as a [lower bound](../../gitops/platform/models/qwen3-8-27b/README.md#qualification).

![As ai-admin in model-evaluation, inspect LiveCodeBench v6 and the December 26 result. Qwen solved 21 of 50 problems and 56 of 81 generated answers were cut short.](media/qwen-coding.gif)

The team’s [promotion criterion](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) was 40%. On 2026-12-28, Qwen at `medium` solved 23 of the same 50 problems (46%). The team [estimates](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) that 22 problems hit the limit. The counters cover the whole run. They cannot identify individual problems. Two extra solutions in this sample do not establish an improvement.

[Enterprise AI Development](../enterprise-development/README.md) shows what happens when you ask Qwen to change real code.

## Step 4 — Review the decision to approve and publish Qwen

Which change gave developers access to the model?

1. Read the [recorded scorecard](../../gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28). With eight users, 95% of requests finished within 6.7 seconds. Qwen solved 23 of 50 coding problems. The token limit cut some answers short.
2. Open the [owner’s decision](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) of 2026-12-28. Find the approved model, settings, audience and use.
3. Open [commit `3b206c0`](https://github.com/adnan-drina/rhai-demo/commit/3b206c0). Find the policy and subscription for `ai-developers`.

The [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) keeps a new candidate restricted until the checks pass and the owner approves. Missing or mismatched evidence stops promotion. [Advanced security evaluation and application guardrails](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation) belong to later work.

**What you should see** — The commit grants developers access with a budget of 6,000 tokens per minute. The model deployment stayed the same.

![The commit that published Qwen. Its message says that the project owner approved the promotion on 2026-12-28, and that it adds one policy and one subscription for ai-developers with 6,000 tokens a minute.](media/qwen-promotion.jpg)

### Explore the evidence behind the decision

Compare the results with the [criteria](../../gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) the owner set before the decision.

| Question | Evidence behind the decision |
| --- | --- |
| Are the access rules and token limits enforced? | Restricted access, denial, metering, throttling and the closed direct route |
| What performance did developers get in the tests? | The eight-request latency and the coding result |
| Does it match what Red Hat published? | [AIME 2025 and MATH-500](../../gitops/platform/models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28). The MATH-500 result is consistent with the model card. AIME is inconclusive. An estimated 7 of 30 problems needed more than the 11,000 tokens allowed. |
| Can we afford it? | Estimated [GPU cost per million generated tokens](../../gitops/platform/models/qwen3-8-27b/README.md#qualification) at eight concurrent requests, $3.03 for the approved candidate. At maximum throughput, about $1.49 in the baseline. |

The original MLflow runs for eight users and coding [recorded](../../gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) the tags `promotion_decision`, `promotion_decided_on` and `promotion_scope`. If those runs are available, use **Columns** to find the tags. Match the artifact digest and serving configuration to the decision. The owner accepted the result with an estimated 22 problems counted as unsolved because of the limit. The math runs supported the comparison only.

The lowest cost per million tokens came with 10 refusals. Which measure would matter more to your application?

## Step 5 — Govern access and consumption

Developers want quick answers while evaluators run hundreds of requests against the same model. Should a benchmark use up the team’s chat budget?

Look for two controls in [MaaS governance](https://www.redhat.com/en/blog/models-service-maas-governance-managing-ai-access-and-token-quotas). An **authorization policy** determines who can use a model. A **subscription** sets a token budget for a period of time.

1. As `ai-admin`, open **Settings → MaaS governance → Authorization policies**. Under **Qwen3.8 27B, restricted**, find `rhods-admins` and Qwen. Find `ai-developers` in the developer policy.
2. In **Overview**, expand Qwen. Under **Subscriptions**, choose **Expand all**. Compare the **Token limits**.
3. Find the [same budget in Git](../../gitops/platform/models/model-publication/instance/evaluators-subscription.yaml). Leave the page unchanged. Argo CD restores the settings from Git.

**What you should see** — Each developer gets 6,000 tokens per minute. Evaluators get 1,000,000 for benchmarks. Platform checks have a separate 3,000.

![Ready Qwen with Developers at 6,000 tokens per minute, Evaluators at 1,000,000 and separate authorization policies.](media/qwen-developer-budget.jpg)

The screenshot predates the separate **Coding assistants** and **OpenShift Lightspeed** budgets.

**Which request goes first?** In **Subscriptions**, compare **Inference priority** (Technology Preview). Developers have 100, evaluators 50 and platform checks no assigned priority. The scheduler can favor queued developer requests. It reserves no GPU capacity and guarantees no response time.

**Platform checks** lists no group because it belongs to a [service account](../../gitops/platform/models/model-publication/instance/platform-checks-subscription.yaml).

[Subscription priority](../../gitops/platform/models/model-publication/README.md#two-kinds-of-priority) helps select a budget when you create a key without choosing a subscription. Inference priority applies to queued requests.

## Step 6 — Explore the approved model

The Playground lets you try Qwen before you write a client. It uses your OpenShift sign-in, so you can test your subscription without creating a key.

Sign in as `ai-developer`. Open **Projects**. If you see **Private models**, stop and report the unexpected access.

1. In **Demo sandbox**, open **Gen AI studio → AI asset endpoints**. Select **Try in playground** for Qwen.
2. If the button is disabled, check for a shared Playground. Create one only with approval for its 5 GiB volume. Choose **Create playground**, select only Qwen and choose **Create**.
3. In **Settings → Model**, select **Qwen3.8 27B** and **Developers**. Leave **Coding assistants** for the IDE.
4. Send this prompt about a fictional API. You need no API key here.

> Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.

Open **Response metrics**. How many tokens did this reply use?

**What you should see** — Qwen suggests a generic HTTP 404 response without customer details. In the recording, the request used 349 tokens under **Developers**. Your count can differ. The team runs no model in `demo-sandbox`.

![The developer finds Qwen in AI asset endpoints, selects Developers and receives a generic 404 recommendation. The Playground and MaaS both reported 349 tokens.](media/qwen-playground.gif)

## Step 7 — Discover and consume AI as a service

Your application needs a credential of its own. You can create an API key in the MaaS Portal and link it to your subscription.

Stay signed in as `ai-developer`. Open the [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal) at `/maas-portal/` on the dashboard host.

1. **Discover** — Open [**Model endpoints**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models). Find Qwen’s address and model ID.
2. **Know the budget** — Under **API keys**, open [**My subscriptions**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-maas_subscription_access_level). Expand **Developers**. Check the models and token limit. If the Portal omits the limit, use step 5. [**Coding assistants**](../../gitops/platform/models/model-publication/README.md#coding-assistants) has a separate budget.
3. **Get a key** — Keep the key out of recordings and shared screens. Under [**API keys**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), create a **Developers** key that expires tomorrow. This is the shortest Portal option. For a [one-hour key](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), use **Gen AI studio → AI asset endpoints → View** instead.
4. The Portal shows the key once. In a private Bash terminal, run the command below. Paste the key and press Enter. The characters stay hidden. Keep this terminal open for step 8.

   ```bash
   read -rs MAAS_API_KEY && export MAAS_API_KEY
   ```

If you stop early or a request fails, [revoke only this key and clear it from your terminal](#finish-with-the-key).

**What you should see** — The **Developers** subscription lists Qwen with an allowance of 6,000 tokens per minute. The screenshot shows the subscription before key creation.

![In My subscriptions, the developer expands Developers to see Qwen3.8 27B and the 6,000-token allowance for one minute. No key has been issued yet.](media/developers-subscription.jpg)

## Step 8 — Ask Qwen from an application

Can your application get the same advice? Stay signed in as `ai-developer`. Use the key from step 7.

**Before you run the client**, check the MaaS address privately. Without an explicit base URL, a client could send the key to OpenAI. This example stops if a required variable is missing.

1. Set `MAAS_BASE_URL` to the Portal endpoint up to and including `/v1`.
2. Set `MODEL` to the model ID. Export both variables.
3. Save the example as `ask.py` outside the cluster. Use the Python `openai` package for streaming Chat Completions.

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

4. Keep `stream_options` as shown. With `continuous_usage_stats`, the output [would not count](../../gitops/platform/components/models-as-a-service/README.md#limitations). Run `python3 ask.py` once. The client disables retries.
5. Read the reply and the final token counts. Qwen may pause while it reasons. Streaming helps avoid [idle connection timeouts](../../gitops/platform/components/redhat-connectivity-link/README.md#limitations).

**What you should see** — The client prints Qwen’s reply and the final token counts. The recorded request to MaaS succeeded (HTTP 200). The HTTP 404 in the reply is Qwen’s advice for your application.

![Formatted excerpt of the live developer response. Qwen suggests ORDER_NOT_FOUND and a generic message. The request used 39 input and 513 output tokens.](media/developer-reply.png)

The recorded answer includes a message as well as an error code. How would you check which fields your API allows?

## Step 9 — Understand usage and cost

Finance asks, “Several teams share Qwen. Can we tell how much each team uses?”

[Loki](../../gitops/platform/components/openshift-ai/README.md#usage-dashboards) stores usage records. The Portal uses them to show your requests and token counts by model and key.

In step 8, the recorded request used 39 input tokens and 513 output tokens, or 552 in total. Can you find your own request in the Portal?

1. As `ai-developer`, open **Observability → [My Usage](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-review_your_maas_usage)** in the MaaS Portal.
2. Select a short period that includes your call. Expand **Overview**.
3. Select Qwen and filter by the application key. Allow time for the dashboard to refresh.
4. Compare the total with your client’s token count.

**What you should see** — **Total tokens** and **Total requests** reflect your own usage. If another user’s records appear, stop, revoke your temporary key and report the issue. The screenshot includes four requests and a separate budget check. Your totals can differ. If the records haven’t arrived, continue with key cleanup.

![The developer’s My Usage overview in the MaaS Portal shows 7K tokens and four requests over the selected period, including the separate budget check.](media/developer-usage.jpg)

### Finish with the key

Under **API keys**, revoke only the temporary **Developers** key you created in step 7. In your application terminal, run `unset MAAS_API_KEY`. The key disappears from the active list. Your usage history remains. The gateway can [cache access for up to 60 seconds](../../gitops/platform/components/openshift-ai/README.md#maas-portal).

If a team’s token use doubles, did it do more work, send longer prompts or retry requests? To estimate spending, you also need the GPU hourly rate and the hours it ran.

### How would you divide the cost of an idle GPU?

If you have administrator access, open **Observe & monitor → Metrics → Usage** in OpenShift AI as `ai-admin`. Select the same time range and find the developer’s row for Qwen. Compare the tokens with [GPU showback](../../gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback). Over the recorded seven-day period, the project held its GPU for 10.4 hours at about 10% average utilization. The GPU costs money even when idle. How would you divide that cost among teams?

You’ve completed the developer workflow. [Review what you’ve learned](#what-youve-learned) or continue to explore external models and tools.

## Step 10 — Compare private and external models

Four models appear on one page. Where does your prompt go?

If your environment includes the [optional external models](../../gitops/platform/models/external-models/README.md#architecture), switch to `ai-admin`. Developers have no access to these models. You can compare the listings without sending a paid request.

1. In **Gen AI studio → AI asset endpoints**, select **Demo sandbox**. Find Qwen beside **GPT-6 Luna (external)**, **Claude Sonnet 5.5 (external)** and **Nemotron 3.5 Super (external)**. Read each description.
2. In **Settings → MaaS governance**, open **External model evaluators**. Compare the 24-hour budgets. The policy **External models, restricted** admits evaluators and automated checks only.

**What you should see** — Qwen and the three external models appear on one page. The labels identify which models send your prompt outside the cluster.

![As ai-admin in Demo sandbox, AI asset endpoints lists Claude Sonnet 5.5, GPT-6 Luna, Nemotron 3.5 Super and Qwen3.8 27B, all Ready. Three of them are marked external.](media/four-models.jpg)

| Question | Private Qwen | External models |
| --- | --- | --- |
| Where does the prompt go? | It stays on the cluster. | It goes to OpenAI, Anthropic or NVIDIA. NVIDIA’s trial may use it to improve its products. |
| What do you pay for? | GPU time, including idle time | Tokens at the [provider’s price](../../gitops/platform/models/external-models/README.md) |
| What does the token budget control? | How quickly you consume tokens on the shared GPU | The rate of consumption. Only the provider can cap the bill. |
| Who can use it in this demo? | Evaluators, developers and both demo users in OpenShift Lightspeed | Evaluators only |

### Optional · Compare a paid request with Qwen’s usage

**The external provider receives your prompt.** The recording covers discovery only. Skip the request unless you have approval for paid use and confirmed [provider spending limits](../../gitops/platform/models/external-models/README.md#limit-the-spending). The estimated cost is less than one cent.

1. As `ai-admin`, open **AI asset endpoints → View**. Privately create a one-hour key for **External model evaluators**. Use Claude or Nemotron for this comparison.
2. Set `MAAS_BASE_URL` to the [MaaS address for all models](../../gitops/platform/models/external-models/README.md#architecture) and `MODEL` to the external model ID. Use the private terminal command from step 7 to set `MAAS_API_KEY` to the new key.
3. In the [step 8 client](#step-8--ask-qwen-from-an-application), replace the prompt with only the text below. Run the client once.

   > Explain in one sentence why a team would share one model service.

4. Even if you stop early or the request fails, revoke only this temporary evaluator key. Run `unset MAAS_API_KEY`.
5. In **Observe & monitor → Metrics → Usage**, select the external model. Compare its usage with Qwen’s. For GPT-6 Luna, MaaS counts only [streamed chats](../../gitops/platform/models/external-models/README.md#limitations).

## Step 11 — Give Qwen access to OpenShift

How could Qwen know which models are running right now? The OpenShift MCP server offers tools that read current cluster data. Look for the tool calls behind Qwen’s answer.

**Keep it private.** A person must review every proposed fix. Follow the [conditions of MCP-1](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1). Use only private Qwen. An external provider would receive the cluster details in the tool results. The Playground, MCP catalog, registry and discovery are Technology Previews. Keep internal names, tool results and addresses private.

1. As `ai-developer` in **Demo sandbox**, open **Gen AI studio → AI asset endpoints → MCP servers**. This list shows the servers registered for the project. Compare it with the wider catalog under **AI hub → MCP servers**.
2. Find **OpenShift-MCP** (`io.github.openshift/openshift-mcp`). Check for **Ready**. Select **Try in Playground**.
3. Configure the assistant for the current session. The [prompt](prompts/openshift-ops-assistant.md) asks Qwen to support each claim with a tool result. The assistant ends with the session.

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

![As ai-developer, find two approved MCP servers in Demo sandbox. Qwen reports one private model as ready, shows the two tool calls behind the answer, and lists five callers with their token budgets.](media/ops-assistant.gif)

The recorded answers matched the cluster at the time. The second server in the recording has since moved behind the MCP Gateway.

As a developer, you can’t open **Private models**. Whose permissions did the server use?

OpenShift-MCP used its own service account. The platform limits what that account can read. Everyone with access to the project can retrieve the same information.

**Why use Coding assistants?** Tool results go back to Qwen as text. The two recorded exchanges used 18,745 and 16,483 tokens. **Developers** allows 6,000 per minute. The [Coding assistants budget](../../gitops/platform/models/model-publication/README.md#coding-assistants) covers these longer exchanges.

## Step 12 — Can the assistant change the cluster?

The Playground server in step 11 can only read. What if an assistant needs to correct a fault?

The [MCP Gateway](https://developers.redhat.com/articles/2025/12/12/advanced-authentication-authorization-mcp-gateway) can offer different groups of tools through one address. Each *virtual server* defines a group. Compare two groups in Git without a cluster or a running model.

1. Open the [MCP Gateway configuration](../../gitops/platform/components/openshift-mcp-servers/instance/gateway-extension.yaml).
2. Find the virtual server `lightspeed`. Identify the tools for listing pods and reading logs.
3. Can any of these tools change a Service?
4. Find `lightspeed-remediation`. Compare its tool list with the first one.

**What you should see** — The `lightspeed` list contains six read-only tools. Only `lightspeed-remediation` includes a tool for changes.

![The virtual server in the public repository. It lists six tools of OpenShift, all of them for reading.](media/virtual-server.jpg)

If two people ask for the same fix, do they have the same permissions?

The gateway controls access to the tools. OpenShift checks the caller’s permissions. OpenShift Lightspeed reads directly from the server to [support charts](../../gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway). It uses the gateway for changes. In [AI Ops with OCP5](../ai-ops/README.md), compare what a developer and an administrator can approve.

## What you've learned

**How do you give developers self-service access within a budget?** The platform team published Qwen through one API. An authorization policy determines who can use it. The **Developers** subscription gives each developer 6,000 tokens per minute.

You can try Qwen, obtain a key and track your own usage without opening **Private models**. The platform team can compare consumption across subscriptions. Turning that usage into a cost estimate also requires the price and duration of the GPU allocation.

If you signed in, confirm you revoked only the temporary keys you created. Close both sessions. Keep private records outside Git. Leave shared Playgrounds in place. [Deleting a Playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_and_troubleshoot_a_playground) requires owner approval and removes its database volume for everyone in the project.

## Explore further

- Red Hat OpenShift AI 3.6 [evaluation collections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) and [credentials for evaluations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-securing_the_evaluation_platform)
- [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) and [mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance)
- Red Hat OpenShift AI 3.6 [installation verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation), [subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard), [authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) and [observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability)
- Red Hat OpenShift AI 3.6 [model discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models), [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), [inference requests](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and the [playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground)
- Red Hat Developer explains [how to run a private AI API](https://developers.redhat.com/articles/2026/06/12/model-service-how-run-your-own-private-ai-api) from the platform team’s and developer’s perspectives.
- Review the Red Hat Blog’s explanation of [model access and token quotas](https://www.redhat.com/en/blog/models-service-maas-governance-managing-ai-access-and-token-quotas).
- Red Hat Developer’s [What did AI cost you this quarter?](https://developers.redhat.com/articles/2026/09/18/what-did-ai-cost-you-this-quarter) uses different pricing assumptions. Compare them with your GPU costs.
- [Red Hat AI Services MaaS guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/index.html) covers 3.4 and 3.5. Use the 3.6 documentation for configuration.

## Next demo

What can a developer build with that token budget? In [Enterprise AI Development](../enterprise-development/README.md), use Qwen to add an endpoint to the Coolstore inventory service.
