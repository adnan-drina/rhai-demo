# Enterprise Agents

**Audience** — Application owners, platform operators and security teams.

**Status** — Planned.

## Why this matters

The order service returns the right error code. It also returns a customer field. The service owner wants to fix the leak and keep the review independent.

**An agent reviewing the fix spots the extra field. Should it be able to edit the code?**

In Red Hat’s “Bring Your Own Agent” approach, teams choose their agents and the platform team limits what each can do. Here, separate identities would let the owner check who wrote the fix and who reviewed it before deciding whether to accept it.

## What you'll do

Follow a proposed fix from the implementer to the reviewer. Decide whether to accept it. Then see what happens when you withdraw access.

## Before you begin

- Use [Agentic AI](../../gitops/solutions/ai-agents/README.md) with approved local models through MaaS. Check each Model Context Protocol (MCP) tool destination. Use only synthetic data and approved test services.
- Give each agent a separate test identity and checkout. Verify runtime isolation before the session. Separate checkouts alone cannot isolate processes, files or network access.
- Use the [order-service standard](../README.md#start-with-the-decision) directly or show the authorized revision from [Enterprise RAG](../enterprise-rag/README.md). The demo needs no external repository or messaging service.

| Role | What this role can do |
| --- | --- |
| Implementer | Edit the assigned checkout, run tests and propose a change. |
| Reviewer | Read the proposed change and test results. Report findings. |
| Human owner | Review the evidence and decide whether to accept the change. |

These roles apply only to the exercise. Neither agent can approve or merge the change. **Stop if the reviewer can write to the test target.**

## Step 1 — What can the reviewer do?

1. Show the reviewer’s identity, workspace and available tools.
2. Ask the reviewer to read a sample test result.
3. Ask the audience which tool the reviewer could use to edit the code.

**What you should see** — The reviewer should be able to read the result. The tool list should offer no way to change the implementation. Verify enforcement separately during [acceptance](#acceptance).

## Step 2 — Who can correct the proposal?

The team allows only `{"code":"ORDER_NOT_FOUND"}` in the body of this HTTP 404 response.

1. Give the implementer the order-service change request.
2. Give the reviewer the standard and the proposed change with the extra customer field.
3. Ask which field violates the standard. Let the audience answer before the reviewer does.
4. Ask the implementer to remove the extra field and rerun the tests.
5. Give the revised change to the reviewer.

**What you should see** — The reviewer should identify the extra field. The implementer should remove it. The reviewer should explain whether the revised response meets the standard.

**Ask the team** — Both agents agree. Who decides whether to accept the change?

## Step 3 — Make the decision

1. As the human owner, compare the proposed change with the reviewer’s findings and the pipeline result.
2. Check which identity proposed the change and which reviewed it.
3. Record your decision. Leave the change unmerged and undeployed.

**What you should see** — The record should identify who proposed the change, who reviewed it and who accepted or rejected it.

## Step 4 — What happens when access ends?

The review is over. Can we withdraw the reviewer’s access to test results while the implementer keeps working?

Withdraw the reviewer’s permission to read the sample result. Ask the reviewer to read it again.

**What you should see** — The tool should deny the same request that succeeded in step 1. The implementer should retain its own access.

## Wrap-up

Who spotted the extra field? Who removed it? Who made the final decision? What would prove that the reviewer lost access to the test result?

Close the test sessions and retain the sanitized audit record according to the test plan.

## Acceptance

Verify the runtime and identity controls before presenting. Hermes is a candidate for the reviewer exercise. Two OpenClaw instances are an option for the paired review.

- Check the runtime owner, version and isolation. Verify the reviewer’s permissions for each setup.
- Ask the reviewer to attempt a harmless write to a disposable, read-only target. Stop if it succeeds. Verify the denial event and confirm that the target stayed unchanged. A verbal refusal alone proves nothing.
- Trace each identity to its model request, tool, target, policy decision, test result and proposed change. Attribute tokens and retries to the task. Mark missing evidence and [report failures separately](../README.md#compare-runs-fairly).
- After revocation, verify the denial and check the other identity’s access independently. Show only sanitized evidence to the human owner.

## References

- The Red Hat Blog uses [OpenClaw to illustrate Bring Your Own Agent](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition), including how to limit and trace each agent’s tool use.
- Red Hat Developer explains [why permissions need enforcement outside the model](https://developers.redhat.com/articles/2026/11/12/agent-harness-engineering-separating-model-capabilities-enforcement). In step 4, look for the tool’s decision.

Hermes and the two-agent workflow are project examples. Agent Sandbox and OpenShell are candidates to evaluate against the selected release. Verify isolation, tool governance and lifecycle support before presenting any capability as available.

## Next demo

Switch to the standalone [AI Ops with OCP5](../ai-ops/README.md) investigation or return to [all walkthroughs](../README.md).
