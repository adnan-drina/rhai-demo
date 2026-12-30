# AI Ops with OCP5

**Who this is for** — Cluster operators, platform owners and security teams.

## Why this matters

You’re on call. Customers can’t reach the order service after a release. Both pods are ready.

**Would you roll back the release?**

OpenShift Lightspeed can help you investigate from the OpenShift console. Compare its explanation with the cluster data, then decide what to change. Your OpenShift permissions still apply, and you can reject a proposed fix that changes too much.

## What you'll do

Ask OpenShift Lightspeed to investigate the outage. Check its evidence, save a chart and decide whether to approve the proposed fix.

## How it works

Lightspeed can inspect the cluster to answer your question. Applying a fix requires a separate decision.

| Component | What it does for you |
| --- | --- |
| [OpenShift Lightspeed](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md) | You ask a question in the console. Lightspeed sends it and the tool results to private Qwen through Models-as-a-Service (MaaS). |
| [OpenShift Model Context Protocol (MCP) server](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools) | Lightspeed reads cluster data directly from this server using your OpenShift permissions. |
| Prometheus | You can compare its memory readings with the chart that Lightspeed draws. |
| [MCP Gateway](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#corrections-with-approval) | Only administrators can use the tool that changes resources. Lightspeed asks for approval, and OpenShift checks the administrator’s permissions. |

## Before you begin

- **Reading along?** Follow the screenshot and recordings. Compare each answer with the data in the console. Lightspeed’s wording and choice of tools can vary.
- **Trying it yourself?** Use the [AI Ops environment](../../gitops/solutions/ai-ops/README.md#launch-on-a-new-cluster) with Lightspeed and Qwen running. For the chart, the [sample order service](gitops/order-service/README.md#verify) needs an hour of metrics. Sign in to the OpenShift console as `ai-admin`. You’ll use `ai-developer` in a separate browser profile in step 4.
- **Keep the data private.** Use only the questions and synthetic data below. [Feedback and transcripts are off](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#architecture). The chat still displays Red Hat’s standard notice about using interactions to improve its products.

Steps 2–4 use [cluster interaction](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_extend_ai_with_cluster_data), a Technology Preview. Qwen is [not qualified for general cluster operations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations). Only the two demo accounts may use it for this exercise. Check each answer against the evidence.

## Step 1 — Meet Lightspeed

In **Ask** mode, OpenShift Lightspeed can use product documentation to explain how OpenShift works. Start with a rollout question. If the new pods never become ready, how many of the original ten can still serve traffic?

1. As `ai-admin`, open **Red Hat OpenShift Lightspeed** at the bottom right of the console. Choose **Expand**.
2. Select **Ask**. You don’t need to select a project. Send this question.

   > My production Deployment has 10 replicas, maxSurge 20% and maxUnavailable 0. The pods of the new version never become ready. How many pods still serve my users, does OpenShift roll back by itself, and what should I check first?

3. Assume the existing replicas stay healthy. Compare the answer with the [Deployment rollout rules](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment).

**What you should see** — All ten existing pods keep serving under those assumptions. Two more can start and wait for readiness. A stalled Deployment reports its lack of progress and [doesn’t roll back automatically](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#failed-deployment). Check the new pods’ events and readiness probes first.

![In Ask mode, Lightspeed explains why ten old pods keep serving and two new pods wait.](media/lightspeed-rollout.png)

Keep this example hypothetical. Don’t run suggested commands.

## Step 2 — Both pods are ready. Where did the traffic go?

An OpenShift Service uses labels to find the pods that should receive traffic. The order service runs in a StatefulSet. Do its pods have the labels the Service expects?

In **Troubleshooting** mode, Lightspeed can ask the [read-only MCP server](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools) for the actual pod labels. Your OpenShift permissions apply. If a tool asks for approval, choose **Reject** and stop. If the answer lacks evidence or the [safety inspection](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results) blocks it, stop and leave the safeguards enabled.

1. As `ai-admin`, open **Workloads → Pods** in `order-service`.
2. Find `orders-0` and `orders-1`. Both show **Running** and **1/1**.
3. Open **Networking → Services → orders → Pods**. The tab says **Not found**.
4. In Lightspeed, select **Troubleshooting** from the **Ask** menu. Send this question.

   > The service orders in the project order-service does not answer since release v2, although its pods run. Find out why. Tell me what you looked at and which change you propose. Change nothing.

5. Open the call that listed the pods, such as `pods_list_in_namespace`. Keep the raw **Tool output** private.
6. Compare the `release` label in the tool result with **Pod selector** on the **Services** page.

**What you should see** — The Service selects `release=v1`. Both pods carry `release=v2`. Neither matches, so the Service has nowhere to send traffic.

![In Troubleshooting mode, Lightspeed finds that the Service selects release v1 while the pods carry v2. It proposes a change, applies nothing and lists the OpenShift tools it called.](media/lightspeed-orders.gif)

Would a rollback address the cause? Before you change anything, ask a follow-up question in the same chat.

> How do I check after the correction that the service answers again? Change nothing.

After an approved fix, look for two ready endpoints and a successful request from inside the cluster. Leave the Service unchanged until step 4.

If the safety inspection [rejects a harmless result](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results), start a new chat with a narrower question.

## Step 3 — Create a chart

The next shift wants to know how much memory each pod used during the last hour. Can you [save a chart](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-generate_and_save_perses_charts_to_analyze_performance) they can trust?

Prometheus records memory use over time. Lightspeed can draw a chart from those measurements. Perses lets you save the chart on a dashboard for the next shift.

1. As `ai-admin`, open **Observe → Dashboards (Perses)**. In **Demo sandbox**, open `Investigation Hub` or create it if needed.
2. In Lightspeed, select **Troubleshooting**. Ask for the chart.

   > Show me the memory use of the container orders in the project order-service during the last hour, summed by pod. Use Prometheus and visualize it.

3. Open `show_timeseries` below the answer. Read its query. In **Observe → Metrics**, run the following query and compare the values.

   ```promql
   sum by (pod) (container_memory_working_set_bytes{namespace="order-service",container="orders"})
   ```

4. If the values differ, check what the query counts before saving anything. If they match, keep the chat open and return to `Investigation Hub`.
5. Hover over the chart in the chat. Select **Add To Dashboard** at the top right.
6. Save the dashboard. Open it again.

**What you should see** — The saved chart shows one line per pod. In this example, each pod used about 25–32 MB. Your values may differ. The chat uses UTC. The dashboard uses local time.

![In Troubleshooting mode, Lightspeed draws the memory of both order-service pods. The chart is added to the dashboard Investigation Hub and is still there after it is opened again.](media/lightspeed-chart.gif)

*The upper chart was already on the dashboard.*

Why compare the query with Prometheus? In one run, [the chart showed twice the actual memory use](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations). Qwen counted both the container and the whole pod.

## Step 4 — Fix it with your approval

A developer and an administrator ask for the same fix. The [MCP Gateway](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#corrections-with-approval) controls who can call the tool that edits the Service. Which user gets a chance to approve the change?

**Before changing the sample service**, [confirm that Argo CD synced the latest commit](gitops/order-service/README.md#operations). Coordinate a pause in publishing to `main` until the sample fault is restored. A new sync can undo the fix. If you can’t arrange a pause, use the recording instead.

**As the developer**

1. In a separate browser profile, sign in as `ai-developer`. In Lightspeed, select **Troubleshooting**.
2. Repeat the first question from [step 2](#step-2--both-pods-are-ready-where-did-the-traffic-go). Then request the fix.

   > Correct the selector of the service orders in the project order-service so that it matches the running pods. Change nothing else.

Lightspeed should explain that the developer has read-only tools. If it offers to apply the change, reject it and stop.

**As the administrator**

1. Return to `ai-admin`. In **Troubleshooting**, request the same fix.
2. At **Review required**, open **View action details**. Each request expires after four minutes.
3. Check the project (`order-service`) and Service (`orders`). Does the proposal change only the selector to `release=v2`?
4. If anything else changes, choose **Reject**. Review any new proposal from the start.
5. Choose **Approve** only for the correct change.
6. Open **Networking → Services → orders → Pods**.

**What you should see** — After approval, both pods appear under the Service. Argo CD shows **OutOfSync** because Git still specifies `v1`.

![Lightspeed has no tool to change the Service for ai-developer. ai-admin reads the manifest with the selector v2 and approves it. The Service then reaches both pods.](media/lightspeed-fix.gif)

*The administrator rejected the first proposal because it changed more than the selector. The final frame hides an internal pod address.*

Would you accept an extra annotation? [The first proposal added one in three of four runs](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations).

**Who controls the change?** Only administrators can call this tool. Even after you approve the proposal in Lightspeed, OpenShift checks your permission to edit the Service.

## What you've learned

**Would you roll back this release?** Both pods were ready. The Service still selected the old release. Changing its selector let traffic reach the new pods without a rollback.

Lightspeed helped identify the mismatch. You can check its diagnosis against the pod labels, verify its chart against Prometheus and decide which change to approve.

**What would you tell the next shift?** The correction worked temporarily. At the next sync, Argo CD restores the selector from Git. A permanent fix [belongs in Git](gitops/order-service/README.md#operations).

If you changed the sample service, ask a cluster administrator to [restore the fault through Argo CD](gitops/order-service/README.md#operations). Let the team know when publishing can resume. Sign out of both demo accounts.

## Explore further

- [OpenShift Lightspeed in AI Ops](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md) and [Red Hat’s documentation of 2.0](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/administer-ols_about_lightspeed_and_role_based_access_control)
- Red Hat Developer’s [article on interpreting telemetry](https://developers.redhat.com/articles/2026/08/06/ai-layer-observability-making-telemetry-human-readable) separates the assistant’s explanation from the operator’s decision. Here we check the labels and the chart query ourselves.
- The Red Hat Blog explains [how the MCP Gateway controls access to tools](https://www.redhat.com/en/blog/operationalizing-agentic-ai-day-0-2-blueprint-enterprise-infrastructure). Step 4 shows why the same request gets different results for two users.
- Compare Lightspeed with the [OpenShift Ops Assistant in Gen AI studio](../models-as-a-service/README.md#step-11--give-qwen-access-to-openshift).
- [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab), an example of the Red Hat Demo Platform. It uses its own versions, gateway and services.

## Next demo

Return to the [walkthrough catalog](../README.md#walkthrough-catalog) to choose another question.
