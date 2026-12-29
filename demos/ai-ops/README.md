# AI Ops with OCP5

**Audience** — Cluster operators, platform owners and security teams.

**Status** — Both scenes have run in the OpenShift console. The owner accepted both stages on 2026-12-29. Stage 2 uses [cluster interaction](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_extend_ai_with_cluster_data), a Technology Preview. Limit step 2 to `ai-admin` rehearsals until the owner [qualifies Qwen for cluster operations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations).

## Why this matters

Customers can’t reach the order service after a release. Both pods are running. Would you roll back?

## What you'll do

Ask OpenShift Lightspeed how a rollout protects customers. Then switch to **Troubleshooting** to find out why a running application is unreachable. Use the evidence to decide what you would change in Git.

## Before you begin

- Use `ai-admin` in a fresh [private browser session](../README.md#visuals-and-live-evidence) for each scene. Select dark mode. Use the **Red Hat OpenShift Lightspeed** button at the bottom right to open the panel. Select **Expand** for a larger view.
- Step 1 needs [Lightspeed](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify) and a running Qwen. It also works after cluster tools are enabled. Step 2 adds the [cluster tools](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools) and the [synthetic order service](gitops/order-service/README.md#verify). Keep the cause of the fault a surprise.
- Use only the questions and synthetic data below. Lightspeed sends prompts and tool results to private Qwen through MaaS on this cluster. [Feedback and transcripts are off](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#architecture). The tools read with your OpenShift permissions. Leave all changes to a person.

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

![In Troubleshooting mode, Lightspeed calls OpenShift tools and compares the Service selector with the pod and StatefulSet labels.](media/lightspeed-orders.gif)

*Captured through the MCP Gateway. On the direct connection, the names of the tools no longer start with `openshift_`.*

</details>

**Stop before making a change.** If the diagnosis lacks a matching tool result, the [safety inspection](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results) blocks the answer, or a tool asks for approval, pause the scene. Leave the safeguards enabled.

## Wrap-up

Would you still roll back the release? The application has two ready pods. The Service selects neither. Lightspeed found the mismatch, the operator checked it and a person decides whether to [correct the selector in Git](gitops/order-service/README.md#operations). Argo CD would undo a direct patch.

Leave the fault in place for the next presentation. Close only the private sessions you opened.

## Rehearsal record

On 2026-12-29, Lightspeed, the MCP servers, Qwen and the order service were synced and healthy at `9a00c9e`. We used separate private Chrome sessions in dark mode. The images show the actual answers. Wording and tool choices can vary.

| Scene | Live observation |
| --- | --- |
| Ask | `ai-admin` received the expected answer about ten serving replicas, two extra pods and no automatic rollback. The harder [qualification question](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) still failed. |
| Troubleshooting | Both pods were ready. The Service’s Pods tab showed **Not found** and its EndpointSlice had no ready backend. Lightspeed identified the mismatched labels and suggested changing the selector. We opened the pod tool result and checked the labels independently. The Service stayed at `v1`. We discussed how to verify recovery without applying the fix. |
| Access | In a separate session, `ai-developer` saw **Not authorized** with no input field. This checks access to chat. A comparison between two authorized operators with different permissions remains open. |

The diagnosis worked again at `81dbbe2` on the same day, after Lightspeed changed to the [direct connection](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools).

Keep refusal checks, the synthetic release notes and token accounting in [component acceptance](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify). See [limitations](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) if a response stalls.

## Planned scenes

These scenes are outside the current live walkthrough. Keep their [prerequisites and decisions](../../gitops/solutions/ai-ops/README.md#planned-capabilities) with the solution.

### Create a chart

This scene ran on 2026-12-29 at `81dbbe2` and waits for the owner’s [acceptance](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify). It joins the walkthrough afterwards. It follows [Red Hat’s procedure](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-generate_and_save_perses_charts_to_analyze_performance).

1. As `ai-admin`, open **Observe → Dashboards (Perses)**. Create the dashboard `Investigation Hub` in the project **Demo sandbox**. The order service stays as Git declares it.
2. Open Lightspeed, choose **Troubleshooting** and ask the following question.

   > Show me the memory use of the container orders in the project order-service during the last hour, with one line for each pod. Use Prometheus and visualize it.

3. **Check it before you trust it.** Open `show_timeseries` below the answer and read its query. Then run this one in **Observe → Metrics** and compare the values.

   ```promql
   sum by (pod) (container_memory_working_set_bytes{namespace="order-service",container="orders"})
   ```

4. Keep the chat open and open `Investigation Hub`. Hold the pointer over the chart in the chat, choose **Add To Dashboard** at its top right and save the dashboard. Until then, the chart exists only in your browser.
5. Open the dashboard again.

**What you should see** — One line for each of the two pods, at about 26 MB. The saved chart is still there and shows current values. The chat shows times in UTC, the dashboard in your local time.

**Why check** — Qwen writes the query. In a rehearsal with a less precise question, [one chart showed twice the real memory](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations), and nothing in the answer said so. If that happens in front of an audience, show the query and why a person reviews it.

### From alert to proposed fix

[Autonomous agents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-configure_and_deploy_openshift_lightspeed_autonomous_agents) are a deferred Technology Preview. No autonomous agent, provider or run was configured during rehearsal. In the [proposed design](../../gitops/solutions/ai-ops/README.md#design-for-autonomous-agents), an alert prompts an investigation. An agent presents evidence and proposes a correction. A person reviews the proposal and, if approved, changes the selector in Git. The agent gets no write access.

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

4. Check two statements yourself in **Settings → MaaS governance** and **AI hub → Models → Deployments**.

**What you should see** — A table of the private and the external model with their state, the restricted access and the budgets, and each finding with its evidence. A model that someone stopped on purpose is called stopped, not failed. A statement without a tool call behind it is a failed demonstration, so say so and stop.

Coordinate this scene with the [MaaS walkthrough](../models-as-a-service/README.md) before recording it.

This is a Playground, not a saved agent. [Saving and deploying agents](../../gitops/platform/components/openshift-ai/README.md#mcp-servers) are Developer Previews and stay off. Its session ends with the browser, and the prompt stays.

## References

- [OpenShift Lightspeed in AI Ops](../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md) and [Red Hat’s documentation of 2.0](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/administer-ols_about_lightspeed_and_role_based_access_control)
- [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab), an example of the Red Hat Demo Platform. It uses its own versions, gateway and services.

## Next demo

Return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) to review model access or choose another [walkthrough](../README.md).
