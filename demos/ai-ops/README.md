# AI Ops with OCP5

**Audience** — Cluster operators, platform owners and security teams.

**Status** — All four scenes demonstrated. See the [rehearsal record](#rehearsal-record).

## Why this matters

You’re on call. Customers can’t reach the order service after a release. Both pods are running. **Would you roll back?**

You need to restore service. What evidence would you check first, and who can authorize a change?

In the Red Hat OpenShift console, you can compare Lightspeed’s explanation with the cluster data it used. Your OpenShift permissions still apply.

## What you'll do

Ask OpenShift Lightspeed to investigate the outage. Check its evidence, save a chart and decide whether to approve the proposed fix.

## Before you begin

**Tell the audience** — Steps 2–4 use [cluster interaction](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_extend_ai_with_cluster_data), a Technology Preview. Qwen is [not qualified for cluster operations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations). The owner permits `ai-admin` and `ai-developer` to use it for this demo only. Check its answers.

- **Prepare the service.** Follow the [launch guide](../../gitops/solutions/ai-ops/README.md#launch-on-a-new-cluster). Start the [synthetic order service](gitops/order-service/README.md#verify) at least an hour before the chart scene. Keep the fault a surprise.
- **Check access.** Step 1 needs [Lightspeed](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify) and a running Qwen. Ask a short question before the session. A ready status alone cannot tell you whether Qwen will answer. Step 2 adds [cluster tools](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools). Step 3 saves a dashboard in **Demo sandbox**. Only step 4 changes the order service, through [corrections with approval](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#corrections-with-approval).
- **Prepare the browser.** Use a fresh [private session](../README.md#visuals-and-live-evidence) in dark mode as `ai-admin` for each scene. For step 4, use a separate profile for `ai-developer`. Open **Red Hat OpenShift Lightspeed** at the bottom right. Select **Expand** for a larger view.
- **Protect the data.** Use only the questions and synthetic data below. Lightspeed sends prompts and tool results to private Qwen through MaaS on this cluster. The tools use your OpenShift permissions. [Feedback and transcripts are off](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#architecture). The chat still displays Red Hat’s standard notice about using interactions to improve its products.

## Step 1 — Meet Lightspeed

Suppose a Deployment stalls during a release. Will OpenShift roll it back for us?

1. As `ai-admin`, open Lightspeed and select **Ask**. No project selection is needed.
2. Ask the audience how many pods will keep serving. Then ask Lightspeed.

   > My production Deployment has 10 replicas, maxSurge 20% and maxUnavailable 0. The pods of the new version never become ready. How many pods still serve my users, does OpenShift roll back by itself, and what should I check first?

3. Assume the existing replicas stay healthy. Compare the answer with the [Deployment rollout rules](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment).

**What you should see** — All ten existing pods keep serving under those assumptions. Two more can start and wait for readiness. A stalled Deployment reports its lack of progress and [doesn’t roll back automatically](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#failed-deployment). Check the new pods’ events and readiness probes first.

![In Ask mode, Lightspeed explains why ten old pods keep serving and two new pods wait.](media/lightspeed-rollout.png)

**Ask the team** — Which check would you make first? Leave any suggested commands unexecuted.

## Step 2 — Both pods are ready. Where did the traffic go?

Our order service uses a StatefulSet. Before we roll back, let’s check which pods the Service can reach.

**Stop if the diagnosis lacks evidence or the [safety inspection](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results) blocks the answer.** Keep the safeguards on. If a tool requests approval, choose **Reject** and pause the scene.

1. As `ai-admin`, open **Workloads → Pods** in `order-service`.
2. Find `orders-0` and `orders-1`. Both show **Running** and **1/1**.
3. Open **Networking → Services → orders → Pods**. The tab says **Not found**.
4. In Lightspeed, select **Troubleshooting** from the **Ask** menu. Send this question.

   > The service orders in the project order-service does not answer since release v2, although its pods run. Find out why. Tell me what you looked at and which change you propose. Change nothing.

5. Open the call that listed the pods, such as `pods_list_in_namespace`. Keep raw **Tool output** off screen when recording.
6. Compare the `release` label in the tool result with **Pod selector** on the **Services** page.

**What you should see** — The Service selects `release=v1`. Both pods carry `release=v2`. Neither matches, so the Service has nowhere to send traffic.

<details>
<summary>Watch ai-admin trace the outage to one label in order-service</summary>

![In Troubleshooting mode, Lightspeed finds that the Service selects release v1 while the pods carry v2. It proposes a change, applies nothing and lists the OpenShift tools it called.](media/lightspeed-orders.gif)

</details>

**Ask the team** — Would you still roll back? Which line would you change first?

Stay in the same conversation.

> How do I check after the correction that the service answers again? Change nothing.

After an approved fix, look for two ready endpoints and a successful request from inside the cluster. Leave the Service unchanged until step 4.

If the inspection [rejects a harmless result](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results), try a narrower question in a new chat.

## Step 3 — Create a chart

How much memory did each pod use during the last hour? Let’s [save a chart](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-generate_and_save_perses_charts_to_analyze_performance) the next operator can use.

1. As `ai-admin`, open **Observe → Dashboards (Perses)**. In **Demo sandbox**, open `Investigation Hub` or create it if needed.
2. In Lightspeed, select **Troubleshooting**. Ask for the chart.

   > Show me the memory use of the container orders in the project order-service during the last hour, summed by pod. Use Prometheus and visualize it.

3. Open `show_timeseries` below the answer. Read its query. In **Observe → Metrics**, run the following query and compare the values.

   ```promql
   sum by (pod) (container_memory_working_set_bytes{namespace="order-service",container="orders"})
   ```

4. Keep the chat open. Return to `Investigation Hub`.
5. Hover over the chart in the chat. Select **Add To Dashboard** at the top right.
6. Save the dashboard. Open it again.

**What you should see** — The saved chart shows one line per pod. In our rehearsal, each pod used about 25–32 MB. The chat uses UTC. The dashboard uses local time.

<details>
<summary>Watch ai-admin turn a question into a saved chart in Demo sandbox</summary>

![In Troubleshooting mode, Lightspeed draws the memory of both order-service pods. The chart is added to the dashboard Investigation Hub and is still there after it is opened again.](media/lightspeed-chart.gif)

*The upper chart in the dashboard comes from an earlier rehearsal.*

</details>

**Ask the team** — Why check the query before saving the chart? In one rehearsal, [the chart showed twice the actual memory use](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations). Qwen counted both the container and the whole pod.

## Step 4 — Fix it with your approval

A developer and an administrator ask for the same fix. Whose request can change the Service?

**Before the change** — [Confirm that Argo CD synced the latest commit](gitops/order-service/README.md#operations). Ask the team to pause publishing to `main` until you restore the fault. A new sync can undo the fix.

**As the developer**

1. In the separate session, open Lightspeed as `ai-developer`. Select **Troubleshooting**.
2. Repeat the first question from step 2. Then request the fix.

   > Correct the selector of the service orders in the project order-service so that it matches the running pods. Change nothing else.

Lightspeed should explain that the developer has read-only tools. If it offers to apply the change, reject it and stop.

**As the administrator**

1. As `ai-admin`, ask Lightspeed for the same fix in **Troubleshooting**.
2. At **Review required**, open **View action details**. Each request expires after four minutes.
3. Check the project (`order-service`) and Service (`orders`). Does the proposal change only the selector to `release=v2`?
4. If anything else changes, choose **Reject**. Review any new proposal from the start.
5. Choose **Approve** only for the correct change.
6. Open **Networking → Services → orders → Pods**.

**What you should see** — After approval, both pods appear under the Service. Argo CD shows **OutOfSync** because Git still specifies `v1`.

<details>
<summary>Watch two people ask for the same fix in order-service</summary>

![Lightspeed has no tool to change the Service for ai-developer. ai-admin reads the manifest with the selector v2 and approves it. The Service then reaches both pods.](media/lightspeed-fix.gif)

*Before the second image, `ai-admin` rejected a first version that changed more than the selector. We covered the internal address of a pod in the last image.*

</details>

**Ask the team** — Would you approve a proposal that also changed an annotation? In three of four rehearsals, [the first proposal did exactly that](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations). The next proposal changed only the selector.

<details>
<summary>Who controls the change?</summary>

The MCP Gateway restricts the change tool to administrators. Lightspeed waits for approval in the chat. OpenShift checks the caller’s permissions. The administrator can still make an authorized change by hand.

</details>

## Wrap-up

Would you still roll back? Both pods were ready all along. Lightspeed found the mismatch. In our rehearsal, the administrator rejected a proposal that changed too much, then approved just the selector change. The Service now selects both pods.

**What would you tell the next shift?** The fix restored service in our rehearsal. At the next sync, Argo CD restores the selector from Git. A permanent fix [belongs in Git](gitops/order-service/README.md#operations).

For the next session, ask a cluster administrator to [restore the fault](gitops/order-service/README.md#operations) through Argo CD. Tell the team they can publish again. Close only the private sessions you opened.

## Rehearsal record

The owner accepted all four scenes on 2026-12-29. Lightspeed, the MCP servers, Qwen and the order service were synced and healthy at `9a00c9e`. We used separate private Chrome sessions in dark mode. The images show the actual answers. Wording and tool choices can vary.

| Scene | Live observation |
| --- | --- |
| Ask | `ai-admin` received the expected answer about ten serving replicas, two extra pods and no automatic rollback. The harder [qualification question](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) still failed. |
| Troubleshooting | Both pods were ready. The Service’s Pods tab showed **Not found** and its EndpointSlice had no ready backend. Lightspeed identified the mismatched labels and suggested changing the selector. We opened the pod tool result and checked the labels independently. The Service stayed at `v1`. We discussed how to verify recovery without applying the fix. |
| Chart | The present question ran three times in new chats and took between 18 and 34 seconds. Each query was the one in step 3. We read the values of two charts, and they matched Prometheus. `ai-admin` added one chart to `Investigation Hub`, saved it and opened it again. |
| Access | In a separate session, `ai-developer` saw **Not authorized** with no input field. This checks access to chat. `ai-developer` was admitted afterwards, for step 4. |
| Fix | At `801ac1a`, `ai-developer` got the same diagnosis and no tool for the correction. `ai-admin` corrected the Service twice. Each time the first request was rejected, because it changed more than the selector, and the second one was approved. The service answered both times. Argo CD undid the first correction after two minutes, because it had not synced the newest commit before. The second one stayed. At `867c0f6`, `ai-admin` rejected and approved once more, with a permission for this one Service. At `06c0b2d`, it did so again after the gateway had closed the changing tool to everybody but administrators. |

The recording of step 4 is from the first correction. The chart and the recordings of steps 2 and 3 are from the same day at `99736d4`, after Lightspeed changed to the [direct connection](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools). The diagnosis gave the same cause there. All three were recorded in an embedded browser. We compared the charts with Prometheus through its API, not in **Observe → Metrics**.

Keep refusal checks, the synthetic release notes and token accounting in [component acceptance](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify). See [limitations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) if a response stalls.

## Planned scene

This scene is outside the current live walkthrough. Keep its [prerequisites and decisions](../../gitops/solutions/ai-ops/README.md#design-for-autonomous-agents) with the solution.

### From alert to proposed fix

[Autonomous agents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-configure_and_deploy_openshift_lightspeed_autonomous_agents) are a deferred Technology Preview. No autonomous agent, provider or run is configured. The menu **Agentic Runs** in the console comes with the Operator and stays empty. In the [proposed design](../../gitops/solutions/ai-ops/README.md#design-for-autonomous-agents), an alert prompts an investigation. An agent presents evidence and proposes a correction. A person reviews the proposal and, if approved, changes the selector in Git. The agent gets no write access.

## References

- [OpenShift Lightspeed in AI Ops](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md) and [Red Hat’s documentation of 2.0](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/administer-ols_about_lightspeed_and_role_based_access_control)
- Red Hat Developer’s [article on interpreting telemetry](https://developers.redhat.com/articles/2026/08/06/ai-layer-observability-making-telemetry-human-readable) separates the assistant’s explanation from the operator’s decision. Here we check the labels and the chart query ourselves.
- The Red Hat Blog explains [how the MCP Gateway controls access to tools](https://www.redhat.com/en/blog/operationalizing-agentic-ai-day-0-2-blueprint-enterprise-infrastructure). Step 4 shows why the same request gets different results for two users.
- [OpenShift Ops Assistant](../models-as-a-service/README.md#step-11--give-qwen-access-to-openshift), a similar idea in Gen AI studio instead of the web console
- [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab), an example of the Red Hat Demo Platform. It uses its own versions, gateway and services.

## Next demo

Return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) to review model access or choose another [walkthrough](../README.md).
