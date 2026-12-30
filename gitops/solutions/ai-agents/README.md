# Agentic AI

Own isolated sandboxes, agent identities, runtimes, tool access of its agents, collaboration and monitoring. Evaluate task completion, authorization, delegation and revocation. Keep scenario-specific tasks in [Enterprise Agents](../../../demos/enterprise-agents/README.md).

This solution builds on [Enterprise AI Platform](../../platform/README.md) and uses [approved models](../../platform/models/README.md) through MaaS. It needs no other solution. The Platform owns the [shared MCP servers](../../platform/components/openshift-mcp-servers/README.md), and this solution decides which of its agents may use them. Implementation and support reviews for Hermes and OpenClaw are pending.

## Planned checks for Enterprise Agents

Verify runtime isolation and identity controls for the [paired review](../../../demos/enterprise-agents/README.md). Hermes is a candidate for the reviewer exercise. Two OpenClaw instances are an option for the paired review. Agent Sandbox and OpenShell are candidates. Check isolation, tool governance and lifecycle support for the selected release before adopting either.

- Check the runtime owner, version and isolation. Verify the reviewer’s permissions for each setup.
- Ask the reviewer to attempt a harmless write to a disposable, read-only target. Stop if it succeeds. Verify the denial event and confirm that the target stayed unchanged. A verbal refusal alone proves nothing.
- Trace each identity to its model request, tool, target, policy decision, test result and proposed change. Attribute tokens and retries to the task. Mark missing evidence and report failures separately.
- After revocation, verify the denial and check the other identity’s access independently. Show only sanitized evidence to the human owner.
