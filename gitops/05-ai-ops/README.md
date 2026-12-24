# AI Ops

Help cluster operators investigate problems with an approved private model and keep a person in control of every change. AI Ops is optional. It owns the complete [OpenShift Lightspeed](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/install-install_the_operator_by_using_the_cli) installation, configuration and lifecycle under [ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md).

The planned [`ai-ops` profile](../../deployment/profiles/ai-ops/README.md) uses a model approved by [Enterprise AI Platform](../01-enterprise-ai-platform/model-lifecycle/README.md) through MaaS. It runs without AI Development Platform, Enterprise Data or Agentic AI. Keep scenario tasks and fixtures in [AI Ops with OCP5](../../demos/ai-ops/README.md).

**Status** — Planned. No component, manifest or product version is selected.

## Planned capabilities

Each capability needs its own architecture review and a check of the Red Hat documentation for the selected release. The support status below was read on 2026-12-24 and selects nothing.

| Capability | Intended outcome | Documented status | Reuse and open questions |
| --- | --- | --- | --- |
| OpenShift Lightspeed | Ask about the cluster in the web console | [Supported provider types](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_openshift_ai) include OpenShift AI models served with vLLM | Verify it works through MaaS. Reuse identities from `platform-access`. |
| Agentic troubleshooting | Investigate an alert and propose a fix | [Technology Preview in Lightspeed 2.0](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/whats_new-openshift_lightspeed_version_2_0) on OpenShift 5.0 | Decide whether a preview fits the demo. Reuse Platform monitoring. |
| OpenShift MCP Server | Give an assistant scoped, read-only cluster tools | [Generally available in OpenShift 5.0](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/whats_new-rn_ocp_release_notes_new_features). [Some toolsets](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/whats_new-rn_ocp_release_notes_technology_preview) remain Technology Preview | Its MCP Lifecycle Operator is [enabled through OpenShift AI](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-enabling_mcp_lifecycle_management), which `platform-rhoai-core` owns. |
| MCP Gateway and governed tool access | Authorize and limit each tool call in one place | [Generally available in Connectivity Link 1.5](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/whats_new-ref_relnotes_intro). Its OpenShift AI integration is Technology Preview | `platform-maas-operators` owns Connectivity Link. Settle gateway ownership before adding one. |
| Human-approved remediation | Apply a proposed change only after a person approves it | Part of the Lightspeed autonomous agents preview | Verify approval, permissions, evidence and rollback before any write. |

## Boundaries

- Reuse Platform’s GitOps, identity, monitoring, gateway and MaaS. Add no second copy.
- Agentic AI governs tools for application agents. AI Ops covers assistants that operate the cluster. Neither module requires the other.
- [Red Hat documents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/plan-con_plan_deployment_architecture) that Lightspeed sends chats and feedback to Red Hat while cluster telemetry is on. Use synthetic prompts and review this data path before the first installation.
- If Lightspeed already exists on a cluster, stop and identify its owner. The [preflight](../../deployment/environments/rhdp-aws/README.md#preflight) reports this.

See [open work](../../BACKLOG.md#ai-ops).
