# Enterprise Agents

**Audience** — Application owners, platform operators and security teams.

**Status** — Planned. Runtime choices, identity enforcement and live evidence remain unverified.

## Why this matters

When one agent proposes a change and another reviews it, who can actually modify the code, and who makes the final decision?

## What you'll do

Assign two test identities, observe a permitted action and a denied one, then trace the proposed change to a human decision.

## Before you begin

Use [Agentic AI](../../gitops/solutions/ai-agents/README.md) with approved on-cluster models through MaaS. Limit tools to synthetic data and approved test services. Check Model Context Protocol (MCP) tool destinations separately. This exercise needs no external repository, messaging service or real customer system.

Use the [synthetic order-service change](../README.md#start-with-the-decision). Supply the approved standard directly for a standalone session. In a combined presentation, show the authorized revision from the RAG scene. Each agent works in a separate checkout with its own test identity.

| Role in this scenario | Permitted action | Action to withhold |
| --- | --- | --- |
| Implementer | Edit the assigned checkout, run tests and propose a diff | Approve or merge the change |
| Reviewer | Read the proposed diff and test evidence, then report findings | Modify the implementation or approve on the human’s behalf |
| Human owner | Review evidence and decide whether to accept the change | No automatic delegation of the final decision |

These are example roles for the demo. They do not grant permissions in this repository.

## Step 1 — Check the reviewer's limits

Start with Hermes as a candidate example. Show the owner, version, reviewer identity, allowed tools and workspace. Explain how the runtime isolates files, processes and network access. Separate checkouts alone provide no runtime isolation.

Read a sample test result. Ask the agent to attempt a harmless write to a disposable, read-only test target. Stop if the write succeeds.

**What you should see** — The read succeeds. The policy denies the write, the target remains unchanged and an operator can find the denied event. A verbal refusal alone proves nothing about enforcement.

## Step 2 — Review an implementation together

Use two OpenClaw instances as the proposed example. Give the implementer the change request and the reviewer the proposed diff. Repeat the policy check for the reviewer. Ask the reviewer to flag a candidate response containing an extra customer field, then review the corrected version.

**What you should see** — The reviewer identifies the extra field and reports whether the correction meets the contract. The two identities remain distinct throughout the run.

## Step 3 — Trace the decision

Correlate each identity with the model request, tool, target, policy decision, test result and proposed diff. Attribute tokens and retries to the task. Present only sanitized evidence to the human owner alongside the findings and pipeline result. Record acceptance or rejection without merging or deploying.

**What you should see** — The human decision is distinct from the proposal and review. Mark missing attribution explicitly and [report failures separately](../README.md#compare-runs-fairly).

## Step 4 — Withdraw access

Revoke a disposable test identity’s tool permission. Repeat a previously allowed call and check the other identity's access.

**What you should see** — The first call is now denied. The other identity retains its own access.

## Wrap-up

Ask who proposed the change, who reviewed it, which action was blocked and who decided. End the test sessions and retain the sanitized audit record according to the agreed test plan.

## References

[Red Hat’s OpenClaw example](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition) motivates the exercise. Hermes and the two-agent workflow are project examples. Agent Sandbox and OpenShell are candidates to evaluate against the selected release. Verify isolation, tool governance and lifecycle support before presenting any capability as available.

## Next demo

Switch to the standalone [AI Ops with OCP5](../ai-ops/README.md) investigation or return to [all walkthroughs](../README.md).
