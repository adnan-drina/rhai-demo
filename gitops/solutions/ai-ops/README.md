# AI Ops

Help cluster operators investigate problems with an approved private model and keep a person in control of every change. This solution owns the complete [OpenShift Lightspeed](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/install-install_the_operator_by_using_the_cli) installation, configuration and lifecycle under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md).

It builds on [Enterprise AI Platform](../../platform/README.md) and uses an [approved model](../../platform/models/README.md) through MaaS. It needs no other solution. Keep scenario tasks and fixtures in [AI Ops with OCP5](../../../demos/ai-ops/README.md).

**Status** — Planned, with no component or manifest of its own. The first scene, the [OpenShift Ops Assistant](../../../demos/ai-ops/README.md#step-1--inspect-the-model-service), is prepared. It consists of a [reviewed prompt](../../../demos/ai-ops/prompts/openshift-ops-assistant.md), a Playground and the [shared MCP servers](../../platform/components/openshift-mcp-servers/README.md) of the Platform, so it needs no deployment here. It waits for a running Qwen and the owner’s decision about [MCP-1](../../platform/components/openshift-mcp-servers/README.md#review-of-mcp-1).

## Planned capabilities

Each capability needs its own architecture review and a check of the Red Hat documentation for the selected release. The support status below was read on 2026-12-24 and selects nothing.

| Capability | Intended outcome | Documented status | Reuse and open questions |
| --- | --- | --- | --- |
| OpenShift Lightspeed | Ask about the cluster in the web console | [Supported provider types](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_openshift_ai) include OpenShift AI models served with vLLM | Verify it works through MaaS. Reuse identities from `platform-access`. |
| Agentic troubleshooting | Investigate an alert and propose a fix | [Technology Preview in Lightspeed 2.0](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/whats_new-openshift_lightspeed_version_2_0) on OpenShift 5.0 | Decide whether a preview fits the demo. Reuse Platform monitoring. |
| OpenShift Ops Assistant | Ask about models, access, budgets and warnings, with read-only tools | A Playground is generally available, its discovery of [MCP servers](../../platform/components/openshift-ai/README.md#mcp-servers) is a Technology Preview | Saved or deployed agents need Developer Previews, which stay off. Decide after the first live session whether they justify an exception. |
| OpenShift MCP Server | Give an assistant scoped, read-only cluster tools | [Generally available in OpenShift 5.0](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/whats_new-rn_ocp_release_notes_new_features). [Some toolsets](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/whats_new-rn_ocp_release_notes_technology_preview) remain Technology Preview | The Platform owns it as [`platform-mcp-servers`](../../platform/components/openshift-mcp-servers/README.md). AI Ops decides which assistant uses it. |
| MCP Gateway and governed tool access | Authorize and limit each tool call in one place | [Generally available in Connectivity Link 1.5](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/whats_new-ref_relnotes_intro). Its OpenShift AI integration is Technology Preview | `platform-maas-operators` owns Connectivity Link. Red Hat asks for one in front of the OpenShift MCP Server, see [MCP-1](../../platform/components/openshift-mcp-servers/README.md#limitations). The owner accepted the shared servers without one on 2026-12-26. |
| Human-approved remediation | Apply a proposed change only after a person approves it | Part of the Lightspeed autonomous agents preview | Verify approval, permissions, evidence and rollback before any write. |

## Boundaries

- Reuse Platform’s GitOps, identity, monitoring, gateway and MaaS. Add no second copy.
- Agentic AI governs tools for application agents. AI Ops covers assistants that operate the cluster. Neither solution requires the other.
- [Red Hat documents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/plan-con_plan_deployment_architecture) that Lightspeed sends chats and feedback to Red Hat while cluster telemetry is on. Use synthetic prompts and review this data path before the first installation.
- If Lightspeed already exists on a cluster, stop and identify its owner. The [preflight](../../../deployment/environments/rhdp-aws/README.md#preflight) reports this.

See [open work](../../../BACKLOG.md#ai-ops).
