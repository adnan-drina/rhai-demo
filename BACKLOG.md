# Backlog

Outstanding work, open decisions and known limitations. Each item names the problem, its impact and what closes it. Details and evidence are in the linked guide. Remove an item once its evidence is recorded there, and keep credentials and cluster details out of this file.

## Current priorities

The owner accepted both profiles on the [fresh environment](demos/models-as-a-service/README.md#fresh-environment) on 2026-12-28. Reuse that evidence and repeat only what a change made uncertain.

1. **Complete Models-as-a-Service.** The [MCP Gateway](gitops/platform/components/openshift-mcp-servers/README.md#mcp-gateway-for-assistants) runs since 2026-12-28.
   - Compare two users of different permissions over the [direct access for Lightspeed](gitops/platform/components/openshift-mcp-servers/README.md#direct-access-for-openshift-lightspeed).
   - Find out why the token budget misses [most chats of GPT-6 Luna](gitops/platform/models/external-models/README.md#limitations), although the usage log has them all. The next step needs a few paid requests, or an answer of Red Hat.
   - Run step 10 of the [walkthrough](demos/models-as-a-service/README.md#step-10--compare-private-and-external-models) with a request to an external model and capture it.
2. **Finish what the acceptance left open.**
   - AIME 2025 is [inconclusive](gitops/platform/models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28). Repeat it when EvalHub allows longer answers.
   - Try [documents](demos/enterprise-ai-platform/README.md#ground-the-answer-in-a-document) and images in a Playground.
   - Look at the [GPU showback](gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback).
3. **Implement [Task 007](#task-007-unattended-deployment-and-fewer-stages)**, the unattended deployment with fewer stages. The owner approved it on 2026-12-28.

Apart from this order, [OBS-1](#known-limitations) needs an answer of Red Hat Support before its exception ends on 2027-01-24.

## Decisions required

Only the [owner](PROJECT.md#who-decides) decides these.

| Decision | Why it matters | Needed |
| --- | --- | --- |
| **EXT-1** · Accounting gaps of external models | Accepted for evaluators only, under the [conditions of ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). GPT-6 Luna answers `/v1/responses` [without counting tokens](gitops/platform/models/external-models/README.md#limitations). Since 2026-12-28 the token budget also misses most of its chats, while the usage dashboards show them. The owner accepted the gap for plain chats on the same day for evaluators only, because the hard limit of $5 at OpenAI holds in any case. | Before anyone but evaluators gets access |
| Qwen3.8 27B FP8 after the comparison | The optional [stages for a candidate](deployment/README.md#compare-a-candidate) are temporary. Decide whether FP8 replaces NVFP4, stays paused, or is removed with its worker, queue and registry entry. | With the evaluation report |
| Spending limits at the providers | The token budget [does not limit the bill](gitops/platform/models/external-models/README.md#limit-the-spending). The [exception](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) depends on the limit. Only the owner of an account can set and confirm it: the hard limit at OpenAI, the limit of a workspace at Anthropic. For NVIDIA no such setting was found. Its trial ends with its credits. | Before the first request to each provider |
| **MCP-2** · One tool that writes | Prepared for the corrections of AI Ops, with its [limits](gitops/platform/components/openshift-mcp-servers/README.md#further-limitations). Publication, deployment and the removal of the old registry entry are open. | Before its deployment |
| **MCP-1** · The two older servers without a gateway | The owner approved the gateway, and only the new server uses it. Decide whether it [replaces both older ones](gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway). Until then the [review](gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1) applies to a session with the older ones. | Once the gateway has proven itself |
| **MCP-4** · Lightspeed bypasses the MCP Gateway | Approved on 2026-12-29 [with limits](gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway), because the gateway [drops the metadata of charts](https://github.com/Kuadrant/mcp-gateway/issues/1765). Decide whether Lightspeed goes back. | When a supported release of the gateway keeps the metadata, and at every upgrade |
| Project for the shared prompt library | Selecting one [lets every dashboard user read it](gitops/platform/components/openshift-ai/README.md#gen-ai-studio). Recommendation: a project of its own, `shared-prompts`, on the MLflow server that we have. | Before the library can be shown |
| [Investigated capabilities](#investigated-capabilities) | The telemetry of EvalHub has to wait for the product. None of the others is recommended now. | With the next change of the Platform |
| Other product capabilities under **Review** | None is approved for implementation. The [architecture](gitops/platform/ARCHITECTURE.md#product-capabilities) lists them. | When a use case needs one |
| Read access for the metrics of the pipelines controller | They [do not arrive](gitops/platform/components/openshift-ai/README.md#core) without a further permission | When somebody needs them |
| Another name for the AI Ops demo | The demo and the solution would create an ApplicationSet of the same name | Before its first component |
| **DEPLOY-1** · One start without approvals on the way | The owner wants a deployment that runs through by itself. Until now it needed [approvals on the way](#one-start-without-approvals). The owner approved the [proposal](#task-007-unattended-deployment-and-fewer-stages) on 2026-12-28, and it is implemented. Close with a complete run on a fresh environment. It changes [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md) and the [readiness gates](gitops/platform/ARCHITECTURE.md#readiness-gates). | Before the next redeployment |
| Shared enforcement of governance | The local hook cannot authenticate a reviewer, and `main` has no branch protection. Close when an unapproved governance change cannot merge. | Before others contribute |

### Investigated capabilities

Read in the documentation of OpenShift AI 3.6 on 2026-12-26. Nothing was deployed. Once the owner decides about one, its row moves to the [architecture](gitops/platform/ARCHITECTURE.md#product-capabilities). These are recommendations, and the owner decides. *Unconfirmed* means that Red Hat states no maturity.

| Capability | Maturity | Recommendation | Why |
| --- | --- | --- | --- |
| Own subscriptions in the dashboard, `mySubscriptions` | Unconfirmed | Defer | The [MaaS Portal](gitops/platform/components/openshift-ai/README.md#maas-portal) has its own page |
| vLLM without llm-d on MaaS, `vLLMDeploymentOnMaaS` | TP | Exclude for now | Our model uses llm-d and comes from Git |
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

Tasks 005.1–005.5 delivered the Foundation, which the owner [accepted](demos/enterprise-ai-platform/README.md#foundation-acceptance) on 2026-12-25, and again without waivers on a [fresh environment](demos/enterprise-ai-platform/README.md#fresh-environment) on 2026-12-28. Tasks 006.1–006.6 delivered Models-as-a-Service, which the owner accepted there on the same day.

### Component deployment

Follow-up of Task 005. Close each item with live evidence.

- **Native checks in the walkthrough** — Verify a [connection](demos/enterprise-ai-platform/README.md#step-2--explore-demo-sandbox) in the dashboard, and look whether the catalog has [safety scores](demos/enterprise-ai-platform/README.md#step-4--follow-one-model-through-ai-hub) for Qwen.
- **OpenShift AI after a restart** — Two controllers of 3.6 keep a failure that the restart caused. The Model Catalog stays at zero until somebody [asks for a retry](deployment/README.md#return-after-a-shutdown), which worked on 2026-12-28. The OGX module keeps reporting an unhealthy Playground server, although it became ready seconds later, because it does not watch these servers. A change to its resource makes it check again, which also worked. `DataScienceCluster` is not ready until both are repaired, which holds up any stage deployed alone. Both came back on the fresh cluster after an unplanned stop on the same day and after the overnight stop to 2026-12-29. The same two steps repaired them within a minute each time. Report both to Red Hat, and check them at the next upgrade.
- **Restart** — After the overnight stop to 2026-12-29 every component without a GPU came back, apart from the two controllers above. `default-dsci`, `odh-dashboard-config` and the timeout of the load balancer kept our settings. Still open: a run of EvalHub that writes to MLflow.
- **Recovery** — Restore the object storage database once, and one PostgreSQL volume.
- **GPU quota** — Optional: show the [refusal of work beyond it](gitops/platform/cluster-configs/gpu-quotas/README.md#verify). No gate needs it.
- **Deployment of both profiles in one run** — See on the next one that it repeats only the affected tests of the Foundation, and that a rerun repeats all.
- **Registry** — Confirm in the dashboard that Qwen links to its registered version.
- **Gen AI Studio** — Confirm that deleting the last traced Playground [removes the trace collector](gitops/platform/components/openshift-ai/README.md#gen-ai-studio).
- **Pipelines** — `demo-sandbox` [has no pipeline server](gitops/platform/cluster-configs/users-and-projects/README.md#limitations). When a demonstration needs one, create it with approval and let a run store an artifact.
- **Inline RAG and document attachments** — Show the [scene](demos/enterprise-ai-platform/README.md#ground-the-answer-in-a-document) with a running Qwen and capture it.
- **Images** — Find out with a running Qwen whether our artifact reads an image. Only then add the tag **Vision**.
- **GPU showback** — The [queries](gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback) return real use. Open **Infrastructure → Cluster queue utilization** as `ai-admin`.
- **JobSet** — Trainer needs it. Confirm that it is available before training is enabled.

### Task 006: Models-as-a-Service

- **Later for MaaS** — Consumers without an OpenShift account through an external identity provider, several tenants, and AI Grid. Each needs a decision about [trust boundaries](PROJECT.md#who-decides) first.
- **Inference priority** — [Configured, and requests are classified](gitops/platform/models/model-publication/README.md#two-kinds-of-priority) since 2026-12-28. The order under load stays unproven until the [owner](PROJECT.md#who-decides) approves a demonstration with a temporary lower threshold.
- **HTTPS behind the MCP Gateway** — The token of the caller crosses the last stretch to each server over [HTTP](gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway). The MCP Lifecycle Operator offers no TLS for that route yet.
- **MAAS-1** — [Our own route rules](gitops/platform/models/qwen3-8-27b/README.md#limitations) open only the counted endpoint. Compare them with the product at every upgrade. Close when MaaS counts every endpoint or can close them itself.
- **Further use of external models** — Each needs its own qualification before any promotion.
- **Budgets of assistants** — Repeat one code change with the [200,000 tokens a minute](gitops/platform/models/model-publication/README.md#coding-assistants) for coding assistants, without a refusal. Measure OpenShift Lightspeed with cluster tools, then confirm or change [its budget](gitops/platform/models/model-publication/README.md#openshift-lightspeed) of the same size.
- **Mandatory tests** — They passed on the [fresh environment](demos/models-as-a-service/README.md#fresh-environment). Repeat them before the first solution starts.

### RHDP validation

- **Former manual steps** — Both restarts and the temporary route were needed again on the fresh cluster on 2026-12-28. The [unattended deployment](#one-start-without-approvals) does them itself. On the next fresh environment, show that each of them happens once and only where it is needed. Kueue’s 30 minutes were enough for the first start of the model, which took 19.
- **Lifecycle of the environment** — Verify a stop and restart, and a replacement cluster, with demo logins and retained data. Check whether RHDP also stops and removes our GPU machines before relying on cost savings, and check the regional AWS quota.
- **Bootstrap** — Repeat its [validation](deployment/bootstrap/README.md) after an overnight stop, on a replacement cluster and with the first Operator upgrade.

Open from the switch on 2026-12-28:

- The [private copy of the evidence](gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) is complete and stored in a second place.
- The AWS quota for the GPU machine and the end date of the environment are known.
- The GPU of the previous environment is paused, so that only one is billed. This needs approval.

### Task 007: Unattended deployment and fewer stages

**Approved by the owner on 2026-12-28, with all [five decisions](#decisions-of-the-owner).** It replaces the earlier lists of findings, candidates and options. The unattended start is integrated since 2026-12-29, and the 11 stages build on it. Neither has run from start to finish yet, which needs a fresh environment.

> Approve the intent and boundaries once. Delegate execution. Intervene only when a decision falls outside those boundaries or an unexpected material risk arises.

**Goal** — Somebody orders an environment, fills in `.env`, runs the bootstrap, starts one command and returns to a working, tested Platform.

**Already done** — [Worktrees](CONTRIBUTING.md#work-in-parallel) for several agents, the retirement of the version catalog, and simpler checks, rendering and command guard. The solution agents reduced their own scripts.

#### One start without approvals

The owner approves a published revision, preferably a [release tag](CONTRIBUTING.md#demo-releases). That revision names every Operator build, takeover, model and audience. Whoever starts it needs no further approval.

```bash
./deployment/deploy.sh apply models-as-a-service --gpu <zone>
```

New is `--gpu`, which accepts the cost of one GPU worker in that zone. The guide adds `--test`, so the run also ends with the tests of the second profile. Without it, the command stops after the Foundation is deployed, with the model paused. `apply openshift-ai-foundation` still deploys that profile alone. The bootstrap stays a command of its own.

| Today a person | Proposed |
| --- | --- |
| Approves 11 Operator builds by name | The deployment approves a build if Git pins exactly this one. Subscriptions stay on manual approval, so no later upgrade installs itself. The exception for OpenShift Data Foundation stays. |
| Allows three takeovers with `--take-over` | The three that the [architecture](gitops/platform/ARCHITECTURE.md#shared-resource-ownership) names need no option. Any other still stops. |
| Starts the GPU before the model | `--gpu` starts it at the end of stage 01, after the object storage and before the GPU Operator. The machine took 7.5 minutes on 2026-12-28, and the stage waits for its node, so a refusal by AWS shows early. |
| Creates and deletes a temporary route, to prove that the gateway enforces authentication | The step of the inference gateway creates it, and the step of the first model removes it. The check stays in between. |
| Restarts the OpenTelemetry Operator and Gen AI Studio | One restart of each during the installation, and only if the symptom is there. Both were needed on both clusters. Validation never restarts anything. |
| Reruns the command after the storage and after the first start of the model | Each component may take 30 minutes instead of 10. These two took 13 and 19. A failure still stops at once. |
| Compares pinned builds with the catalogs | The preflight does it, before the first write |
| Compares the running Qwen with the approved one before MaaS | Nothing. The approved revision fixes the model by digest, the serving images through the pinned build of OpenShift AI, and the machine type. A changed revision needs the [model lifecycle](gitops/platform/models/README.md#model-lifecycle) before it is approved. |
| Accepts the Foundation before MaaS starts | The five mandatory tests decide. A failed or missing test stops the command. |

**It still stops at** — a build, takeover or owner that Git does not name, a failed check or test, missing GPU capacity at AWS, and an unknown stage of the cluster.

**What stays with people** — `.env`, the start, the walkthrough and acceptance of both profiles at the end, and every new version, model or audience before a revision is approved. An environment that repeats an accepted release needs no new model qualification. Tests with service accounts never count as evidence for real users.

#### Eleven stages instead of fifteen

A stage is needed only where something must exist before the next part can start, or where one component needs a second configuration. Every arrow of the [dependency graph](gitops/platform/ARCHITECTURE.md#dependency-graph) still holds.

| New stage | Joins the former | Milestone |
| --- | --- | --- |
| 01 · Operators and infrastructure | 01 and 04. None of it needs more than the bootstrap, so the slow storage starts first. | OpenShift AI Platform |
| 02 · OpenShift AI | 02, 05 and the project tools of 03 | |
| 03 · Projects and data services | Access of 03 with the sandbox buckets of 06, observability, MLflow | |
| 04 · Platform services | GPU quotas and model registry of 06, EvalHub and Gen AI Studio of 07 | |
| 05 · Private inference | The inference services of 07, with the proof of authentication | Private model |
| 06 · `openshift-ai-foundation` | 08, the first private model | |
| 07 · MaaS infrastructure | 09 and 12, so Loki and its bucket are ready early | Models-as-a-Service |
| 08 · MaaS enablement | 10 | |
| 09 · MaaS services | 13 and 14: usage, the Portal and the MCP servers | |
| 10 · `models-as-a-service` | 11, the publication of Qwen. It comes last, so the first published request is already counted, and a new candidate stops before it. | |
| 11 · External models | 15, optional | External models |

- **Existing clusters need no change** — Stages 06, 10 and 11 select the same components and paths as the former 08, 14 and 15. A cluster that stands there is recognized under the new name. One that stands between them must finish first.
- **Unproven** — Three things have to show themselves on the next fresh environment: Core that starts directly with the project tools, Access that starts with its buckets, and usage logs that are turned on before the first model is published.
- **The way back** is the former stages in the history of Git.

#### Smaller changes to the rules

| Document | Change |
| --- | --- |
| [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md) | Starting an approved revision approves its pinned builds, its three takeovers and, with `--gpu`, one GPU worker. Between the Platform profiles the mandatory tests decide instead of a person. |
| [ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md), [AGENTS.md](AGENTS.md) | An approved task covers the Git operations that it names. If it names the merge and the push, nobody asks again. A branch with clean commits may be fast-forwarded, so Git can delete it safely afterwards. |
| [PROJECT.md](PROJECT.md#who-decides), [CONTRIBUTING.md](CONTRIBUTING.md#git-workflow) | The same rule for merge and push, where they repeat it |
| [Platform architecture](gitops/platform/ARCHITECTURE.md) | The new stages, gates 4–6, and the end of the manual steps that the deployment takes over |
| [Deployment guide](deployment/README.md), component guides | Stage numbers, and about a dozen manual steps less |

The owner still decides about architecture, products, upgrades, models, audiences, cost and exceptions, and still accepts every change to protected files. Agentic AI and Enterprise Data stay with the architect until an agent is named.

**Ownership** — Each agent owns its solution, its demo and its folder in `deployment/lib/`. The Platform agent owns the rest of `deployment/`, and makes the entries there and in the [AppProject](deployment/bootstrap/README.md) that a solution needs. In this file, each agent edits its own section. One integration or deployment runs at a time, and the agents tell each other.

#### What goes and what stays

- **Goes** — `--approve-install-plan`, `--take-over`, the code that waits for a person, four stages, and the manual comparisons of builds, images and hardware.
- **Stays** — The check of each component during the deployment, because an interrupted run continues there. One validation with the tests at the end of each profile. The guard, single ownership, `--only`, `--revision`, and validation on demand.
- **Not proposed** — Automatic approval in the Subscriptions, because it also installs builds that nobody reviewed. No new framework, state store, controller or approval tracking.

**Order of work** — One change for the unattended start, one for the stages, each with its documents. Then a deployment on the next fresh environment, which nobody touches between the start and the acceptance.

#### Decisions of the owner

All approved on 2026-12-28:

1. **Approval by revision** — Starting an approved revision covers the builds and takeovers that Git names and, with `--gpu`, the cost of one GPU worker.
2. **Automatic steps** — The deployment does the two restarts and the temporary route itself. This is an exception from the rule against automated recovery, limited to the installation. Each restart happens at most once and only if the known symptom is there.
3. **Tests between the profiles** — They replace the acceptance of the Foundation by a person in the middle of a run. A person still accepts both profiles at the end.
4. **Stages** — Eleven instead of fifteen, as above, in a change of their own after the unattended start.
5. **Git** — An approved task covers the merge and the push that it names, and a fast-forward is allowed. Release tags, force pushes and the acceptance of the baseline stay as they are.

#### Small corrections in the same work

- **`validate bootstrap` right after the installation** — It reported a difference that was gone two minutes later, when OLM had stopped updating the status. The bootstrap now gives such a difference three minutes. `validate bootstrap` on demand stays as strict as before.
- **`main` during a deployment** — Publish nothing until the run ends, or deploy a tag. Two commits with guides only made the checks wait on 2026-12-28.

### Platform ordering

Keep these open until a clean installation and an upgrade have both been tested. The [readiness gates](gitops/platform/ARCHITECTURE.md#readiness-gates) define the order.

- **[Connectivity Link](gitops/platform/components/redhat-connectivity-link/README.md#product-alignment)** — Show that its check completes before Core on a cluster that never had Istio. Confirm that a missing dependency or policy prevents exposure.
- **[Kueue](gitops/platform/components/redhat-build-of-kueue/README.md#product-alignment)** — Decide what to do if an environment lacks cert-manager.
- **Leader Worker Set** — [Deferred](gitops/platform/components/openshift-ai/README.md#core-settings). Decide who owns it before a model needs several nodes.

## Solutions

None is implemented. Each starts only on a complete and validated Platform.

### AI Development

[AI Development Platform](gitops/solutions/ai-appdev/README.md) has its four stages in Git, with Dev Spaces, GitLab, Kilo Code, OpenShift Pipelines, SonarQube and Developer Hub. [Coolstore](demos/enterprise-development/gitops/coolstore/README.md) is the sample project. All stages of both are live since 2026-12-29 and pass validation. The owner accepted `10-workspaces` and `20-coding` that day.

**Next** — The [walkthrough](demos/enterprise-development/README.md) ran once on 2026-12-29. The owner decides on the acceptance of the remaining stages. The picture of step 3 is missing, because Kilo Code loads only in Chrome itself.

**For the owner to decide** — The editor opens a chat panel of its own beside Kilo Code, which can confuse an audience. A setting of the editor could switch it off. Not tried yet.

**APP-8 is decided.** On 2026-12-28 the owner approved that Argo CD deploys Coolstore from `coolstore/coolstore-gitops` in GitLab, limited by an AppProject. [Coolstore](demos/enterprise-development/gitops/coolstore/README.md#what-argo-cd-may-do-here) describes the limits. The owner also approved that the deployment step applies this one Application, as an exception to ADR 0012.

The Platform’s part is live since 2026-12-28: the [AppProject `coolstore`](deployment/bootstrap/README.md#the-project-of-coolstore) and the account `developer-hub` in Argo CD, which can only read its Applications.

Still to show:

- **Usage records** — Kilo Code must not send `continuous_usage_stats`.
- **Argo CD and GitLab** — Argo CD refuses a kind that the AppProject does not allow.
- **Developer Hub** — It refuses an account that is not in its catalog.
- **Coolstore** — GitLab refuses a direct push of `ai-developer` to `main`, and a merge request that edits `.tekton/` runs the old definition.
- **Restricted models** — A developer cannot use a model outside the own subscriptions from a workspace.

Taken out of the walkthrough when it moved from the order service to Coolstore:

- **Serving configurations and cost** — Compare two configurations with the same coding tasks, and calculate the GPU cost of an accepted change. This needs several comparable tasks, authorized evaluators and a price.

Deferred by the owner on 2026-12-28:

- **Sign-in to SonarQube** — Developers would sign in through GitLab and see the results there. Until then they see the outcome in the merge request and the log of its pipeline. Take it up when a walkthrough needs the web page, or when SonarQube offers a public interface to set it up.

### AI Ops

[AI Ops](gitops/solutions/ai-ops/README.md) owns the OpenShift Lightspeed lifecycle. All three stages are deployed. The owner accepted them on 2026-12-29, and the final review of the architect kept them accepted. What follows stays open and needs no further stage.

- **Smaller permission for the correction** — The [Role](demos/ai-ops/gitops/order-service/README.md#operations) is prepared. Close after its deployment, the removal of the old RoleBinding and the [affected checks](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify).
- **Who may call the changing tool** — The gateway [admits more than `rhods-admins`](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#corrections-with-approval), and an administrator can call the tool [without the approval](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations). Neither gives anybody a new permission. The Platform prepares a rule for the first, and the owner decides about it and about the wording of [ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md).
- **Supplied installation** — Confirm that a replacement cluster ordered without Lightspeed arrives without it, and that `deploy.sh` refuses an installation that AI Ops did not create.
- **Limit for long answers** — [14,336 tokens](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) since 2026-12-29. The long question arrived complete twice. No answer has used the whole limit yet, so a cut at 5 minutes stays possible. If one appears, lower the value.
- **Qwen for cluster operations** — The [first scenario](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) failed on 2026-12-28 with wrong numbers of pods. It failed again in the independent rehearsal on 2026-12-29, where Qwen also denied tool calls that it had made. The other four passed. On 2026-12-29 the owner allowed `ai-admin` and `ai-developer` to use it in the demonstration of AI Ops only. General use stays open until all five pass and the owner approves it.
- **Token budget** — 200,000 tokens a minute is an estimate. The [first measurements](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#measured-tokens) cover one easy fault and one person, with about 49,000 tokens in the highest minute. Measure several people before broader access.
- **Cluster tools** — A chart through the gateway is the condition that ends MCP-4. The Secret `mcp-virtual-server` of the way through the gateway is unused. Remove it after approval, unless Lightspeed goes back soon.
- **Charts** — They work since 2026-12-29, and [one of five showed twice the real memory](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations). The owner accepted them on that day. The more precise question of the [walkthrough](demos/ai-ops/README.md#step-3--create-a-chart) gave the right query in three of three runs. A person still checks the query of each chart.
- **Corrections with approval** — The owner chose the [design](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#corrections-with-approval) on 2026-12-29. It is deployed since that day, its [checks passed](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify), and the owner accepted it. Qwen [asked for more than the correction](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) in both runs, so a person reads each request.
- **Autonomous agents** — Deferred by the owner. The [design](gitops/solutions/ai-ops/README.md#design-for-autonomous-agents) needs an architecture review first.

### AI Development

What the Platform provides for this solution, approved on 2026-12-28.

- **Coding assistants** — The [subscription](gitops/platform/models/model-publication/README.md#coding-assistants) is Active since 2026-12-28, and Kilo Code uses it since 2026-12-29.
- **Keycloak client for GitLab** — The shared function `keycloak_client` in [identity.sh](deployment/lib/platform/identity.sh) is written, and the step of GitLab calls it. It created the client on 2026-12-28, and GitLab opens the sign-in page of Keycloak with it. A complete sign-in is not verified.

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
| [Restart of the OpenTelemetry Operator](gitops/platform/components/observability-operators/README.md#operations) after OpenShift AI is installed | One restart during the installation | Red Hat fixes it |
| `default-monitoring` reports `COOVersionCompatible=False` for a supported build, because OpenShift AI counts the copies in every namespace | A warning only | A release counts correctly |
| [Eight requests at a time](gitops/platform/components/redhat-connectivity-link/README.md#limitations) for each pod of the MaaS gateway | Further ones get 500. Enough for this demo. | Red Hat Support explains the limit, or a release changes it |
| Uncounted [streaming output](gitops/platform/components/models-as-a-service/README.md#limitations), [accepted by the owner](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) | Budgets miss the output of such clients | Red Hat answers our report, still to be sent, and such a request counts in full |
| **MAAS-2** · The product’s [cleanup of API keys fails](gitops/platform/components/models-as-a-service/README.md#limitations) | Old records stay in the database. Expired and revoked keys are refused all the same. | A release calls `maas-api` by its full name, and a run of the job completes |
| **MAAS-4** · [Login of the page Usage](gitops/platform/components/openshift-ai/README.md#login-of-the-page-usage) | Repaired by an approved exception: the step of stage 09 writes the login into a generated data source. Its first run on a fresh cluster is open. | Cluster Observability brings the corrected converter, or OpenShift AI writes `v1alpha2`. Then remove that part of the step. |
| **OBS-2** · GPU utilization on **LLM Utilization** | The panel shows `Bad Request`. Its request carries no project, and the metrics proxy refuses that. It probably leaves before the list of projects is loaded, because the later requests carry one. The metric exists for Qwen, and the [NVIDIA dashboard](gitops/platform/components/gpu-operator-certified/README.md#operations) of the OpenShift console shows GPU utilization. | A release sends the project with this panel |
| **MAAS-3** · [No metrics from `maas-api` itself](gitops/platform/components/models-as-a-service/README.md#limitations) | No rate, errors or duration of that API. Token accounting works. The owner accepted the gap on 2026-12-28. | A release brings a monitor that the collectors accept |
| **GITLAB-1** · GitLab calls its [installation through OLM](gitops/solutions/ai-appdev/components/gitlab/README.md#product-alignment) experimental | No vendor support for our GitLab. Exception for the demonstration, approved on 2026-12-28. | GitLab supports OLM, or an upgrade fails |
| EvalHub [ends a model request after 300 seconds](gitops/platform/components/evalhub/README.md#limitations) | Limits the length of a benchmark answer | The Operator passes on the timeout that the EvalHub server already reads |
| A model [reports Ready while it still loads](gitops/platform/models/qwen3-8-27b/README.md#limitations) | Our check looks at the pod as well | OpenShift AI reports it correctly |
| OpenShift AI [does not record a llm-d deployment](gitops/platform/components/model-registry/README.md#limitations) in the registry | Labels link the two | It keeps the link itself |

GPU-1, GPU-2, OGX-1 and QWEN-1 are documented with their [components](gitops/platform/README.md#components).

## Future improvements

- **Upgrades** — Replace our checks between stages with [progressive syncs](deployment/README.md#what-the-scripts-add) once they leave Technology Preview.
- **Observability Operators** — Consider one component for each. The owner kept them together on 2026-12-24. A fresh environment is the easiest moment, because no ownership has to move.
- **One PostgreSQL base** — MLflow, the model registry and EvalHub each have a `database.yaml` of 86 lines that differs only in names, with a similar Service and network policy. A shared Kustomize base would hold them once, and each component would keep its own instance. The database of MaaS adds TLS. Do this after the fresh deployment, and only if the rendered resources stay identical. Needs owner approval as a refactoring.
- **Database credentials** — The External Secrets Operator could replace their creation. It would be another component.
- **Hybrid infrastructure and provider choice** — Replay the same synthetic task across approved locations or providers through MaaS, and compare data destinations, policy enforcement, quality, latency and cost. Review [ADR 0003](docs/decisions/0003-governed-model-access.md) and get [approval](PROJECT.md#who-decides) before adding a target or data path. Until then, describe portability as a design goal.

### Inference optimization

Compare standard with optimized inference after the qualification, with GuideLLM for the load and MLflow for the results. Change one setting at a time. Keep it only with a measured gain, confirmed compatibility, and approval where the architecture changes.

- **Kernel tuning** — [Switched off](gitops/platform/models/qwen3-8-27b/README.md#limitations), because the model could not start with it. Try it again with a newer vLLM.
- **Candidates** — Prefix caching, an FP8 KV cache, speculative decoding with MTP, the context length, GPU memory utilization, and concurrency with batching.
- **Known risks** — Red Hat’s 3.5 guide does not validate tool calling together with MTP. An earlier project had to align the Mamba cache for prefix caching, and its measurements were single runs.
