# AI Ops with OCP5

**Audience** — Cluster operators, platform owners and security teams.

**Status** — Step 1 is prepared, but not demonstrated. The [shared MCP servers](../../gitops/platform/components/openshift-mcp-servers/README.md) are deployed, and version 1 of the prompt is in MLflow. It waits for a running Qwen and for the owner’s decision about [MCP-1](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1). Steps 2–4 are planned and need architecture review and release-specific verification. Check the [planned capabilities](../../gitops/solutions/ai-ops/README.md#planned-capabilities) before presenting.

## Why this matters

“Is our model service healthy, and who can use it?” The answer is spread over a dozen resources in three projects. An assistant can collect it in a minute. Can an operator check its conclusions and keep control over every change?

## What you'll do

Ask a private model about the model service and check its answer against the cluster. Then follow an alert to a proposed remedy, compare two users' tool access and locate the human decision to proceed or stop.

## Before you begin

- **For step 1**, you need `ai-admin`, a running Qwen with its evaluator access, and the MCP servers of stage 14. No other demo is needed. Nothing is changed on the cluster.
- **What leaves the cluster** — Nothing in step 1. Qwen runs here, and the tools are internal. **Never choose an external model in this Playground.** The tool results would go to its provider.
- **For steps 2–4**, prepare a disposable namespace, a synthetic fault, test identities and a recovery plan. Route requests through MaaS to an approved on-cluster model. OpenShift Lightspeed can send chats to Red Hat while cluster telemetry is on. Verify that path before entering any prompt and use synthetic information only.

## Step 1 — Inspect the model service

**Ready for the first run?** As of 2026-12-26:

| Needed | State |
| --- | --- |
| Prompt | Version 1 is in MLflow, in `private-models` |
| Tools | The five read-only tools passed their [functional test](../../gitops/platform/components/openshift-mcp-servers/README.md#verify) |
| Decision about [MCP-1](../../gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1) | **Open.** Reviewed with a recommendation, and the owner decides |
| Qwen | **Stopped.** Starting the GPU needs approval |
| A Playground that reaches Qwen through MaaS | Check it with the first question. One made before the [move of the model](../../gitops/platform/models/model-publication/README.md#deploy) has to be created again, with approval |

The **OpenShift Ops Assistant** is a Playground with a [reviewed prompt](prompts/openshift-ops-assistant.md) and five tools that can only read. Git holds the prompt, and MLflow keeps its versions in the project.

1. As `ai-admin`, open **Gen AI studio → Prompts** in **Private models** and select `openshift-ops-assistant`. If it is missing, create it with the text of the [prompt](prompts/openshift-ops-assistant.md).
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

## Step 2 — Investigate a failing workload

Ask OpenShift Lightspeed about the test workload as an authorized operator. Compare the explanation with the alert, metrics, logs and resource state. Repeat the request with an identity that lacks access.

**What you should see** — The operator can identify the responding model and check each claim against the evidence. The unauthorized request is denied.

## Step 3 — Check tool permissions

Use the [OpenShift-MCP-ReadWrite](../../gitops/platform/components/openshift-mcp-servers/README.md) server, which acts with the token of each user, to inspect the workload. Use a token of a restricted account, in a project whose registry only administrators can change. The server [offers no change yet](../../gitops/platform/components/openshift-mcp-servers/README.md#limitations). Test a harmless, disallowed write against the disposable target. Compare the tools offered through the proposed MCP Gateway to both identities. Test withdrawal of one permission when authorized.

**What you should see** — The permitted read succeeds, the write is refused and each call is attributed to its user. Withdrawing one permission leaves unrelated access intact. Stop on any unexpected write.

## Step 4 — Review the proposed remedy

Ask the operator to inspect the evidence, proposed change and way back. Record approval or rejection. Only an authorized operator may apply an approved fix to the disposable workload.

**What you should see** — A rejection leaves the workload unchanged. After an approved change, compare workload health and the original alert with the starting state.

## Wrap-up

Who authorized the change and how would you reverse it? Account for any temporary permissions and follow the agreed recovery plan for the disposable workload.

## References

[AI Ops](../../gitops/solutions/ai-ops/README.md) · [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab). The Red Hat Demo Platform lab provides the example. It uses its own product versions, gateway and services.

## Next demo

Return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) to review model access or choose another [walkthrough](../README.md).
