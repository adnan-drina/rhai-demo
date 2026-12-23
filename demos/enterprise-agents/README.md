# Enterprise Agents

**Planned walkthrough for application owners, platform operators and security teams.** Show how an enterprise can delegate a code change and retain control over tools, data and approval. Runtime choices, identity enforcement and live evidence remain unverified.

## Give the agents a bounded task

Use the [synthetic order-service change](../README.md#start-with-the-decision). Supply the approved standard directly for a standalone session. In a combined presentation, show the authorized revision from the RAG scene. Each agent works in a separate checkout with its own test identity.

| Role in this scenario | Permitted action | Action to withhold |
| --- | --- | --- |
| Implementer | Edit the assigned checkout, run tests and propose a diff | Approve or merge the change |
| Reviewer | Read the proposed diff and test evidence, then report findings | Modify the implementation or approve on the human’s behalf |
| Human owner | Review evidence and decide whether to accept the change | No automatic delegation of the final decision |

These are example roles for the demo. They do not grant permissions in this repository.

## Walk through the lifecycle

1. **Onboard one agent.** Start with Hermes as a candidate example. Show the owner, version, assigned identity, allowed tools and workspace. Explain how the runtime isolates files, processes and network access. Separate checkouts alone provide no runtime isolation.
2. **Demonstrate tool policy.** Give the first agent the reviewer role. Show a permitted read of a sample test result. Ask it to attempt a harmless write to a disposable, read-only test target. Confirm the policy denies it, the target remains unchanged and an operator can find the denied event. Stop if the write succeeds.
3. **Introduce collaboration.** Use two OpenClaw instances as the proposed example. Give the implementer the change request and the reviewer the proposed diff. Repeat the policy check for the reviewer. Ask the reviewer to flag a candidate response containing an extra customer field, then review the corrected version.
4. **Inspect the run.** Correlate each identity with the model request, tool, target, policy decision, test result and proposed diff. Attribute tokens and retries to the task. Show only sanitized evidence. Mark any missing attribution explicitly.
5. **Keep a human decision.** Present the diff, the independent findings and the pipeline result. Record acceptance or rejection. End the scene without merging or deploying.
6. **Withdraw access.** Revoke a disposable test identity’s tool permission. Repeat a previously allowed call and verify denial. Confirm the other identity retains its own access. End the test sessions and retain the sanitized audit record according to the agreed test plan.

## What this proves

The audience should be able to identify who proposed the change, who reviewed it, which action was blocked and who made the final decision. A verbal refusal by an agent is insufficient evidence of enforcement. Compare the observed decisions with the role table and [record failures separately](../README.md#compare-runs-fairly).

Use the [Agentic AI module](../../gitops/04-agentic-ai/README.md) with approved models from the [agentic-ai profile](../../deployment/profiles/README.md).

**Data flow.** Route model calls through MaaS to on-cluster models. Limit tools to synthetic project data and approved test services. Check Model Context Protocol (MCP) tool destinations independently of model routing. No external repository, messaging service or real customer system is needed.

[Red Hat’s OpenClaw example](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition) motivates the exercise. Hermes and the two-agent workflow are project examples. Agent Sandbox and OpenShell are candidates to evaluate against the selected release. Verify isolation, tool governance and lifecycle support before presenting any capability as available.
