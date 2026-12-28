# Backlog

Outstanding work, open decisions and known limitations. Each item names the problem, its impact and what closes it. Details and evidence are in the linked guide. Remove an item once its evidence is recorded there, and keep credentials and cluster details out of this file.

## Current priorities

The owner set this order on 2026-12-26 to finish the Platform. Reuse existing evidence and repeat only what a change made uncertain.

1. **Walk through the dashboard and the Portal together.**
   - Sign in as `ai-developer`, then compare both users in the [Portal](gitops/platform/components/openshift-ai/README.md#after-stage-13): subscriptions, usage and what stays closed.
   - Look at the newly enabled [capabilities](gitops/platform/components/openshift-ai/README.md#capability-maturity-and-defaults), the [usage dashboards](gitops/platform/components/openshift-ai/README.md#usage-dashboards) and the [GPU showback](gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback).
   - Inspect the [MCP servers](gitops/platform/components/openshift-mcp-servers/README.md#verify), their registry and their access limits, and look at the read-only server in Gen AI Studio again for MCP-3.
   - List the visuals that the [walkthrough](demos/models-as-a-service/README.md#profile-acceptance) still misses.
2. **Complete the qualification of Qwen.** The owner approved one GPU worker on 2026-12-28.
   - Deploy the [medium reasoning effort](gitops/platform/models/qwen3-8-27b/README.md#qualification) first. Every run before that measures another candidate.
   - Check that the scheduler starts, that flow control works, and that requests are [classified by priority](gitops/platform/models/model-publication/README.md#operations). The [measurements](gitops/platform/models/qwen3-8-27b/README.md#qualification) are older than flow control.
   - Repeat one benchmark with eight requests and compare it. Repeat **Coding v1**, because its score belongs to the highest reasoning effort.
   - Run the functional tests that waited for Qwen, then try [documents](demos/enterprise-ai-platform/README.md#ground-the-answer-in-a-document) and images in a Playground.
3. **Decide on the promotion.** Needs separate approval. Look at performance, coding, uncounted output, simultaneous requests and the limits of the developer subscription together. The recommendation names the exact configuration that was tested. See [decisions](#decisions-required).
4. **Finish the MaaS walkthrough**, after the promotion. Go through [steps 6–9](demos/models-as-a-service/README.md#step-6--explore-the-approved-model) as `ai-developer`, from finding the model to the revoked key, and capture one visual for each step.
5. **Accept both profiles.** Compare them with their [criteria](gitops/platform/ARCHITECTURE.md#acceptance), and separate what blocks from what is optional or deferred. The next milestone is a deployment on a [fresh environment](#rhdp-validation). Until then no release can be tagged.

Apart from this order, [OBS-1](#known-limitations) needs an answer of Red Hat Support before its exception ends on 2027-01-24.

## Decisions required

Only the [owner](PROJECT.md#who-decides) decides these.

| Decision | Why it matters | Needed |
| --- | --- | --- |
| Criteria for the promotion of Qwen, the budget of the developers, and the promotion itself | The coding score is a [lower bound](gitops/platform/models/qwen3-8-27b/README.md#qualification), and its threshold of 0.30 is only a reference. No test result publishes a model. The [walkthrough](demos/models-as-a-service/README.md#step-8--show-the-subscription-budget-in-action) needs a budget that a few answers can reach. | Before developer access |
| A shared budget without a limit on simultaneous requests | One user [can occupy the model](gitops/platform/models/model-publication/README.md#limitations) and stay within the budget | Before developer access |
| **EXT-1** · Accounting gaps of the external model | Accepted for evaluators only, under the [conditions of ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). `/v1/responses` [answers without counting tokens](gitops/platform/models/external-models/README.md#limitations), and one kind of streaming counts only its input. A restricted key at OpenAI might not close the endpoint, because the gateway translates requests. Verify that. | Before anyone but evaluators gets access |
| Hard limit and restricted key at OpenAI | The token budget [does not limit the bill](gitops/platform/models/external-models/README.md#limit-the-spending-at-openai). The [exception](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) for the external model depends on the limit. Only the owner of the account can set and confirm both. | Now, before the next request |
| Entry of the read-write MCP server in `demo-sandbox` | Developers can [change its address](gitops/platform/components/openshift-mcp-servers/README.md#recovery-and-removal). Deleting it needs approval. | After the deployment of the restriction |
| **MCP-3** · Error of the read-only MCP server in Gen AI Studio | Both servers [keep sessions](gitops/platform/components/openshift-mcp-servers/README.md#further-limitations) since 2026-12-28, and the functional test passes. The browser still has to confirm that the error is gone. | Before the first session of the Ops Assistant |
| **MCP-2** · Selection of write tools | The read-write server [offers only reads](gitops/platform/components/openshift-mcp-servers/README.md#limitations) today | With the first remediation scene |
| **MCP-1** · A model that uses the MCP servers without a gateway | Reviewed with a [recommendation](gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1) to extend the exception under conditions | Before the first session of the Ops Assistant |
| Project for the shared prompt library | Selecting one [lets every dashboard user read it](gitops/platform/components/openshift-ai/README.md#gen-ai-studio). Recommendation: a project of its own, `shared-prompts`, on the MLflow server that we have. | Before the library can be shown |
| [Investigated capabilities](#investigated-capabilities) | The telemetry of EvalHub has to wait for the product. None of the others is recommended now. | With the next change of the Platform |
| Other product capabilities under **Review** | None is approved for implementation. The [architecture](gitops/platform/ARCHITECTURE.md#product-capabilities) lists them. | When a use case needs one |
| Timeout of the AWS load balancer | It [cuts silent connections after 60 seconds](gitops/platform/components/redhat-connectivity-link/README.md#limitations). A change affects the whole cluster. Recommendation: leave it, because clients stream. | When a client cannot stream |
| Read access for the metrics of the pipelines controller | They [do not arrive](gitops/platform/components/openshift-ai/README.md#core) without a further permission | When somebody needs them |
| Another name for the AI Ops demo | The demo and the solution would create an ApplicationSet of the same name | Before its first component |
| Shared enforcement of governance | The local hook cannot authenticate a reviewer, and `main` has no branch protection. Close when an unapproved governance change cannot merge. | Before others contribute |

### Investigated capabilities

Read in the documentation of OpenShift AI 3.6 on 2026-12-26. Nothing was deployed. Once the owner decides about one, its row moves to the [architecture](gitops/platform/ARCHITECTURE.md#product-capabilities). These are recommendations, and the owner decides. *Unconfirmed* means that Red Hat states no maturity.

| Capability | Maturity | Recommendation | Why |
| --- | --- | --- | --- |
| Own subscriptions in the dashboard, `mySubscriptions` | Unconfirmed | Defer | The [MaaS Portal](gitops/platform/components/openshift-ai/README.md#maas-portal) has its own page |
| vLLM without llm-d on MaaS, `vLLMDeploymentOnMaaS` | TP | Exclude for now | Our model uses llm-d and comes from Git |
| MCP Gateway | GA in Connectivity Link, TP in OpenShift AI | Defer | One user and reading tools need none. It [does not replace guardrails](gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1). Reconsider before a write tool or a second consumer. |
| Kubeflow Trainer v2 | [GA](https://access.redhat.com/articles/rhoai-supported-configs-3.x) | Defer | Needs the JobSet Operator, shared storage and GPU time. Start with a scenario of Enterprise Data. |
| Audit log of requests | Unconfirmed | Defer | [Metadata only](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-audit_logging_overview). The usage logs already hold user, model, tokens and result. |
| Autoscaling, also to zero | Unconfirmed with llm-d | Defer | [KEDA](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-llmd_autoscaling_approaches) changes the number of model pods and needs another Operator. It starts no machine. A GPU machine on AWS would start and stop only with a ClusterAutoscaler and a MachineAutoscaler, and we have neither. With both, any request could start a paid machine and wait about 25 minutes. Keep `gpu pause` and its limits. |
| Shared model cache | Unconfirmed | Defer, on the roadmap | A [cache on the machine](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-caching_models_on_local_storage) is lost with it. A shared one needs storage that we do not have. |
| Runtime library | Unconfirmed | Defer | Found in the source only. One runtime is enough. |
| Built-in database service | Unconfirmed | Defer | No documented backup, and no component uses it yet |
| Telemetry of EvalHub | TP | Adopt **once the product can do it**. Not possible today. | [Its setting](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_reference) has no field for a CA, and by the [3.6 source](https://github.com/red-hat-data-services/eval-hub/blob/rhoai-3.6/OTEL.md) nothing else sets one. With TLS, the default, EvalHub then stops at the start. Our collector accepts TLS only, at `data-science-collector-collector-headless`, port 4317. Its network policy, which the product manages, admits model servers only. Without TLS or with another collector would be a workaround. Ask Red Hat, and check again at the next release. |
| Batch inference | TP in the guide, no label in the release notes | Defer | Needs [an Operator, a database and storage](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-batch_inference_overview) without a use case |
| Confidential serving | TP | Defer, on the roadmap | Needs [special processors and attestation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-confidential_model_serving), and nothing is documented for AWS |

## Platform

Tasks 005.1–005.5 delivered the Foundation, which the owner [accepted](demos/enterprise-ai-platform/README.md#foundation-acceptance) on 2026-12-25. Tasks 006.1–006.6 delivered Models-as-a-Service with restricted access, and the extensions.

### Component deployment

Follow-up of Task 005. Close each item with live evidence.

- **Three waived checks** — Steps 1–3 of the walkthrough with both users, storage from a workbench, and a direct request to the model by each user. Use the [acceptance session](demos/enterprise-ai-platform/README.md#acceptance-session).
- **Native checks in the walkthrough** — Verify a [connection](demos/enterprise-ai-platform/README.md#step-2--explore-demo-sandbox) in the dashboard, and look whether the catalog has [safety scores](demos/enterprise-ai-platform/README.md#step-4--follow-one-model-through-ai-hub) for Qwen.
- **OpenShift AI after a restart** — Two controllers of 3.6 keep a failure that the restart caused. The Model Catalog stays at zero until somebody [asks for a retry](deployment/README.md#return-after-a-shutdown), which worked on 2026-12-28. The OGX module keeps reporting an unhealthy Playground server, although it became ready seconds later, because it does not watch these servers. A change to its resource makes it check again, which also worked. `DataScienceCluster` is not ready until both are repaired, which holds up any stage deployed alone. Report both to Red Hat, and check them at the next upgrade.
- **Restart** — Validate all components after an overnight stop. Confirm that `default-dsci` and `odh-dashboard-config` keep our settings when the OpenShift AI Operator restarts, and that EvalHub finds MLflow again, which failed in an earlier project.
- **Recovery** — Restore the object storage database once, and one PostgreSQL volume.
- **GPU quota** — Show the [refusal of work beyond it](gitops/platform/cluster-configs/gpu-quotas/README.md#limitations).
- **Registry** — Confirm in the dashboard that Qwen links to its registered version.
- **Gen AI Studio** — Confirm that deleting the last traced Playground [removes the trace collector](gitops/platform/components/openshift-ai/README.md#gen-ai-studio).
- **Pipelines** — `demo-sandbox` [has no pipeline server](gitops/platform/cluster-configs/users-and-projects/README.md#limitations). When a demonstration needs one, create it with approval and let a run store an artifact.
- **Inline RAG and document attachments** — Show the [scene](demos/enterprise-ai-platform/README.md#ground-the-answer-in-a-document) with a running Qwen and capture it.
- **Images** — Find out with a running Qwen whether our artifact reads an image. Only then add the tag **Vision**.
- **GPU showback** — The [queries](gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback) return real use. Open **Infrastructure → Cluster queue utilization** as `ai-admin`.
- **JobSet** — Trainer needs it. Confirm that it is available before training is enabled.

### Task 006: Models-as-a-Service

- **MaaS Portal** — Live and [checked with both users](gitops/platform/components/openshift-ai/README.md#after-stage-13), except for keys and usage of `ai-developer`. Close when `ai-developer` sees only their own usage, and a key works and can be revoked. That key needs a running Qwen and the promotion.
- **Later for MaaS** — Consumers without an OpenShift account through an external identity provider, several tenants, and AI Grid. Each needs a decision about [trust boundaries](PROJECT.md#who-decides) first.
- **Usage dashboards** — [Work for `ai-admin`](gitops/platform/components/openshift-ai/README.md#usage-dashboards) with all users. Close when `ai-developer` sees only their own requests in the browser.
- **MCP pages** — The catalog and the registry work as `ai-admin`. Use the servers with Qwen once MCP-3 is closed. As `ai-developer`, confirm that no server appears in `demo-sandbox`, and that `private-models` cannot be opened.
- **Inference priority** — Deployed at `d0dfa34`, but not in effect while Qwen is stopped. With a running Qwen, answer the [first two questions](gitops/platform/models/model-publication/README.md#operations): is it configured, and does the scheduler classify requests? Then run the functional tests and repeat one benchmark with eight requests. The order under load stays unproven until the [owner](PROJECT.md#who-decides) approves a demonstration with a temporary lower threshold.
- **Key of another subscription** — Show that the external model refuses it. The [test](gitops/platform/models/external-models/README.md#verify) reports it as pending until Qwen runs.
- **HTTPS for the read-write MCP server** — [Recommended](gitops/platform/components/openshift-mcp-servers/README.md#limitations) before anyone else gets token-bearing access. Two questions about certificates are open.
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
- **MCP-1** — Red Hat asks for an [MCP Gateway](gitops/platform/components/openshift-mcp-servers/README.md#limitations) in front of the servers. The exception names [when to review it](gitops/platform/components/openshift-mcp-servers/README.md#limitations). The first one is the first session of the Ops Assistant with Qwen, so the owner [decides](#decisions-required) before it.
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
| **OBS-1** · [Support of OpenTelemetry and Tempo](gitops/platform/components/observability-operators/README.md#support) ended on 2026-12-18 | Exception for synthetic data until 2027-01-24. Afterwards the checks only warn, as the owner decided on 2026-12-28. The date is a reminder for a person. The owner asked Red Hat Support on 2026-12-28. The answer is open. | A supported release is out, Red Hat clarifies it, or the owner reviews it before that date |
| **ODF-1** · The storage Operator [approves the builds of its dependencies](gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies) | They get no approval of their own | The first upgrade installed only reviewed builds, or Red Hat documents it |
| [Permission for monitoring resources](gitops/platform/components/openshift-ai/README.md#core) is missing in OpenShift AI | We ship our own Roles | A build brings the permission for all five accounts, and our Roles are removed |
| [Restart of the OpenTelemetry Operator](gitops/platform/components/observability-operators/README.md#operations) after OpenShift AI is installed | One manual step on a new cluster | Red Hat fixes it |
| `default-monitoring` reports `COOVersionCompatible=False` for a supported build, because OpenShift AI counts the copies in every namespace | A warning only | A release counts correctly |
| [Eight requests at a time](gitops/platform/components/redhat-connectivity-link/README.md#limitations) for each pod of the MaaS gateway | Further ones get 500. Enough for this demo. | Red Hat Support explains the limit, or a release changes it |
| Uncounted [streaming output](gitops/platform/components/models-as-a-service/README.md#limitations), [accepted by the owner](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) | Budgets miss the output of such clients | Red Hat answers our report, still to be sent, and such a request counts in full |
| EvalHub [ends a model request after 300 seconds](gitops/platform/components/evalhub/README.md#architecture) | Limits the length of a benchmark answer | A release makes it configurable |
| A model [reports Ready while it still loads](gitops/platform/models/qwen3-8-27b/README.md#limitations) | Our check looks at the pod as well | OpenShift AI reports it correctly |
| OpenShift AI [does not record a llm-d deployment](gitops/platform/components/model-registry/README.md#limitations) in the registry | Labels link the two | It keeps the link itself |

GPU-1, GPU-2, OGX-1 and QWEN-1 are documented with their [components](gitops/platform/README.md#components).

## Future improvements

- **Upgrades** — Replace our checks between stages with [progressive syncs](deployment/README.md#what-the-scripts-add) once they leave Technology Preview.
- **Observability Operators** — Consider one component for each. The owner kept them together on 2026-12-24. A fresh environment is the easiest moment, because no ownership has to move.
- **One PostgreSQL base** — MLflow, the model registry and EvalHub each have a `database.yaml` of 86 lines that differs only in names, with a similar Service and network policy. A shared Kustomize base would hold them once, and each component would keep its own instance. The database of MaaS adds TLS. Do this after the fresh deployment, and only if the rendered resources stay identical. Needs owner approval as a refactoring.
- **Fewer stages** — Stage 12 needs only the object storage, the observability Operators and Core, so it could become a part of stage 09. That saves one stop for approval. Decide after the fresh deployment, because a cluster [cannot follow a changed stage](deployment/README.md#another-stage).
- **Database credentials** — The External Secrets Operator could replace their creation. It would be another component.
- **Hybrid infrastructure and provider choice** — Replay the same synthetic task across approved locations or providers through MaaS, and compare data destinations, policy enforcement, quality, latency and cost. Review [ADR 0003](docs/decisions/0003-governed-model-access.md) and get [approval](PROJECT.md#who-decides) before adding a target or data path. Until then, describe portability as a design goal.

### Inference optimization

Compare standard with optimized inference after the qualification, with GuideLLM for the load and MLflow for the results. Change one setting at a time. Keep it only with a measured gain, confirmed compatibility, and approval where the architecture changes.

- **Kernel tuning** — [Switched off](gitops/platform/models/qwen3-8-27b/README.md#limitations), because the model could not start with it. Try it again with a newer vLLM.
- **Candidates** — Prefix caching, an FP8 KV cache, speculative decoding with MTP, the context length, GPU memory utilization, and concurrency with batching.
- **Known risks** — Red Hat’s 3.5 guide does not validate tool calling together with MTP. An earlier project had to align the Mamba cache for prefix caching, and its measurements were single runs.
