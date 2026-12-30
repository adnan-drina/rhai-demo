# AI Ops

Help cluster operators investigate problems with an approved private model and keep a person in control of every change. This solution owns the complete [OpenShift Lightspeed](components/openshift-lightspeed/README.md) installation, configuration and lifecycle under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md).

It builds on [Enterprise AI Platform](../../platform/README.md) and uses an [approved model](../../platform/models/README.md) through MaaS. It needs no other solution. Keep scenario tasks and fixtures in [AI Ops with OCP5](../../../demos/ai-ops/README.md).

**Status, 2026-12-30** — Accepted by the owner on 2026-12-29, on an earlier environment. [Launched](#launch-on-a-new-cluster) on a new cluster on 2026-12-30 at `57f6836`, up to step 5. Step 6 is open there, and the [checks](components/openshift-lightspeed/README.md#verify) of the earlier environment are history. [One comparison](components/openshift-lightspeed/README.md#compare-two-people) is open. [Autonomous agents](#design-for-autonomous-agents) and Qwen for general [cluster operations](components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) stay deferred.

## Launch on a new cluster

One stage, [`01-lightspeed`](argocd/overlays/01-lightspeed/), deploys the one component `ai-ops-lightspeed` in its final form: Qwen, the [reading tools](components/openshift-lightspeed/README.md#cluster-tools) and the [corrections after approval](components/openshift-lightspeed/README.md#corrections-with-approval).

| Step | What | Done when |
| --- | --- | --- |
| 1 | `plan lightspeed`, right after the bootstrap. It only reads. | It reports no Lightspeed that somebody else installed |
| 2 | [Deploy and test the Platform](../../../deployment/README.md#start-on-a-new-cluster) up to `models-as-a-service`, with a GPU | All functional tests passed, and Qwen runs |
| 3 | `apply order-service`. It does not need Lightspeed, and the chart of the walkthrough shows the last hour. | The [fault is there](../../../demos/ai-ops/gitops/order-service/README.md#verify) |
| 4 | `apply lightspeed`, while Qwen runs | The command reports the stage as deployed |
| 5 | [Show that Lightspeed uses Qwen](components/openshift-lightspeed/README.md#show-that-lightspeed-uses-qwen), without a question | MaaS counted tokens for Lightspeed |
| 6 | By a person: [compare two people](components/openshift-lightspeed/README.md#compare-two-people), then the [walkthrough](../../../demos/ai-ops/README.md) | Each person saw only what they may see, and the fault is back |

Leave `--test` out for both targets of AI Ops. They have no functional test, so the command would end with a failure. A person runs step 6 instead, because the conversation, the approval and the chart exist only in the web console.

**Why one stage** — Until 2026-12-30 there were three: `01-lightspeed`, `02-cluster-tools` and `03-remediation`. They were milestones for the acceptance and changed the same Application each time. All need the same stage of the Platform, and nothing waited for a result of the one before. Each later stage restarted the service, and the command could take the `Ready` of the old pod for the new one. The merged stage renders exactly what the third one did. On 2026-12-30 it took 9 minutes on a new cluster, and the order service 1 minute.

## What the walkthrough shows

The four steps of the [walkthrough](../../../demos/ai-ops/README.md) worked on [2026-12-29](#walkthrough-evidence).

| Scene | Support by Red Hat | What to know |
| --- | --- | --- |
| 1. Meet Lightspeed | Supported, with [vLLM on OpenShift AI](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_openshift_ai) | MaaS in front of it is [not a documented provider](components/openshift-lightspeed/README.md#limitations) |
| 2. Investigate a broken application | [Cluster interaction](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_extend_ai_with_cluster_data) is a Technology Preview, approved by the owner for reading on 2026-12-28 | Lightspeed reads over a [direct connection](components/openshift-lightspeed/README.md#cluster-tools) |
| 3. Create a chart | [Charts in Perses](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-generate_and_save_perses_charts_to_analyze_performance), on top of the same preview | One of five charts showed [wrong numbers](components/openshift-lightspeed/README.md#limitations), so a person checks the query |
| 4. Fix it with approval | [Operation approvals](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_govern_ai_operations), on top of the same preview | Qwen often [asks for more than the correction](components/openshift-lightspeed/README.md#limitations), so a person reads each request |

The [OpenShift Ops Assistant](../../../demos/models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) belongs to the MaaS walkthrough. It needs nothing from this solution.

### Walkthrough evidence

<details>
<summary>2026-12-29 · Diagnosis, chart and approved correction</summary>

The owner accepted all four [walkthrough steps](../../../demos/ai-ops/README.md) on 2026-12-29. Lightspeed, the MCP servers, Qwen and the order service were synced and healthy at `9a00c9e`. We used separate private Chrome sessions in dark mode. The images show the actual answers. Wording and tool choices can vary.

| Step | Live observation |
| --- | --- |
| Ask | `ai-admin` received the expected answer about ten serving replicas, two extra pods and no automatic rollback. The harder [qualification question](components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) still failed. |
| Troubleshooting | Both pods were ready. The Service’s Pods tab showed **Not found** and its EndpointSlice had no ready backend. Lightspeed identified the mismatched labels and suggested changing the selector. We opened the pod tool result and checked the labels independently. The Service stayed at `v1`. We discussed how to verify recovery without applying the fix. |
| Chart | The question in step 3 ran three times in new chats and took between 18 and 34 seconds. Each query was the one in step 3. We read the values of two charts, and they matched Prometheus. `ai-admin` added one chart to `Investigation Hub`, saved it and opened it again. |
| Access | In a separate session, `ai-developer` saw **Not authorized** with no input field. This checks access to chat. `ai-developer` was admitted afterwards, for step 4. |
| Fix | At `801ac1a`, `ai-developer` got the same diagnosis and no tool for the correction. `ai-admin` corrected the Service twice. Each time the first request was rejected, because it changed more than the selector, and the second one was approved. The service answered both times. Argo CD undid the first correction after two minutes, because it had not synced the newest commit before. The second one stayed. At `867c0f6`, `ai-admin` rejected and approved once more, with a permission for this one Service. At `06c0b2d`, it did so again after the gateway had closed the changing tool to everybody but administrators. |

The recording of step 4 is from the first correction. The chart and the recordings of steps 2 and 3 are from the same day at `99736d4`, after Lightspeed changed to the [direct connection](components/openshift-lightspeed/README.md#cluster-tools). The diagnosis gave the same cause there. All three were recorded in an embedded browser. We compared the charts with Prometheus through its API, not in **Observe → Metrics**.

Keep refusal checks, the synthetic release notes and token accounting in [component acceptance](components/openshift-lightspeed/README.md#verify). See [limitations](components/openshift-lightspeed/README.md#limitations) if a response stalls.

</details>

### Design for autonomous agents

[Autonomous agents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-configure_and_deploy_openshift_lightspeed_autonomous_agents) are a Technology Preview, deferred by the owner. The **Agentic Runs** page stays empty. No agent, provider or run is in Git. The proposed exercise starts with an alert. An agent investigates and proposes a fix. A person reviews the proposal and, if approved, changes the selector in Git. The agent has no write access. The table says what to decide before the first one. *Installed API* means the resource definitions of Lightspeed 2.0.3, read on the cluster of 2026-12-29.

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
- If Lightspeed already exists on a cluster, stop and [agree a handoff with its owner](../../../deployment/environments/rhdp-aws/README.md#handoff). `plan lightspeed` finds it, not the preflight.

See [open work](../../../docs/BACKLOG.md#ai-ops).
