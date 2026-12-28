# Backlog

Outstanding work, open decisions and known limitations. Each item names the problem, its impact and what closes it. Details and evidence are in the linked guide. Remove an item once its evidence is recorded there, and keep credentials and cluster details out of this file.

## Current priorities

The owner accepted both profiles on the [fresh environment](demos/models-as-a-service/README.md#fresh-environment) on 2026-12-28. Reuse that evidence and repeat only what a change made uncertain.

1. **Complete Models-as-a-Service.** Stage 14 with the [MCP Gateway](gitops/platform/components/openshift-mcp-servers/README.md#mcp-gateway-for-assistants) runs since 2026-12-28.
   - Measure the [memory](gitops/platform/components/redhat-connectivity-link/README.md#product-alignment) of the Connectivity Link Operator again after a day. The higher limit is live since 2026-12-28.
   - Verify the gateway with Lightspeed and two users of different permissions, and read the log of a pod through it.
   - Find out why MaaS counts [no plain chats of GPT-6 Luna](gitops/platform/models/external-models/README.md#limitations). All three external models run since 2026-12-28.
   - Run steps 10 and 11 of the [walkthrough](demos/models-as-a-service/README.md#step-10--compare-private-and-external-models) and capture their visuals.
2. **Finish what the acceptance left open.**
   - AIME 2025 is [inconclusive](gitops/platform/models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28). Repeat it when EvalHub allows longer answers.
   - Try [documents](demos/enterprise-ai-platform/README.md#ground-the-answer-in-a-document) and images in a Playground.
   - Look at the [GPU showback](gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback) and at the MCP servers in Gen AI Studio, for MCP-3.
3. **Start the [coordinated improvement](#scope-and-order), Task 007**, when the owner starts it.

Apart from this order, [OBS-1](#known-limitations) needs an answer of Red Hat Support before its exception ends on 2027-01-24.

## Decisions required

Only the [owner](PROJECT.md#who-decides) decides these.

| Decision | Why it matters | Needed |
| --- | --- | --- |
| **EXT-1** · Accounting gaps of external models | Accepted for evaluators only, under the [conditions of ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). GPT-6 Luna answers `/v1/responses` [without counting tokens](gitops/platform/models/external-models/README.md#limitations). Since 2026-12-28 its plain chats are missing too. The owner accepted that on the same day for evaluators only, because the hard limit of $5 at OpenAI holds in any case. Add this gap to the table in ADR 0021 with the next protected change. | Before anyone but evaluators gets access |
| Spending limits at the providers | The token budget [does not limit the bill](gitops/platform/models/external-models/README.md#limit-the-spending). The [exception](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) depends on the limit. Only the owner of an account can set and confirm it: the hard limit at OpenAI, the limit of a workspace at Anthropic. For NVIDIA no such setting was found. Its trial ends with its credits. | Before the first request to each provider |
| **MCP-3** · Error of the read-only MCP server in Gen AI Studio | Both servers [keep sessions](gitops/platform/components/openshift-mcp-servers/README.md#further-limitations) since 2026-12-28, and the functional test passes. The browser still has to confirm that the error is gone. | Before the first session of the Ops Assistant |
| **MCP-2** · Selection of write tools | The read-write server [offers only reads](gitops/platform/components/openshift-mcp-servers/README.md#limitations) today | With the first remediation scene |
| **MCP-1** · The two older servers without a gateway | The owner approved the gateway, and only the new server uses it. Decide whether it [replaces both older ones](gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway). Until then the [review](gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1) applies to a session with the older ones. | Once the gateway has proven itself |
| Metrics as a tool for Lightspeed | The toolset is a [Technology Preview](gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway) and is left out | When a question in AI Ops needs it |
| Project for the shared prompt library | Selecting one [lets every dashboard user read it](gitops/platform/components/openshift-ai/README.md#gen-ai-studio). Recommendation: a project of its own, `shared-prompts`, on the MLflow server that we have. | Before the library can be shown |
| [Investigated capabilities](#investigated-capabilities) | The telemetry of EvalHub has to wait for the product. None of the others is recommended now. | With the next change of the Platform |
| Other product capabilities under **Review** | None is approved for implementation. The [architecture](gitops/platform/ARCHITECTURE.md#product-capabilities) lists them. | When a use case needs one |
| Read access for the metrics of the pipelines controller | They [do not arrive](gitops/platform/components/openshift-ai/README.md#core) without a further permission | When somebody needs them |
| Another name for the AI Ops demo | The demo and the solution would create an ApplicationSet of the same name | Before its first component |
| **DEPLOY-1** · One start without approvals on the way | The owner wants a deployment that runs through by itself. Today it needs [approvals on the way](#one-start-without-approvals). The owner set the [scope and order](#scope-and-order) on 2026-12-28 and decides about the proposal after both profiles are accepted. It changes [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md) and the [readiness gates](gitops/platform/ARCHITECTURE.md#readiness-gates). | Before the next redeployment |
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
- **OpenShift AI after a restart** — Two controllers of 3.6 keep a failure that the restart caused. The Model Catalog stays at zero until somebody [asks for a retry](deployment/README.md#return-after-a-shutdown), which worked on 2026-12-28. The OGX module keeps reporting an unhealthy Playground server, although it became ready seconds later, because it does not watch these servers. A change to its resource makes it check again, which also worked. `DataScienceCluster` is not ready until both are repaired, which holds up any stage deployed alone. Both came back on the fresh cluster after an unplanned stop on the same day, and the same two steps repaired them within a minute. Report both to Red Hat, and check them at the next upgrade.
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

- **Later for MaaS** — Consumers without an OpenShift account through an external identity provider, several tenants, and AI Grid. Each needs a decision about [trust boundaries](PROJECT.md#who-decides) first.
- **MCP pages** — Use the servers with Qwen once MCP-3 is closed. As `ai-developer`, confirm that no server appears in `demo-sandbox`, and that `private-models` cannot be opened.
- **Inference priority** — [Configured, and requests are classified](gitops/platform/models/model-publication/README.md#two-kinds-of-priority) since 2026-12-28. The order under load stays unproven until the [owner](PROJECT.md#who-decides) approves a demonstration with a temporary lower threshold.
- **HTTPS for the read-write MCP server** — [Recommended](gitops/platform/components/openshift-mcp-servers/README.md#limitations) before anyone else gets token-bearing access. Two questions about certificates are open.
- **MAAS-1** — [Our own route rules](gitops/platform/models/qwen3-8-27b/README.md#limitations) open only the counted endpoint. Compare them with the product at every upgrade. Close when MaaS counts every endpoint or can close them itself.
- **Further use of external models** — Each needs its own qualification before any promotion.
- **Budgets of assistants** — Measure a real coding assistant, and OpenShift Lightspeed with cluster tools, then confirm or change the [60,000](gitops/platform/models/model-publication/README.md#coding-assistants) and [200,000 tokens a minute](gitops/platform/models/model-publication/README.md#openshift-lightspeed). The first is less than one full context of 65,536.
- **Mandatory tests** — They passed on the [fresh environment](demos/models-as-a-service/README.md#fresh-environment). Repeat them before the first solution starts.

### RHDP validation

- **Manual steps under observation** — Both restarts and the temporary route were needed again on the fresh cluster on 2026-12-28, so they recur. Kueue’s 30 minutes were enough for the first start of the model, which took 19. The steps stay manual until the owner decides about [DEPLOY-1](#one-start-without-approvals).
- **Lifecycle of the environment** — Verify a stop and restart, and a replacement cluster, with demo logins and retained data. Check whether RHDP also stops and removes our GPU machines before relying on cost savings, and check the regional AWS quota.
- **Bootstrap** — Repeat its [validation](deployment/bootstrap/README.md) after an overnight stop, on a replacement cluster and with the first Operator upgrade.

Open from the switch on 2026-12-28:

- The [private copy of the evidence](gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) is complete and stored in a second place.
- The AWS quota for the GPU machine and the end date of the environment are known.
- The GPU of the previous environment is paused, so that only one is billed. This needs approval.

### Improvements before the next redeployment

Found while stages 01–10 were deployed on a fresh cluster on 2026-12-28. Nothing here is implemented. Add what stages 11–13 show, then agree the order in the joint review. The [stage consolidation](#stage-consolidation-after-the-fresh-deployment) is reviewed together with this list.

#### Scope and order

The owner set this scope on 2026-12-28. **It starts only after both profiles are accepted on the fresh environment**, which happened on the same day. The owner moved the [worktrees](#several-agents-at-once) of part 5 ahead. For the rest, the current rules apply until the owner approves the proposal.

> Approve the intent and boundaries once. Delegate execution. Intervene only when a decision falls outside those boundaries or an unexpected material risk arises.

One coordinated improvement, Task 007, covers five parts:

1. **Unattended deployment** — [DEPLOY-1](#one-start-without-approvals) with the findings below. One authorization at the start covers the revision, environment, builds, dependencies, takeovers, storage and GPU cost. Subscriptions stay on manual approval, and ODF-1 stays.
2. **Fewer stages** — The [four milestones and the candidates](#stage-consolidation-after-the-fresh-deployment). Publication of a model stays a separate operation.
3. **Acceptance by kind of release** — A new or materially changed release needs the relevant tests, the walkthroughs, human acceptance, and approval of its models and audiences. A release that was already qualified deploys both profiles without approvals in between. The Foundation tests run before Qwen moves to MaaS, and the MaaS tests after the publication. It stops only at failures, unexpected differences or decisions outside the scope. Tests with service accounts never count as evidence for real users. The direct requests to Qwen as `ai-admin` and `ai-developer` belong to a delivery of the Foundation alone. A run that continues to MaaS does not need them.
4. **Simpler governance** — No approval is requested twice, approved tasks cover the Git operations they name, and run evidence stays out of protected documents. Review [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md), [ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md), the [Platform architecture](gitops/platform/ARCHITECTURE.md), [AGENTS.md](AGENTS.md) and the [deployment guide](deployment/README.md). The owner still decides about architecture, products, upgrades, model promotion and material exceptions.
5. **Several agents at once** — [Ownership and autonomy](#several-agents-at-once). The worktrees came first, as Task 007.1.

**Limits** — Use `deploy.sh`, and prefer removing code. No simulations, regression or deployment frameworks, approval tracking, state database, custom controllers, permanent recovery automation or further governance tools.

**First result** — One proposal for the owner’s approval: what to remove, which stages and manual steps go, the command and its use, the smallest governance changes, and what remains. It may challenge every assumption. Protected documents change only afterwards. Validate the result on the next fresh environment.

**Commands** — The bootstrap stays a command of its own, and each profile can be deployed separately. One command for both profiles is desirable. `apply models-as-a-service` already walks through all stages before it, so check first whether anything has to be added. An interrupted run needs no new mechanism.

**Done when** — Somebody orders an environment, fills in `.env`, runs the bootstrap, starts the deployment of the profiles and returns to a working, validated Platform.

#### One start without approvals

**Goal** — One command deploys both Platform profiles and runs their tests. Nobody approves anything on the way.

**Proposal for DEPLOY-1** — The owner approves a revision once, before the start, preferably as a [release tag](CONTRIBUTING.md#git-workflow). That revision names every build, takeover and model, so starting it approves exactly those. The deployment still stops when it finds something that the revision does not name.

| Today | Proposed | Still stops when |
| --- | --- | --- |
| 11 Operator builds are approved by name, although Git pins each one | `bootstrap` and `apply` approve the pinned build themselves. The Subscriptions stay on manual approval, so no later upgrade installs itself. | An InstallPlan contains a build that Git does not name |
| Two takeovers with `--take-over` | The two resources that the [architecture](gitops/platform/ARCHITECTURE.md#shared-resource-ownership) already names are taken over without the option | Something else owns the resource, or it is a third one |
| Restart of the OpenTelemetry Operator | First try to avoid it: give the Operator its cert-manager permission from Git before it starts. Unproven, and a permission that needs approval. Otherwise one restart by the deployment. | The collector is still refused afterwards |
| Restart of Gen AI Studio | One restart by the deployment in stage 07, if the service started before MLflow or the collector existed. It started at 12:31, the collector at 12:34 and MLflow at 12:55. | The restart fails |
| Temporary route for gateway authentication | The deployment creates it in stage 07 and removes it once the model has its own. The check stays before the first model. | Authentication is not enforced |
| `gpu resume` with zone and cost | One option on the start command accepts the cost and names the zone | AWS has no capacity |
| Comparison with the approved Qwen before stage 11, by hand | A read-only check compares the running images and the hardware with the approved ones in Git | Anything differs |
| A person accepts the Foundation before MaaS starts | The five mandatory tests decide whether MaaS starts. People accept both profiles at the end. The direct requests of real users to the private gateway apply only when the Foundation is delivered alone. | A mandatory test fails or does not run |

**What stays with people** — Publishing a revision or a new version, promoting a new model or audience, and the final acceptance. These happen before or after a deployment, not during it.

**Not recommended** — Automatic approval in the Subscriptions. It would also install later builds that nobody reviewed, so two deployments of one revision could differ. OLM v1 pins a version without an InstallPlan, but its [documented limits](https://docs.redhat.com/en/documentation/openshift_container_platform/4.19/html/extensions/cluster-extensions) for 4.19 exclude Operators with webhooks or dependencies. Check the documentation for 5.0 at the next upgrade.

#### Several agents at once

**Worktrees are in place** since Task 007.1, which the owner approved on 2026-12-28. [CONTRIBUTING.md](CONTRIBUTING.md#work-in-parallel) holds the procedure and [ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md) the decision. The rest of this section is a proposal for Task 007.

> Agents own their outcomes. Architecture defines their boundaries. Within those boundaries, they are expected to exercise independent engineering judgment.

| Agent | Owns |
| --- | --- |
| Architect | Architecture, governance, alignment and independent reviews |
| Platform | `gitops/platform/`, shared infrastructure, the shared part of `deployment/` and both Platform walkthroughs |
| AI Development | `gitops/solutions/ai-appdev/`, `deployment/lib/ai-appdev/` and `demos/enterprise-development/` |
| AI Ops | `gitops/solutions/ai-ops/`, `deployment/lib/ai-ops/` and `demos/ai-ops/` |

Agentic AI and Enterprise Data have no agent yet. Recommendation: they stay with the architect until one is named.

**Shared files** — The Platform agent makes the entries that a solution needs in the [AppProject](deployment/bootstrap/README.md) and in the shared part of `deployment/`, including functional tests. In this file, each agent edits its own section. Protected files change only through the owner’s review.

**Still to decide** — Whether an approved task also covers the Git operations that it names, and whether `main` is fast-forwarded instead of squashed. After a squash, Git refuses the safe deletion of a branch, which is one reason why 24 old local branches are left. Both change [ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md).

**Remaining limit** — Nothing enforces the order of integration and deployment. The agents have to tell each other.

#### Fewer stops and shorter waits

- **Wait long enough** — `apply` waits 10 minutes for each component. Storage needed 13 because its Operator first waits 10 for AWS keys, and the first start of Qwen needed 19. Both runs stopped although nothing was wrong. Wait up to 30 minutes for these two. A real failure still stops at once.
- **Start the GPU earlier** — The machine took 7.5 minutes, and only then could the image of the model be pulled. It can start once stage 04 has created its MachineSets, while stages 05–07 run. This costs the GPU time of those stages.
- **Fewer repeated checks** — Every rerun checks the finished stages again, which took about 3 minutes. Without the stops there is no rerun, so change nothing else first.
- **Deploy a fixed revision** — `main` moved twice during the deployment. Both commits changed only guides and media, but the checks waited until Argo CD had followed. Deploy from the approved tag, or publish nothing until the run ends.

#### Corrections

- **`validate bootstrap` right after the installation** — It reported that the GitOps Subscription differs from Git, and passed about 2 minutes later without a change, once OLM had stopped updating the status. Compare only what Git sets, or wait until it settles.
- **Guide, storage** — [Where a person steps in](deployment/README.md#where-a-person-steps-in) does not mention the stop at the storage in stage 04. Remove the need for it with the longer wait, or add it.
- **Guide, check 8 after stage 10** — The [command](gitops/platform/components/openshift-ai/README.md#after-stage-10) uses a loop variable named `path`. In zsh, the default shell of macOS, that empties the search path and `curl` is not found. Rename the variable.
- **Order of acceptance** — Stages 09 and 10 were deployed before the Foundation was accepted. Nothing in the command prevents that. DEPLOY-1 decides whether it should.
- **Unexplained** — The API was unreadable for a moment during the first bootstrap. The run stopped safely and the next one passed. Change nothing unless it happens again.

### Platform ordering

Keep these open until a clean installation and an upgrade have both been tested. The [readiness gates](gitops/platform/ARCHITECTURE.md#readiness-gates) define the order.

- **[Connectivity Link](gitops/platform/components/redhat-connectivity-link/README.md#product-alignment)** — Show that its check completes before Core on a cluster that never had Istio. Confirm that a missing dependency or policy prevents exposure.
- **[Kueue](gitops/platform/components/redhat-build-of-kueue/README.md#product-alignment)** — Decide what to do if an environment lacks cert-manager.
- **Leader Worker Set** — [Deferred](gitops/platform/components/openshift-ai/README.md#core-settings). Decide who owns it before a model needs several nodes.

## Solutions

None is implemented. Each starts only on a complete and validated Platform.

### AI Development

[AI Development Platform](gitops/solutions/ai-appdev/README.md) has its four stages in Git, with Dev Spaces, GitLab, Kilo Code, OpenShift Pipelines, SonarQube and Developer Hub. [Coolstore](demos/enterprise-development/gitops/coolstore/README.md) is the sample project. Stage `10-workspaces` is live since 2026-12-28 and passes validation. The other stages are not deployed.

**Next** — Deploy `20-coding`, which the owner approved together with the first stage. It needs the running GPU, a sign-in as `ai-developer` and a key of that user for **Coding assistants**. Kilo Code comes with the devfile of a project, and Coolstore is not deployed yet, so the check needs a small temporary project in GitLab. Stop after this stage for the joint review.

**APP-8 is decided.** On 2026-12-28 the owner approved that Argo CD deploys Coolstore from `coolstore/coolstore-gitops` in GitLab, limited by an AppProject. [Coolstore](demos/enterprise-development/gitops/coolstore/README.md#what-argo-cd-may-do-here) describes the limits. The owner also approved that the deployment step applies this one Application, as an exception to ADR 0012.

The Platform’s part is live since 2026-12-28: the [AppProject `coolstore`](deployment/bootstrap/README.md#the-project-of-coolstore) and the account `developer-hub` in Argo CD, which can only read its Applications.

Still to show:

- **Sign-in** — `ai-developer` signs in to GitLab and Dev Spaces, starts a workspace and pushes a branch.
- **Private model only** — Kilo Code offers no other model, and its counted tokens match the answers. It must not send `continuous_usage_stats`.
- **Model address** — Kilo Code trusts the certificate of the MaaS gateway inside the cluster.
- **Pipelines** — GitLab reaches the public address of Pipelines as Code, and the tasks can share one volume.
- **SonarQube** — The first merge request with untested code fails its quality gate.
- **Argo CD and GitLab** — Argo CD can clone through the Service of GitLab, and refuses a kind that the AppProject does not allow.
- **Developer Hub** — Its Kubernetes plugin works with the account of the pod. The Platform has already tested its account in Argo CD.
- **Coding budget** — Measure what Kilo Code uses before anyone changes the limit of 60,000 tokens per minute.

Deferred by the owner on 2026-12-28:

- **Sign-in to SonarQube** — Developers would sign in through GitLab and see the results there. Until then they see the outcome in the merge request and the log of its pipeline. Take it up when a walkthrough needs the web page, or when SonarQube offers a public interface to set it up.

### AI Ops

[AI Ops](gitops/solutions/ai-ops/README.md) owns the OpenShift Lightspeed lifecycle. The first stage is deployed since 2026-12-28. The second one is prepared.

- **OpenShift Ops Assistant** — The prompt and the Playground settings are [prepared](demos/ai-ops/README.md). Run the scene with Qwen and compare each statement with the cluster.
- **Supplied installation** — Confirm that a replacement cluster ordered without Lightspeed arrives without it, and that `deploy.sh` refuses an installation that AI Ops did not create.
- **Decision: limit for long answers** — Qwen can spend all 4,096 tokens on reasoning and leave the [answer empty](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations). Recommendation: raise `maxTokensForResponse` to 8,192, which takes at most about 165 seconds and fits the timeout of 5 minutes. The reasoning of Qwen stays as it is. It costs up to 4,096 more tokens for each call, and Lightspeed restarts once. Whether 8,192 is enough has to be measured with the same question.
- **Qwen for cluster operations** — The [first scenario](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) failed on 2026-12-28 with wrong numbers of pods. The other four need the second stage, except for the usage. It stays open until all five pass and the owner approves this use.
- **Refused user** — Ask Lightspeed once as `ai-developer`. A person signs in for that. This and the limit for long answers are what the [acceptance](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify) of the first stage still needs.
- **Token budget** — 200,000 tokens a minute is an estimate. The [first measurements](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#measured-tokens) have no cluster tools. Measure an investigation before broader access.
- **Cluster tools** — After the owner has accepted the first stage, deploy the stage with the [MCP Gateway](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#cluster-tools-through-the-mcp-gateway) of the Platform, then qualify Qwen with the [order service](demos/ai-ops/gitops/order-service/README.md). Confirm that the inspection of tool results works with Qwen, and that a chart survives the way through the gateway.
- **Autonomous agents** — Deferred by the owner until chat, tools and charts work. The [design](gitops/solutions/ai-ops/README.md#design-for-autonomous-agents) needs an architecture review first.

### AI Development

What the Platform provides for this solution, approved on 2026-12-28.

- **Coding assistants** — The [subscription](gitops/platform/models/model-publication/README.md#coding-assistants) is Active since 2026-12-28. No assistant has used it yet.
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
| [Restart of the OpenTelemetry Operator](gitops/platform/components/observability-operators/README.md#operations) after OpenShift AI is installed | One manual step on a new cluster | Red Hat fixes it |
| `default-monitoring` reports `COOVersionCompatible=False` for a supported build, because OpenShift AI counts the copies in every namespace | A warning only | A release counts correctly |
| [Eight requests at a time](gitops/platform/components/redhat-connectivity-link/README.md#limitations) for each pod of the MaaS gateway | Further ones get 500. Enough for this demo. | Red Hat Support explains the limit, or a release changes it |
| Uncounted [streaming output](gitops/platform/components/models-as-a-service/README.md#limitations), [accepted by the owner](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) | Budgets miss the output of such clients | Red Hat answers our report, still to be sent, and such a request counts in full |
| **MAAS-2** · The product’s [cleanup of API keys fails](gitops/platform/components/models-as-a-service/README.md#limitations) | Old records stay in the database. Expired and revoked keys are refused all the same. | A release calls `maas-api` by its full name, and a run of the job completes |
| **MAAS-4** · [Login of the page Usage](gitops/platform/components/openshift-ai/README.md#login-of-the-page-usage) | Repaired by an approved exception: the step of stage 13 writes the login into a generated data source. Its first run on a fresh cluster is open. | Cluster Observability brings the corrected converter, or OpenShift AI writes `v1alpha2`. Then remove that part of the step. |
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

### Stage consolidation after the fresh deployment

Keep the [current stages](gitops/platform/ARCHITECTURE.md#deployment-stages) for the fresh deployment. After both profiles are accepted, use the actual waits, approvals and failures to decide which stages can safely run together. These four milestones group the existing work for presenters.

| Milestone | Current stages | Walkthrough |
| --- | --- | --- |
| OpenShift AI Platform | 01–06 | [Foundation steps 1–3](demos/enterprise-ai-platform/README.md#step-1--find-the-teams-projects). The early visit at 04 is optional. Storage connections arrive at 06. |
| Private model inference | 07–08 | [Foundation steps 4–7](demos/enterprise-ai-platform/README.md#step-4--follow-one-model-through-ai-hub). Accept private inference before switching gateways. |
| Models-as-a-Service | 09–14 | [MaaS steps 1–9 and 11](demos/models-as-a-service/README.md#step-1--follow-qwen-from-private-inference-to-maas). Show the approved service, Portal, personal usage and governed tools. |
| External models | 15 | [MaaS step 10](demos/models-as-a-service/README.md#step-10--compare-private-and-external-models). Optional, outside profile acceptance. |

- **09 and 12** — First candidate for consolidation. Prepare Loki and its bucket alongside the gateway and database. Keep Operator approvals and confirm the storage credentials are ready before enabling usage logs.
- **03 and 04** — Check whether project access and infrastructure can reconcile independently, and whether waiting for storage would delay the first dashboard visit.
- **10 and 13** — Investigate enabling MaaS, usage and the Portal together. Keep separate if telemetry needs resources created during activation. Aim to account for the first published request.
- **13 and 14** — Stage 14 only adds the MCP servers. It is separate because the accepted cluster stands at 13, and a stage in use [never changes](deployment/README.md#another-stage). Join them for the next fresh environment.
- **11** — Keep publication separate. Verify enforcement before access changes and retain the [approved candidate comparison](deployment/README.md#who-gets-access-at-stage-11).

Keep the two [profile acceptance decisions](gitops/platform/ARCHITECTURE.md#acceptance), prerequisite checks and mandatory tests. No new gates. Before changing overlays, get owner approval and agree how [existing clusters will recognize their stage](deployment/README.md#another-stage).

### Inference optimization

Compare standard with optimized inference after the qualification, with GuideLLM for the load and MLflow for the results. Change one setting at a time. Keep it only with a measured gain, confirmed compatibility, and approval where the architecture changes.

- **Kernel tuning** — [Switched off](gitops/platform/models/qwen3-8-27b/README.md#limitations), because the model could not start with it. Try it again with a newer vLLM.
- **Candidates** — Prefix caching, an FP8 KV cache, speculative decoding with MTP, the context length, GPU memory utilization, and concurrency with batching.
- **Known risks** — Red Hat’s 3.5 guide does not validate tool calling together with MTP. An earlier project had to align the Mamba cache for prefix caching, and its measurements were single runs.
