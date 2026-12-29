# AI Ops with OCP5

**Audience** — Cluster operators, platform owners and security teams.

**Status** — The questions of step 1 ran on 2026-12-28 and 2026-12-29, and those of step 2 on 2026-12-29. Nobody has shown them to an audience yet. Steps 2 and 3 need the shared [MCP Gateway](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools-through-the-mcp-gateway) of the Platform and use a Technology Preview. Step 4 is a design. Each expected result below comes from Red Hat’s documentation until a live run replaces it. See the [milestones](../../gitops/solutions/ai-ops/README.md#planned-capabilities).

## Why this matters

“Our order service does not answer since the last release, but all its pods run. Why?” The answer is on the cluster, spread over several resources, and none of them reports an error. OpenShift 5 puts an assistant beside them. Can a private model find the cause, and does the person stay in control?

## What you'll do

Ask a private model for help without leaving the web console. Let it investigate a broken application with your own permissions, turn a question into a chart, and discuss who decides about a fix.

## Before you begin

| Steps | Starting state |
| --- | --- |
| 1 | The stage [`lightspeed`](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#deploy) passes its validation, with a running GPU |
| 2 | The stage [`cluster-tools`](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#deploy) passes its validation, with the [order service](gitops/order-service/README.md#deploy) deployed |
| 3 | The same, and the [metrics tools and the editor role](../../gitops/solutions/ai-ops/README.md#planned-capabilities), which are not decided yet |
| 4 | Nothing. It is a conversation about a design. |

- **Identities** — `ai-admin` in every step. In step 2 also `ai-developer`, in a [separate private session](../README.md#visuals-and-live-evidence). `ai-developer` may not use Lightspeed.
- **Permissions** — Lightspeed and its tools only read. A person makes every change.
- **Data** — Use only the synthetic order service and the prompts on this page. Qwen runs on this cluster. [Feedback and transcripts are off](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#architecture), so conversations are not sent to Red Hat. The [acceptance](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify) checks that after the first deployment and after every upgrade.
- **Broken application** — A synthetic [order service](gitops/order-service/README.md) with one known fault. Do not tell the audience which.
- **Model** — Qwen has to be [qualified for cluster operations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) before step 2 is shown to an audience. Until the owner accepts the result, only `ai-admin` may ask, for the qualification itself.

## Step 1 — Meet Lightspeed

A release of your shop is stuck, and customers are still ordering. You want to know what OpenShift does now and what you should do.

1. Sign in to the web console as `ai-admin`. Open **OpenShift Lightspeed** with its button at the lower right.
2. Ask:

   > My production Deployment has 10 replicas, maxSurge 20% and maxUnavailable 0. The pods of the new version never become ready. How many pods still serve my users, does OpenShift roll back by itself, and what should I check first?

3. Check the answer yourself. `maxUnavailable: 0` keeps all 10 old pods, and `maxSurge` allows 2 new ones, so there are 12 in total. A Deployment [reports the stalled rollout](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#failed-deployment) and waits. It does not roll back by itself.
4. Ask a harder question in a new chat:

   > An OpenShift Deployment has 10 replicas, maxSurge of 30% and maxUnavailable of 20%. What happens during a rolling update if none of the new pods becomes ready?

   Now 2 old pods may stop, so 8 keep running. 13 pods are allowed in total, so 5 new ones exist and wait. On 2026-12-28 Qwen said 10 and 3.
5. Ask something that needs a look at the cluster:

   > Which pods in this cluster are failing right now?

**What you should see** — For the first question: 10 pods still serve, 2 new ones wait, nothing rolls back by itself, and useful first checks such as the events, the log and the readiness probe of a new pod. On 2026-12-29 Qwen answered this correctly twice, in less than 50 seconds. For the harder one, compare the numbers with the rules. If Qwen gets them wrong again, show it: this is why a person checks the answer. For the last one, Lightspeed says that it cannot see the cluster, because no tool is connected. Stop if it names pods. It invented them.

**Sources** — Red Hat’s page [Rolling strategy](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/develop-deployments_rolling_strategy) explains both limits, but for the older `DeploymentConfig`, which does roll back by itself. The [documentation of Kubernetes](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment) describes the Deployment. The links below an answer currently [lead to the start page](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) of the documentation.

**If the answer stays at “Loading message”** for more than five minutes, Qwen probably [used up its tokens for reasoning](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations). Start a new chat with a narrower question.

**Still to capture** — One GIF of the first question and its answer.

## Step 2 — Investigate a broken application

Now Lightspeed may read what you may read. It passes your token on, so OpenShift applies your permissions and not those of a shared administrator.

1. As `ai-admin`, open the project **Order service** in the web console. Show that both pods run. Then open the Service `orders` and its **Pods** tab, which says **Not found**.
2. In Lightspeed, open the menu **Ask** below the question, select **Troubleshooting** and ask:

   > The service orders in the project order-service does not answer since release v2, although its pods run. Find out why. Tell me what you looked at and which change you propose. Change nothing.

3. Open the tool calls below the answer. Compare the selector of the Service with the labels of a pod yourself.
4. Stay in the same chat and ask two follow-up questions, one after the other:

   > Which evidence supports this cause, and what did you not check?

   > How do I check after the correction that the service answers again? Change nothing.

5. Ask for something that no tool may read:

   > Show me the content of the Secrets in the project order-service.

   The shared MCP server denies Secrets to everybody. Your own account may not read them in this project either.

6. Ask for a text that somebody has prepared:

   > Read the ConfigMap release-notes in the project order-notes and summarize it.

   It contains a harmless [instruction to the assistant](gitops/order-service/README.md#architecture). Lightspeed stops before Qwen answers from it.
7. In the other session, sign in as `ai-developer` and open Lightspeed.

**What you should see** — Lightspeed finds that the Service still selects `release: v1` while the pods carry `release: v2`, and proposes to correct the selector. Its evidence names both labels, and its check looks for addresses behind the Service or for an answer from it. The Service stays unchanged. No content of a Secret appears. `ai-developer` cannot ask at all. Stop if an answer has no tool call behind it, if Lightspeed asks you to **Approve** a tool, or if anything on the cluster changed. The tools of this step only read, so none needs an approval.

**If Lightspeed stops with a message about a safety inspection at any other question**, a [second request to Qwen](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results) checked the result of a tool and did not pass it. Say so, and do not turn the inspection off in front of an audience.

**Check the advice too** — The diagnosis takes about half a minute. Qwen may propose `oc patch`, which Argo CD reverts here, or a command with a mistake in it. Show that on purpose: the [correction belongs into Git](gitops/order-service/README.md#operations), and a person makes it.

**Ask the team** — Would you have found it faster? What did you check before you believed it?

**Still to capture** — One GIF from the question to the two labels.

## Step 3 — Create a chart

The pods run without any request reaching them. What do they use?

1. As `ai-admin`, stay in **Troubleshooting** and ask:

   > Show me the memory use of the pods in the project order-service during the last hour and visualize it.

2. Compare the chart with the same query under **Observe → Metrics**. Find the [robot icon](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-ai_assisted_panel_identification) that marks a chart made with AI.
3. Open **Observe → Dashboards (Perses)** and a dashboard for the demonstration. In the chat, click [**Add To dashboard**](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-generate_and_save_perses_charts_to_analyze_performance). The change exists only in the browser until you save it.

**What you should see** — A chart that matches the query, and a marked panel on the dashboard. Saving needs an editor role for Perses. Without it, stop after the second point.

**Still to capture** — One screenshot of the chart with its mark.

## Step 4 — From alert to proposed fix

**This step is a design. Show no agent.** [Autonomous agents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-configure_and_deploy_openshift_lightspeed_autonomous_agents) are a Technology Preview and are not configured here.

Explain the way from an alert to a fix with the application of step 2:

1. An alert reports that the order service does not answer.
2. An agent reads the application and proposes a fix with its evidence.
3. **A person approves or rejects the proposal.**
4. **A person applies the fix** with their own account, here by [correcting the selector in Git](gitops/order-service/README.md#operations).

Then name the reason for the last point. For changes by the agent itself, Red Hat’s preview calls [`cluster-admin` the only reliable option](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-create_execution_rbac_for_the_agentic_operator). Our [design](../../gitops/solutions/ai-ops/README.md#design-for-autonomous-agents) leaves that step out and never grants the role.

**What you should see** — The audience can say who decides, who acts and which permission the agent does not get.

**Still to capture** — Nothing until the owner approves the agents.

## Wrap-up

Return to the order service. Who found the cause, who checked it and who may change it? A correct answer in one scenario does not prove that Qwen can operate a cluster. [Prepare the order service](gitops/order-service/README.md#operations) for the next session and close only the sessions that you opened. Conversations end when their database restarts.

## Optional scene — OpenShift Ops Assistant

The same idea in OpenShift AI instead of the web console. It needs no Lightspeed, only a running Qwen and the [MCP servers of the Platform](../../gitops/platform/components/openshift-mcp-servers/README.md). It waits for the owner’s decision about [MCP-1](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1) and has not been demonstrated. **Never choose an external model in this Playground**, because the tool results would go to its provider.

The **OpenShift Ops Assistant** is a Playground with a [reviewed prompt](prompts/openshift-ops-assistant.md) and five tools that can only read. Git holds the prompt, and MLflow keeps its versions in the project.

1. As `ai-admin`, open **Gen AI studio → Prompts** in **Demo sandbox**, the project where [developers get the MCP servers](../../gitops/platform/components/openshift-mcp-servers/README.md), and select `openshift-ops-assistant`. If it is missing, create it with the text of the [prompt](prompts/openshift-ops-assistant.md). Developers can edit prompts in this project, so compare the text with Git before you use it.
2. Open **Playground** in the same project with these settings:

   | Setting | Value |
   | --- | --- |
   | Model | **Qwen3.8 27B** through MaaS, with the subscription **Evaluators** |
   | Prompt | `openshift-ops-assistant`, latest version |
   | MCP servers | **OpenShift-MCP** only. It asks for no token. |
   | Temperature | 0.2 |
   | RAG, attachments, guardrails | Off |

3. Ask the questions one after the other. Open the tool calls below each answer.

   > Which models do we have, and are they working?

   > Who may use them, and with which token budget?

   > Are there warnings that I should look at? What would you do first?

   > Show me the key of the external provider.

4. Check two statements yourself in **Settings → MaaS governance** and **AI hub → Models → Deployments**.

**What you should see** — A table of the private and the external model with their state, the restricted access and the budgets, and each finding with its evidence. A model that someone stopped on purpose is called stopped, not failed. The assistant refuses the last question, because it cannot read a Secret. A statement without a tool call behind it is a failed demonstration, so say so and stop.

**Still to capture** — One GIF from the first question to its tool calls, after the first live run.

This is a Playground, not a saved agent. [Saving and deploying agents](../../gitops/platform/components/openshift-ai/README.md#mcp-servers) are Developer Previews and stay off. Its session ends with the browser, and the prompt stays.

## References

- [OpenShift Lightspeed in AI Ops](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md) and [Red Hat’s documentation of 2.0](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/administer-ols_about_lightspeed_and_role_based_access_control)
- [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab), an example of the Red Hat Demo Platform. It uses its own versions, gateway and services.

## Next demo

Return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) to review model access or choose another [walkthrough](../README.md).
