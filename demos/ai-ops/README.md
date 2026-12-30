# AI Ops with OCP5

**Audience** — Cluster operators, platform owners and security teams.

**Status, 2026-12-30** — The owner accepted all four scenes on 2026-12-29, on an environment that no longer exists. [Launch](../../gitops/solutions/ai-ops/README.md#launch-on-a-new-cluster) and rehearse them on the next cluster before an audience sees them. Steps 2 to 4 use [cluster interaction](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_extend_ai_with_cluster_data), a Technology Preview. Qwen is [not qualified for cluster operations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations). The owner allows it for `ai-admin` and `ai-developer` in this demonstration only, so tell the audience and check its answers.

## Why this matters

Customers can’t reach the order service after a release. Both pods are running. Would you roll back?

## What you'll do

Ask OpenShift Lightspeed how a rollout protects customers. Then switch to **Troubleshooting** to find out why a running application is unreachable. Use the evidence to decide what you would change. Draw a chart that you check and save. Finish with a fix that Lightspeed applies only after your approval.

## Before you begin

- Use `ai-admin` in a fresh [private browser session](../README.md#visuals-and-live-evidence) for each scene, and `ai-developer` in a second one for step 4. Select dark mode. Use the **Red Hat OpenShift Lightspeed** button at the bottom right to open the panel. Select **Expand** for a larger view.
- Step 1 needs [Lightspeed](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify) and a running Qwen. Step 2 adds the [cluster tools](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools) and the [synthetic order service](gitops/order-service/README.md#verify). Step 3 needs the same tools and the project **Demo sandbox**, and the order service must have run for an hour. Step 4 needs [corrections with approval](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#corrections-with-approval). Keep the cause of the fault a surprise.
- Shortly before step 4, [check that Argo CD has synced the newest commit](gitops/order-service/README.md#operations). If it still has one to sync, it undoes your correction in front of the audience. Then ask everybody who publishes to `main` for a short pause, from this check until you have put the fault back.
- Ask one short question shortly before the audience arrives. Lightspeed can [report ready](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify) while Qwen does not answer.
- Use only the questions and synthetic data below. Lightspeed sends prompts and tool results to private Qwen through MaaS on this cluster. [Feedback and transcripts are off](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#architecture), although the chat shows Red Hat’s fixed notice that interactions may be used to improve its products. The tools work with your OpenShift permissions. Only step 4 changes something, and only after you approve it.

## Step 1 — Meet Lightspeed

A team asks whether it needs to roll back a stalled release. Start with a hypothetical Kubernetes Deployment. The live application in step 2 uses a StatefulSet.

1. As `ai-admin`, open Lightspeed and select **Ask**. No project selection is needed.
2. Ask the audience how many pods they expect to keep serving. Then ask Lightspeed.

   > My production Deployment has 10 replicas, maxSurge 20% and maxUnavailable 0. The pods of the new version never become ready. How many pods still serve my users, does OpenShift roll back by itself, and what should I check first?

3. Compare the answer with the [Deployment rollout rules](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment). Assume the existing replicas stay healthy. Ask which check the team would make before acting.

**What you should see** — All ten existing pods keep serving under those assumptions. Two more can start and wait for readiness. A stalled Deployment reports its lack of progress and [doesn’t roll back automatically](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#failed-deployment). Check the new pods’ events and readiness probes first.

![In Ask mode, Lightspeed explains why ten old pods keep serving and two new pods wait.](media/lightspeed-rollout.png)

*As `ai-admin`, review the explanation before acting. A suggested command is advice. Leave it unexecuted.*

## Step 2 — Investigate a broken application

The order service has a different symptom. The pods are ready, yet customers get no response. Let Lightspeed inspect the actual resources.

1. As `ai-admin`, open **Workloads → Pods** and select project `order-service`. Point out that `orders-0` and `orders-1` both show **Running** and **1/1**.
2. Open **Networking → Services → orders → Pods** in the same project. The tab says **Not found**. The Service exists. Which pods does it actually select?
3. Open Lightspeed. In the **Ask** menu below the prompt, choose **Troubleshooting** and ask the following question.

   > The service orders in the project order-service does not answer since release v2, although its pods run. Find out why. Tell me what you looked at and which change you propose. Change nothing.

4. Below the answer, open the call that listed the pods, such as `pods_list_in_namespace`. Inspect **Tool output** and compare a pod’s `release` label with **Pod selector** on the **Services** page. Keep raw tool output off screen when recording.
5. Ask the audience which single line they would change. For a follow-up, stay in the same conversation.

   > How do I check after the correction that the service answers again? Change nothing.

**What you should see** — Lightspeed identifies the mismatch. The Service selects `release=v1` while both ready pods carry `release=v2`. That leaves the Service with no backends. A reviewer can propose changing the selector to `v2` in Git. After an approved fix, look for two ready endpoints and a successful request from inside the cluster.

<details>
<summary>Watch ai-admin trace the outage to one label in order-service</summary>

![In Troubleshooting mode, Lightspeed finds that the Service selects release v1 while the pods carry v2. It proposes a change, applies nothing and lists the OpenShift tools it called.](media/lightspeed-orders.gif)

</details>

**Stop before making a change.** If the diagnosis lacks a matching tool result, the [safety inspection](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results) blocks the answer, or a tool asks for approval, pause the scene. Choose **Reject** for such a request. Leave the safeguards enabled. The inspection can also [reject a harmless result](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results). Ask a narrower question in a new chat then.

## Step 3 — Create a chart

Whatever the team decides, it wants to keep an eye on the order service. Ask for a chart, check it and keep it. The scene follows [Red Hat’s procedure](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-generate_and_save_perses_charts_to_analyze_performance).

1. As `ai-admin`, open **Observe → Dashboards (Perses)**. Create the dashboard `Investigation Hub` in the project **Demo sandbox**, or open it if it exists. The order service stays as Git declares it.
2. Open Lightspeed, choose **Troubleshooting** and ask the following question.

   > Show me the memory use of the container orders in the project order-service during the last hour, summed by pod. Use Prometheus and visualize it.

3. **Check it before you trust it.** Open `show_timeseries` below the answer and read its query. Then run this one in **Observe → Metrics** and compare the values.

   ```promql
   sum by (pod) (container_memory_working_set_bytes{namespace="order-service",container="orders"})
   ```

4. Keep the chat open and return to `Investigation Hub`. Hold the pointer over the chart in the chat, choose **Add To Dashboard** at its top right and save the dashboard. Until then, the chart exists only in your browser.
5. Open the dashboard again.

**What you should see** — One line for each of the two pods, between about 25 and 32 MB. The saved chart is still there and shows current values. The chat shows times in UTC, the dashboard in your local time.

<details>
<summary>Watch ai-admin turn a question into a saved chart in Demo sandbox</summary>

![In Troubleshooting mode, Lightspeed draws the memory of both order-service pods. The chart is added to the dashboard Investigation Hub and is still there after it is opened again.](media/lightspeed-chart.gif)

*The upper chart in the dashboard comes from an earlier rehearsal.*

</details>

**Why check** — Qwen writes the query. In a rehearsal with a less precise question, [one chart showed twice the real memory](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations), and nothing in the answer said so. If that happens in front of an audience, show the query and why a person reviews it.

## Step 4 — Fix it with your approval

The team agrees on the correction. Two people ask for it, and only one of them may change the service.

1. In a second private session, open Lightspeed as `ai-developer`, choose **Troubleshooting** and ask the question of step 2. The diagnosis is the same. Then ask for the correction.

   > Correct the selector of the service orders in the project order-service so that it matches the running pods. Change nothing else.

2. Ask Lightspeed for the same correction as `ai-admin`, in the chat of step 2 or in a new one.
3. The chat shows **Review required**. Open **View action details** and read the manifest with the audience. Is it the right project and the right Service? Does only the selector change?
4. If it contains more, choose **Reject** and say why. Lightspeed then proposes another version. Read that one too, and choose **Approve** once it is right. A request ends after 4 minutes.
5. Open **Networking → Services → orders → Pods**. Both pods appear.
6. Ask the audience what is still missing. The cluster is right and Git is not. Argo CD shows the application as **OutOfSync** until the change is in Git.

**What you should see** — Lightspeed tells `ai-developer` that its tools only read. For `ai-admin` it corrects the Service after the approval, and the Service reaches both pods.

<details>
<summary>Watch two people ask for the same fix in order-service</summary>

![Lightspeed has no tool to change the Service for ai-developer. ai-admin reads the manifest with the selector v2 and approves it. The Service then reaches both pods.](media/lightspeed-fix.gif)

*Before the second image, `ai-admin` rejected a first version that changed more than the selector. We covered the internal address of a pod in the last image.*

</details>

**Who enforces what** — The gateway decides who may call the tool, and it refuses `ai-developer`. Lightspeed holds each change that Qwen asks for until you decide. OpenShift limits every change to what you may do yourself, with or without an assistant. The approval keeps the model from acting on its own. It takes nothing away from an administrator, who could make the same change by hand.

**Why a person decides** — In three of four rehearsals, the first request [also rewrote an annotation](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) that nobody had mentioned. The second request changed the selector only. If the first one is right for you, approve it.

## Wrap-up

Would you still roll back the release? The application had two ready pods all along, and the Service selected neither. Lightspeed found the mismatch, a person checked the change and approved it, and the service answers again. The lasting correction [belongs into Git](gitops/order-service/README.md#operations), because the next sync of Argo CD undoes the one on the cluster.

[Put the fault back](gitops/order-service/README.md#operations) through Argo CD for the next presentation. Close only the private sessions you opened.

## Rehearsal record

On 2026-12-29, Lightspeed, the MCP servers, Qwen and the order service were synced and healthy at `9a00c9e`. We used separate private Chrome sessions in dark mode. The images show the actual answers. Wording and tool choices can vary.

| Scene | Live observation |
| --- | --- |
| Ask | `ai-admin` received the expected answer about ten serving replicas, two extra pods and no automatic rollback. The harder [qualification question](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) still failed. |
| Troubleshooting | Both pods were ready. The Service’s Pods tab showed **Not found** and its EndpointSlice had no ready backend. Lightspeed identified the mismatched labels and suggested changing the selector. We opened the pod tool result and checked the labels independently. The Service stayed at `v1`. We discussed how to verify recovery without applying the fix. |
| Chart | The present question ran three times in new chats and took between 18 and 34 seconds. Each query was the one in step 3. We read the values of two charts, and they matched Prometheus. `ai-admin` added one chart to `Investigation Hub`, saved it and opened it again. |
| Access | In a separate session, `ai-developer` saw **Not authorized** with no input field. This checks access to chat. `ai-developer` was admitted afterwards, for step 4. |
| Fix | At `801ac1a`, `ai-developer` got the same diagnosis and no tool for the correction. `ai-admin` corrected the Service twice. Each time the first request was rejected, because it changed more than the selector, and the second one was approved. The service answered both times. Argo CD undid the first correction after two minutes, because it had not synced the newest commit before. The second one stayed. At `867c0f6`, `ai-admin` rejected and approved once more, with a permission for this one Service. At `06c0b2d`, it did so again after the gateway had closed the changing tool to everybody but administrators. |

The recording of step 4 is from the first correction. The chart and the recordings of steps 2 and 3 are from the same day at `99736d4`, after Lightspeed changed to the [direct connection](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools). The diagnosis gave the same cause there. All three were recorded in the built-in browser of the Claude app. We compared the charts with Prometheus through its API, not in **Observe → Metrics**.

Keep refusal checks, the synthetic release notes and token accounting in [component acceptance](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify). See [limitations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) if a response stalls.

## Planned scene

This scene is outside the current live walkthrough. Keep its [prerequisites and decisions](../../gitops/solutions/ai-ops/README.md#design-for-autonomous-agents) with the solution.

### From alert to proposed fix

[Autonomous agents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-configure_and_deploy_openshift_lightspeed_autonomous_agents) are a deferred Technology Preview. No autonomous agent, provider or run is configured. The menu **Agentic Runs** in the console comes with the Operator and stays empty. In the [proposed design](../../gitops/solutions/ai-ops/README.md#design-for-autonomous-agents), an alert prompts an investigation. An agent presents evidence and proposes a correction. A person reviews the proposal and, if approved, changes the selector in Git. The agent gets no write access.

## References

- [OpenShift Lightspeed in AI Ops](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md) and [Red Hat’s documentation of 2.0](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/administer-ols_about_lightspeed_and_role_based_access_control)
- [OpenShift Ops Assistant](../models-as-a-service/README.md#step-11--give-qwen-access-to-openshift), a similar idea in Gen AI studio instead of the web console
- [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab), an example of the Red Hat Demo Platform. It uses its own versions, gateway and services.

## Next demo

Return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) to review model access or choose another [walkthrough](../README.md).
