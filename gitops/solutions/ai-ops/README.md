# AI Ops

Help cluster operators investigate problems with an approved private model and keep a person in control of every change. This solution owns the complete [OpenShift Lightspeed](components/openshift-lightspeed/README.md) installation, configuration and lifecycle under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md).

It builds on [Enterprise AI Platform](../../platform/README.md) and uses an [approved model](../../platform/models/README.md) through MaaS. It needs no other solution. Keep scenario tasks and fixtures in [AI Ops with OCP5](../../../demos/ai-ops/README.md).

**Status** — The owner approved the design on 2026-12-28. The first stage is deployed since that day, and [all its checks passed](components/openshift-lightspeed/README.md#verify) by 2026-12-29. The second and the third one are deployed since 2026-12-29, and [their checks passed](components/openshift-lightspeed/README.md#verify) too. The owner accepted all three on that day, and the final review of the architect kept them accepted. [Autonomous agents](#design-for-autonomous-agents) and Qwen for general [cluster operations](components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) stay deferred.

## Stages

| Stage | Component | Result |
| --- | --- | --- |
| [`01-lightspeed`](argocd/overlays/01-lightspeed/) | `ai-ops-lightspeed` | Administrators ask Qwen in the web console. No tool reads the cluster. |
| [`02-cluster-tools`](argocd/overlays/02-cluster-tools/) | `ai-ops-lightspeed` with a [shared MCP server](components/openshift-lightspeed/README.md#cluster-tools) | Lightspeed reads the cluster and its metrics with the permissions of the person who asks. |
| [`03-remediation`](argocd/overlays/03-remediation/) | `ai-ops-lightspeed` with [corrections after approval](components/openshift-lightspeed/README.md#corrections-with-approval) | `ai-admin` lets Lightspeed correct a resource after approving the change. `ai-developer` asks and reads. |

The first stage does not wait for the second one, which needs the shared MCP server of the Platform. Lightspeed asks this server directly since 2026-12-29.

`validate` shows that a stage is installed and that the service reports ready. It does not show that [Qwen answers or that a tool works](components/openshift-lightspeed/README.md#verify).

## Planned capabilities

The [walkthrough](../../../demos/ai-ops/README.md) follows these four milestones. Each one starts after the one before works. [Autonomous agents](#design-for-autonomous-agents) stay deferred.

| Milestone | Outcome | Documented status | What it still needs |
| --- | --- | --- | --- |
| 1. Meet Lightspeed | A private model answers in the web console | Supported, with [vLLM on OpenShift AI](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_openshift_ai) | Works since 2026-12-28, with the higher limit for long answers since 2026-12-29. Accepted by the owner on 2026-12-29. |
| 2. Investigate a broken application | A diagnosis from what the user may see | [Cluster interaction](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_extend_ai_with_cluster_data) is a Technology Preview, approved by the owner on 2026-12-28 for reading | Works since 2026-12-29, first through the MCP Gateway of the Platform and now on the [direct connection](components/openshift-lightspeed/README.md#cluster-tools). Accepted by the owner on 2026-12-29. The owner allows [Qwen for cluster operations](components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) in this demonstration only. |
| 3. Create a chart | A chart from a question, saved in Perses | [Visualizations](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-ai_assisted_panel_identification) | Works since 2026-12-29. `ai-admin` saved a chart in `demo-sandbox` and opened it again. **One of five charts showed [wrong numbers](components/openshift-lightspeed/README.md#limitations)**, so a person checks the query. Accepted by the owner on 2026-12-29. |
| 4. Fix it with approval | A person approves the exact change, and Lightspeed applies it with that person’s permissions | [Operation approvals](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_govern_ai_operations), on top of the same Technology Preview | Works since 2026-12-29, with the [design](components/openshift-lightspeed/README.md#corrections-with-approval) that the owner chose. `ai-admin` corrected the order service, and `ai-developer` could only read. **Qwen first [asked for more than the correction](components/openshift-lightspeed/README.md#limitations)**, so a person reads each request. Accepted by the owner on 2026-12-29. |

The [OpenShift Ops Assistant](../../../demos/models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) belongs to the MaaS walkthrough. It needs nothing from this solution.

### Design for autonomous agents

[Autonomous agents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-configure_and_deploy_openshift_lightspeed_autonomous_agents) are a Technology Preview, deferred by the owner. No agent, provider or run is in Git or on a cluster. The table says what to decide before the first one. *Installed API* means the resource definitions of Lightspeed 2.0.3 on the demo cluster, read on 2026-12-29.

| Topic | Documented behavior | Proposal |
| --- | --- | --- |
| Approval | An [ApprovalPolicy](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-configure_an_approval_policy_for_autonomous_agents) sets each stage to manual or automatic. Without one, that page lets every stage wait for a person, while the installed API makes the escalation report automatic by default. | Name all four stages as manual, so nothing depends on a default |
| Reading | The agent reads through a [binding that an administrator creates](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-creating_reader_rbac_for_the_agent_service_account). The Operator looks only for a `ClusterRoleBinding`, so the agent cannot be limited to one namespace this way. Red Hat’s example grants `cluster-reader` and `cluster-monitoring-view`. | A ClusterRole of our own with the few kinds of resources that the scenario needs, without Secrets. It still reads them in every namespace. Not tested. |
| Changing | For its own changes, Red Hat calls `cluster-admin` for the agentic Operator [the only reliable option](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-create_execution_rbac_for_the_agentic_operator) in this preview. A run without `spec.execution` skips that step and only proposes, says the installed API. | **Leave the execution step out and never grant `cluster-admin`.** The agent proposes, and a person applies the fix with their own account. Open is whether a run that [an alert starts](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/administer-autonomous_triggering_and_alert_filtering) can leave the step out. If not, a person starts the run. |
| Existing permission | The role that the Operator brings may already bind any ClusterRole, says its definition on the cluster. Withholding `cluster-admin` is therefore no hard limit for the Operator itself. | Rely on the missing execution step, and let only administrators work in `openshift-lightspeed` |
| Model | The agents use [their own provider and key](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-connect_a_vllm_server_through_the_openai_compatible_provider), not those of the `OLSConfig`. | Qwen through MaaS with a second key, so its usage stays visible |
| Stopping | [`AgenticOLSConfig`](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-how_openshift_lightspeed_autonomous_agents_configuration_works) can suspend all runs. | Agree who does it, and try it before the first alert |

## Boundaries

- Reuse the GitOps, identity, monitoring, MaaS and shared MCP services of the Platform. Add no MCP server, no shared administrator credential and no authentication of our own.
- The tools read. The owner chose [one that writes](components/openshift-lightspeed/README.md#corrections-with-approval) for `ai-admin`, with an approval for each call. Any other tool or agent that changes the cluster needs a decision of the owner.
- **Never connect a tool that reads the cluster to an external model.**
- Agentic AI governs tools for application agents. AI Ops covers assistants that operate the cluster. Neither solution requires the other.
- Feedback and transcripts [stay off](components/openshift-lightspeed/README.md#architecture), and demonstrations use synthetic data only.
- If Lightspeed already exists on a cluster, stop and identify its owner. The [preflight](../../../deployment/environments/rhdp-aws/README.md#preflight) reports this.

See [open work](../../../BACKLOG.md#ai-ops).
