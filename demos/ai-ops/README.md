# AI Ops with OCP5

**Audience** — Cluster operators, platform owners and security teams.

**Status** — Planned. Each scene still needs architecture review and release-specific verification. Check the [planned capabilities](../../gitops/solutions/ai-ops/README.md#planned-capabilities) before presenting.

## Why this matters

An assistant can help investigate a failing workload. Can an operator check its conclusions and retain control over the fix?

## What you'll do

Follow an alert to a proposed remedy. Compare two users' tool access and locate the human decision to proceed or stop.

## Before you begin

Use [AI Ops](../../gitops/solutions/ai-ops/README.md) independently of the other demos. Prepare a disposable namespace, synthetic fault, test identities and a recovery plan. Route requests through MaaS to an approved on-cluster model. OpenShift Lightspeed can send chats to Red Hat while cluster telemetry is on. Verify that path before entering any prompt and use synthetic information only.

## Step 1 — Investigate a failing workload

Ask OpenShift Lightspeed about the test workload as an authorized operator. Compare the explanation with the alert, metrics, logs and resource state. Repeat the request with an identity that lacks access.

**What you should see** — The operator can identify the responding model and check each claim against the evidence. The unauthorized request is denied.

## Step 2 — Check tool permissions

Use the proposed OpenShift MCP Server to inspect the workload. Test a harmless, disallowed write against the disposable target. Compare the tools offered through the proposed MCP Gateway to both identities. Test withdrawal of one permission when authorized.

**What you should see** — The permitted read succeeds, the write is refused and each call is attributed to its user. Withdrawing one permission leaves unrelated access intact. Stop on any unexpected write.

## Step 3 — Review the proposed remedy

Ask the operator to inspect the evidence, proposed change and way back. Record approval or rejection. Only an authorized operator may apply an approved fix to the disposable workload.

**What you should see** — A rejection leaves the workload unchanged. After an approved change, compare workload health and the original alert with the starting state.

## Wrap-up

Who authorized the change and how would you reverse it? Account for any temporary permissions and follow the agreed recovery plan for the disposable workload.

## References

[AI Ops](../../gitops/solutions/ai-ops/README.md) · [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab). The Red Hat Demo Platform lab provides the example. It uses its own product versions, gateway and services.

## Next demo

Return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) to review model access or choose another [walkthrough](../README.md).
