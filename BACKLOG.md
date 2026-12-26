# Backlog

Outstanding work, open decisions and known limitations. Each item names the problem, its impact and what closes it. Details and evidence are in the linked guide. Remove an item once its evidence is recorded there, and keep credentials and cluster details out of this file.

## Current priorities

1. **Qualify and promote Qwen.** Review the [evidence](gitops/platform/models/qwen3-8-27b/README.md#qualification), agree on the criteria and [decide](#decisions-required). Then open developer access with a separate change. Verifying it needs a running GPU, which the owner approves.
2. **Check the new pages in the browser.** The usage dashboards, the MCP pages and the external model were tested through their APIs only. See [Task 006](#task-006-models-as-a-service).
3. **Ask Red Hat Support about OBS-1** before the exception ends on 2027-01-24. See [known limitations](#known-limitations).
4. **Reproduce both profiles** on a [fresh environment](#rhdp-validation). Until then no release can be tagged.

## Decisions required

Only the [owner](PROJECT.md#who-decides) decides these.

| Decision | Why it matters | Needed |
| --- | --- | --- |
| Criteria for the promotion of Qwen, and the promotion itself | The coding score is a [lower bound](gitops/platform/models/qwen3-8-27b/README.md#qualification), and its threshold of 0.30 is only a reference. No test result publishes a model. | Before developer access |
| Streaming output that is not counted | A client that streams with `continuous_usage_stats` [pays only for its input](gitops/platform/components/models-as-a-service/README.md#limitations). No setting closes this. | Before developer access |
| A shared budget without a limit on simultaneous requests | One user [can occupy the model](gitops/platform/models/model-publication/README.md#limitations) and stay within the budget | Before developer access |
| **EXT-1** · Uncounted endpoint of the external model | `/v1/responses` [answers without counting tokens](gitops/platform/models/external-models/README.md#limitations) | Before its promotion |
| **MCP-2** · Tools that may change the cluster | The read-write server [offers only reads](gitops/platform/components/openshift-mcp-servers/README.md#limitations) today | With the first remediation scene |
| Saved agents, a Developer Preview | The OpenShift Ops Assistant is configured by hand in each Playground | After its first run |
| Product capabilities under **Review** | Some are visible without a decision, such as the Skill and Data registries. The [architecture](gitops/platform/ARCHITECTURE.md#product-capabilities) lists them. | Visible ones first |
| Default reasoning effort of Qwen | The highest effort [takes about ten times the tokens](gitops/platform/models/qwen3-8-27b/README.md#qualification) | With the optimization |
| Timeout of the AWS load balancer | It [cuts silent connections after 60 seconds](gitops/platform/components/redhat-connectivity-link/README.md#limitations). A change affects the whole cluster. Recommendation: leave it, because clients stream. | When a client cannot stream |
| Read access for the metrics of the pipelines controller | They [do not arrive](gitops/platform/components/openshift-ai/README.md#core) without a further permission | When somebody needs them |
| Another name for the AI Ops demo | The demo and the solution would create an ApplicationSet of the same name | Before its first component |
| Shared enforcement of governance | The local hook cannot authenticate a reviewer, and `main` has no branch protection. Close when an unapproved governance change cannot merge. | Before others contribute |

## Platform

Tasks 005.1–005.5 delivered the Foundation, which the owner [accepted](demos/enterprise-ai-platform/README.md#foundation-acceptance) on 2026-12-25. Tasks 006.1–006.6 delivered Models-as-a-Service with restricted access, and the extensions.

### Component deployment

Follow-up of Task 005. Close each item with live evidence.

- **Three waived checks** — Steps 1–3 of the walkthrough with both users, storage from a workbench, and a direct request to the model by each user. Use the [acceptance session](demos/enterprise-ai-platform/README.md#acceptance-session).
- **Restart** — Validate all components after an overnight stop. Confirm that `default-dsci` and `odh-dashboard-config` keep our settings when the OpenShift AI Operator restarts, and that EvalHub finds MLflow again, which failed in an earlier project.
- **Recovery** — Restore the object storage database once, and one PostgreSQL volume.
- **GPU quota** — Show the [refusal of work beyond it](gitops/platform/cluster-configs/gpu-quotas/README.md#limitations).
- **Registry** — Confirm in the dashboard that Qwen links to its registered version.
- **Gen AI Studio** — Confirm that deleting the last traced Playground [removes the trace collector](gitops/platform/components/openshift-ai/README.md#gen-ai-studio).
- **Pipelines** — `demo-sandbox` [has no pipeline server](gitops/platform/cluster-configs/users-and-projects/README.md#limitations). When a demonstration needs one, create it with approval and let a run store an artifact.
- **JobSet** — Trainer needs it. Confirm that it is available before training is enabled.

### Task 006: Models-as-a-Service

- **Usage dashboards** — Close when a cluster administrator sees all users in the browser and `ai-developer` sees only their own requests. The [records](gitops/platform/components/openshift-ai/README.md#usage-dashboards) are proven through the API.
- **MCP pages** — Open the catalog, the registry and the servers in Gen AI Studio, and use them with Qwen.
- **View before the promotion** — Confirm that `ai-developer` finds no MaaS model under **AI asset endpoints**.
- **Developer access after the promotion** — As `ai-developer`, find Qwen exactly once with its public address, create a Playground in `demo-sandbox`, and see its requests consume the subscription. Red Hat documents that `/v1/responses` is not counted, so check the counters.
- **MAAS-1** — [Our own route rules](gitops/platform/models/qwen3-8-27b/README.md#limitations) open only the counted endpoint. Compare them with the product at every upgrade. Close when MaaS counts every endpoint or can close them itself.
- **Further external models** — GPT-6 Luna needs its own qualification before any promotion. Claude and Nemotron come later.
- **Mandatory tests** — Repeat them on the fresh environment and before the first solution starts.

### RHDP validation

- **Reproduce both Platform profiles** — Deploy the Foundation on a fresh RHDP environment and accept it on its own, with its functional tests and its [walkthrough](demos/enterprise-ai-platform/README.md#foundation-acceptance). Only then continue with Models-as-a-Service and its [walkthrough](demos/models-as-a-service/README.md#profile-acceptance). Follow the [manual steps](deployment/README.md#where-a-person-steps-in) and record every difference. Close when both profiles pass without an undocumented step.
- **Manual steps under observation** — The restarts of the OpenTelemetry Operator and of Gen AI Studio, the temporary route for gateway authentication, and Kueue’s 30 minutes for the first start of a model. The [architecture](gitops/platform/ARCHITECTURE.md#readiness-gates) keeps them manual unless the fresh deployment shows a recurring problem.
- **Lifecycle of the environment** — Verify a stop and restart, and a replacement cluster, with demo logins and retained data. Check whether RHDP also stops and removes our GPU machines before relying on cost savings, and check the regional AWS quota.
- **Bootstrap** — Repeat its [validation](deployment/bootstrap/README.md) after an overnight stop, on a replacement cluster and with the first Operator upgrade.

### Platform ordering

Keep these open until a clean installation and an upgrade have both been tested. The [readiness gates](gitops/platform/ARCHITECTURE.md#readiness-gates) define the order.

- **[Connectivity Link](gitops/platform/components/redhat-connectivity-link/README.md#product-alignment)** — Show that its check completes before Core on a cluster that never had Istio. Confirm that a missing dependency or policy prevents exposure.
- **[Kueue](gitops/platform/components/redhat-build-of-kueue/README.md#product-alignment)** — Decide what to do if an environment lacks cert-manager.
- **Leader Worker Set** — [Deferred](gitops/platform/components/openshift-ai/README.md#core-settings). Decide who owns it before a model needs several nodes.

## Solutions

None is implemented. Each starts only on a complete and validated Platform.

### AI Ops

[AI Ops](gitops/solutions/ai-ops/README.md) owns the OpenShift Lightspeed lifecycle. Installation has not started.

- **OpenShift Ops Assistant** — The prompt and the Playground settings are [prepared](demos/ai-ops/README.md). Run the scene with Qwen and compare each statement with the cluster.
- **Supplied installation** — Confirm that a replacement cluster ordered without Lightspeed arrives without it, and that `deploy.sh` refuses an installation that AI Ops did not create.
- **Product selection** — Propose a version and channel with lifecycle evidence before writing manifests.
- **Model route** — Confirm that Lightspeed works through MaaS with authentication, streaming, tool calls and usage attribution. Close with an attributed request and a denied user.
- **Data path** — Lightspeed sends chats and feedback to Red Hat while cluster telemetry is on. Decide whether synthetic prompts are a sufficient control.
- **MCP-1** — Red Hat asks for an [MCP Gateway](gitops/platform/components/openshift-mcp-servers/README.md#limitations) in front of the servers. Review the exception before a tool may change more or another agent uses them.
- **Planned capabilities** — Agentic troubleshooting and human-approved remediation each need an architecture review.

### Demonstration evidence

Until the demos run, use the synthetic examples for discussion and label estimates as illustrative. The two Platform walkthroughs keep their own acceptance tables.

| Area | Evidence needed to close |
| --- | --- |
| [AI Development Platform](demos/enterprise-development/README.md) | Repeat a fixed workload at comparable quality and concurrency. Report latency, tokens, GPU usage, allocation assumptions, cost and unsuccessful attempts. |
| [Enterprise Data](demos/enterprise-rag/README.md) | Trace citations to the current source, verify denied retrieval and revocation, then compare two settings on the same evaluation set. |
| [Agentic AI](demos/enterprise-agents/README.md) | Verify runtime support, isolation, separate identities, enforced tool denial, human review and revocation with synthetic inputs. |
| [AI Ops](demos/ai-ops/README.md) | Trace the evidence used, a refused write, a human decision, the verified result and its rollback. |
| Shared services | Run RAG independently, add another solution and repeat the original checks. Verify shared Application identities and attributed usage. |

Advanced security evaluation, red teaming, judge models, guardrails and the evaluation of enterprise knowledge are [later solution work](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion).

## Known limitations

Check each one at the next upgrade of its product.

| Limitation | Impact | Closes when |
| --- | --- | --- |
| **OBS-1** · [Support of OpenTelemetry and Tempo](gitops/platform/components/observability-operators/README.md#support) ended on 2026-12-18 | Exception for synthetic data until 2027-01-24. Nobody has asked Red Hat Support yet. | A supported release is out, Red Hat clarifies it, or the owner reviews it before that date |
| **ODF-1** · The storage Operator [approves the builds of its dependencies](gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies) | They get no approval of their own | The first upgrade installed only reviewed builds, or Red Hat documents it |
| [Permission for monitoring resources](gitops/platform/components/openshift-ai/README.md#core) is missing in OpenShift AI | We ship our own Roles | A build brings the permission for all five accounts, and our Roles are removed |
| [Restart of the OpenTelemetry Operator](gitops/platform/components/observability-operators/README.md#operations) after OpenShift AI is installed | One manual step on a new cluster | Red Hat fixes it |
| `default-monitoring` reports `COOVersionCompatible=False` for a supported build, because OpenShift AI counts the copies in every namespace | A warning only | A release counts correctly |
| [Eight requests at a time](gitops/platform/components/redhat-connectivity-link/README.md#limitations) for each pod of the MaaS gateway | Further ones get 500. Enough for this demo. | Red Hat Support explains the limit, or a release changes it |
| Uncounted streaming output, see [decisions](#decisions-required) | Budgets miss the output of such clients | Red Hat answers our report, still to be sent, and such a request counts in full |
| EvalHub [ends a model request after 300 seconds](gitops/platform/components/evalhub/README.md#architecture) | Limits the length of a benchmark answer | A release makes it configurable |
| A model [reports Ready while it still loads](gitops/platform/models/qwen3-8-27b/README.md#limitations) | Our check looks at the pod as well | OpenShift AI reports it correctly |
| OpenShift AI [does not record a llm-d deployment](gitops/platform/components/model-registry/README.md#limitations) in the registry | Labels link the two | It keeps the link itself |

GPU-1, GPU-2, OGX-1 and QWEN-1 are documented with their [components](gitops/platform/README.md#components).

## Future improvements

- **Upgrades** — Replace our checks between stages with [progressive syncs](deployment/README.md#what-the-scripts-add) once they leave Technology Preview.
- **Observability Operators** — Consider one component for each. The owner kept them together on 2026-12-24. A fresh environment is the easiest moment, because no ownership has to move.
- **Database credentials** — The External Secrets Operator could replace their creation. It would be another component.
- **Hybrid infrastructure and provider choice** — Replay the same synthetic task across approved locations or providers through MaaS, and compare data destinations, policy enforcement, quality, latency and cost. Review [ADR 0003](docs/decisions/0003-governed-model-access.md) and get [approval](PROJECT.md#who-decides) before adding a target or data path. Until then, describe portability as a design goal.

### Inference optimization

Compare standard with optimized inference after the qualification, with GuideLLM for the load and MLflow for the results. Change one setting at a time. Keep it only with a measured gain, confirmed compatibility, and approval where the architecture changes.

- **Kernel tuning** — [Switched off](gitops/platform/models/qwen3-8-27b/README.md#limitations), because the model could not start with it. Try it again with a newer vLLM.
- **Candidates** — Prefix caching, an FP8 KV cache, speculative decoding with MTP, the context length, GPU memory utilization, and concurrency with batching.
- **Known risks** — Red Hat’s 3.5 guide does not validate tool calling together with MTP. An earlier project had to align the Mamba cache for prefix caching, and its measurements were single runs.
