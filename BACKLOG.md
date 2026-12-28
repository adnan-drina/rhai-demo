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
   - The [results at `medium`](gitops/platform/models/qwen3-8-27b/README.md#results-at-medium-reasoning-2026-12-28) meet the agreed criteria, and the functional tests passed.
   - The [comparison with Red Hat’s published scores](gitops/platform/models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28) is done. MATH-500 agrees. AIME 2025 is inconclusive, because an estimated 7 of 30 problems ended at the limit for each answer. Repeat it when EvalHub allows longer answers.
   - Try [documents](demos/enterprise-ai-platform/README.md#ground-the-answer-in-a-document) and images in a Playground.
3. **Developer access confirmed on the reference cluster.** The [live checks](demos/models-as-a-service/README.md#profile-acceptance) cover both the Playground and the API, including personal usage, the limit and key revocation.
4. **Review the MaaS walkthrough.** [Steps 6–9](demos/models-as-a-service/README.md#step-6--explore-the-approved-model) each have a developer visual. Repeat the user journey on the fresh cluster.
5. **Accept both profiles.** Compare them with their [criteria](gitops/platform/ARCHITECTURE.md#acceptance), and separate what blocks from what is optional or deferred. The next milestone is a deployment on a [fresh environment](#checklist-for-the-fresh-environment). Until it is validated, no new capability is added and no release can be tagged.

Apart from this order, [OBS-1](#known-limitations) needs an answer of Red Hat Support before its exception ends on 2027-01-24.

## Decisions required

Only the [owner](PROJECT.md#who-decides) decides these.

| Decision | Why it matters | Needed |
| --- | --- | --- |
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
| **MAAS-4** · Repair of the usage pages | [The secret of their data sources is missing](gitops/platform/components/openshift-ai/README.md#usage-pages-without-a-secret). Recommendation: a small addition to the step of stage 13, next to the approved exception for the certificate of the bucket. It writes to two generated resources. | Before the MaaS walkthrough |
| Another name for the AI Ops demo | The demo and the solution would create an ApplicationSet of the same name | Before its first component |
| **DEPLOY-1** · One start without approvals on the way | The owner wants a deployment that runs through by itself. Today it needs [approvals on the way](#one-start-without-approvals). The owner set the [scope and order](#scope-and-order) on 2026-12-28 and decides about the proposal after both profiles are accepted. It changes [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md) and the [readiness gates](gitops/platform/ARCHITECTURE.md#readiness-gates). | Before the next redeployment |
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

Tasks 005.1–005.5 delivered the Foundation, which the owner [accepted](demos/enterprise-ai-platform/README.md#foundation-acceptance) on 2026-12-25, and again without waivers on a [fresh environment](demos/enterprise-ai-platform/README.md#fresh-environment) on 2026-12-28. Tasks 006.1–006.6 delivered Models-as-a-Service with restricted access, and the extensions.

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

- **MaaS Portal** — [Checked with both users](gitops/platform/components/openshift-ai/README.md#after-stage-13) on the reference cluster. Repeat on the fresh cluster.
- **Later for MaaS** — Consumers without an OpenShift account through an external identity provider, several tenants, and AI Grid. Each needs a decision about [trust boundaries](PROJECT.md#who-decides) first.
- **Usage dashboards** — [Work for `ai-admin`](gitops/platform/components/openshift-ai/README.md#usage-dashboards) with all users. Close when `ai-developer` sees only their own requests in the browser.
- **MCP pages** — The catalog and the registry work as `ai-admin`. Use the servers with Qwen once MCP-3 is closed. As `ai-developer`, confirm that no server appears in `demo-sandbox`, and that `private-models` cannot be opened.
- **Inference priority** — [Configured, and requests are classified](gitops/platform/models/model-publication/README.md#two-kinds-of-priority) since 2026-12-28. The order under load stays unproven until the [owner](PROJECT.md#who-decides) approves a demonstration with a temporary lower threshold.
- **Key of another subscription** — Show that the external model refuses it. The [test](gitops/platform/models/external-models/README.md#verify) reports it as pending until Qwen runs.
- **HTTPS for the read-write MCP server** — [Recommended](gitops/platform/components/openshift-mcp-servers/README.md#limitations) before anyone else gets token-bearing access. Two questions about certificates are open.
- **Developer access after the promotion** — As `ai-developer`, find Qwen exactly once with its public address, create a Playground in `demo-sandbox`, and see its requests consume the subscription. Red Hat documents that `/v1/responses` is not counted, so check the counters.
- **MAAS-1** — [Our own route rules](gitops/platform/models/qwen3-8-27b/README.md#limitations) open only the counted endpoint. Compare them with the product at every upgrade. Close when MaaS counts every endpoint or can close them itself.
- **Further external models** — GPT-6 Luna needs its own qualification before any promotion. Claude and Nemotron come later.
- **Mandatory tests** — They passed on the [fresh environment](demos/models-as-a-service/README.md#fresh-environment). Repeat them before the first solution starts.

### RHDP validation

- **Reproduce both Platform profiles** — Follow the [checklist](#checklist-for-the-fresh-environment). Close when both profiles pass without an undocumented step.
- **Manual steps under observation** — Both restarts and the temporary route were needed again on the fresh cluster on 2026-12-28, so they recur. Kueue’s 30 minutes were enough for the first start of the model, which took 19. The steps stay manual until the owner decides about [DEPLOY-1](#one-start-without-approvals).
- **Lifecycle of the environment** — Verify a stop and restart, and a replacement cluster, with demo logins and retained data. Check whether RHDP also stops and removes our GPU machines before relying on cost savings, and check the regional AWS quota.
- **Bootstrap** — Repeat its [validation](deployment/bootstrap/README.md) after an overnight stop, on a replacement cluster and with the first Operator upgrade.

#### Checklist for the fresh environment

The owner switched on 2026-12-28. A checked item is done and has its evidence in the linked guide. The [deployment guide](deployment/README.md#start-on-a-new-cluster) holds the commands. Record every difference and every step that it does not name.

**Before the switch**

- [x] The owner approved the deployment revision, and it is published on `main`. No new capability until both profiles are accepted.
- [ ] The checks as `ai-developer` and the visuals on the reference cluster are done, or the owner gives them up.
- [ ] The [private copy of the evidence](gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) is complete and stored in a second place.
- [ ] The AWS quota for the GPU machine and the end date of the new environment are known.
- [ ] The old GPU is paused, so that only one is billed. This needs approval and stops Qwen there.
- [x] `.env` names the new cluster, and a person signed in with `oc`.

**Foundation, stages 01–08**

- [x] [Preflight](deployment/environments/rhdp-aws/README.md#preflight) ends with exit code 0.
- [x] The [GitOps bootstrap](deployment/bootstrap/README.md) is installed, validated and tested.
- [x] Every [pinned Operator build](deployment/README.md#compare-the-operator-builds) is in the catalogs. If one is missing, stop.
- [ ] Each [manual step](deployment/README.md#where-a-person-steps-in) is done and recorded: approval of each Operator build, two takeovers, two restarts, the temporary route.
- [x] The owner approves the cost and zone of the GPU before stage 08.
- [x] Once Qwen runs, the [temporary route](gitops/platform/components/redhat-connectivity-link/README.md#operations) is deleted, and authentication is checked again.
- [x] All five [mandatory tests](gitops/platform/ARCHITECTURE.md#acceptance) pass at one revision.
- [x] The complete [walkthrough](demos/enterprise-ai-platform/README.md#foundation-acceptance) is done, with the [acceptance session](demos/enterprise-ai-platform/README.md#acceptance-session). The three waivers of 2026-12-25 do not apply here.
- [x] The owner accepts the Foundation. Done on 2026-12-28 at `c0b9a9e`, with the three earlier waivers resolved.

**Models-as-a-Service, stages 09–13**

- [x] Stages 09 and 10 are deployed one by one, each with its [check](deployment/README.md#continue-with-models-as-a-service). [Before the Foundation was accepted](demos/enterprise-ai-platform/README.md#fresh-environment), which is a deviation from the order.
- [x] Before stage 11, the [comparison with the approved Qwen](deployment/README.md#who-gets-access-at-stage-11) shows no difference. Otherwise stop, because stage 11 opens access for developers.
- [x] Right after stage 11, both mandatory tests pass: `platform-maas` and `platform-model-publication`.
- [x] Stages 12 and 13 are deployed with `apply models-as-a-service`, and both tests still pass. Done on 2026-12-28 at [`ec16f9c`](demos/models-as-a-service/README.md#fresh-environment).
- [ ] A person repeats the [developer checks](gitops/platform/components/openshift-ai/README.md#after-stage-13) as `ai-developer`: find Qwen, use a key, reach the 429, see only own usage, revoke the key.
- [ ] The benchmark results are shown as [measured on the previous cluster](gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is). No benchmark is repeated.
- [ ] The owner accepts the profile.

**Afterwards** — Stage 14 with the [extensions](deployment/README.md#add-the-platform-extensions) follows only when both profiles are accepted. `apply models-as-a-service` ends before it.

### Improvements before the next redeployment

Found while stages 01–10 were deployed on a fresh cluster on 2026-12-28. Nothing here is implemented. Add what stages 11–13 show, then agree the order in the joint review. The [stage consolidation](#stage-consolidation-after-the-fresh-deployment) is reviewed together with this list.

#### Scope and order

The owner set this scope on 2026-12-28. **It starts only after both profiles are accepted on the fresh environment.** Until then the current rules apply.

> Approve the intent and boundaries once. Delegate execution. Intervene only when a decision falls outside those boundaries or an unexpected material risk arises.

One coordinated improvement, Task 007, covers five parts:

1. **Unattended deployment** — [DEPLOY-1](#one-start-without-approvals) with the findings below. One authorization at the start covers the revision, environment, builds, dependencies, takeovers, storage and GPU cost. Subscriptions stay on manual approval, and ODF-1 stays.
2. **Fewer stages** — The [four milestones and the candidates](#stage-consolidation-after-the-fresh-deployment). Publication of a model stays a separate operation.
3. **Acceptance by kind of release** — A new or materially changed release needs the relevant tests, the walkthroughs, human acceptance, and approval of its models and audiences. A release that was already qualified deploys both profiles without approvals in between. The Foundation tests run before Qwen moves to MaaS, and the MaaS tests after the publication. It stops only at failures, unexpected differences or decisions outside the scope. Tests with service accounts never count as evidence for real users. The direct requests to Qwen as `ai-admin` and `ai-developer` belong to a delivery of the Foundation alone. A run that continues to MaaS does not need them.
4. **Simpler governance** — No approval is requested twice, approved tasks cover the Git operations they name, and run evidence stays out of protected documents. Review [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md), [ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md), the [Platform architecture](gitops/platform/ARCHITECTURE.md), [AGENTS.md](AGENTS.md) and the [deployment guide](deployment/README.md). The owner still decides about architecture, products, upgrades, model promotion and material exceptions.
5. **Several agents at once** — Ownership, autonomy and [worktrees for parallel work](#several-agents-at-once).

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

Assessed on 2026-12-28 at `a4a2c71`, partly in a temporary worktree that was removed again. **Nothing is implemented, and the current rules apply until the owner approves the proposal.**

> Agents own their outcomes. Architecture defines their boundaries. Within those boundaries, they are expected to exercise independent engineering judgment.

| Agent | Owns |
| --- | --- |
| Architect | Architecture, governance, alignment and independent reviews |
| Platform | `gitops/platform/`, shared infrastructure, `deployment/` and both Platform walkthroughs |
| AI Development | `gitops/solutions/ai-appdev/` and `demos/enterprise-development/` |
| AI Ops | `gitops/solutions/ai-ops/` and `demos/ai-ops/` |

Agentic AI and Enterprise Data have no agent yet. Recommendation: they stay with the architect until one is named.

**Worktrees are practical after one small correction.**

| What | In a worktree today | Proposed |
| --- | --- | --- |
| Governance check and commit hook | Refuse every commit. The hook is shared, but each worktree looks for a baseline of its own. The files themselves equal the accepted baseline. | [check-governance.py](.agents/tools/check-governance.py) reads the one baseline of the repository. The owner still accepts it in the primary checkout only, and the script already refuses it elsewhere. |
| Light checks | Pass, apart from the baseline | No change |
| Branch `main` | Git refuses to check it out twice | No change. The primary checkout keeps `main`. |
| Cluster | No access, because there is no `.env` | No change, and never copy it. Live work runs from the primary checkout. |
| Deployment | `apply` compares its checkout with the published commit, so unfinished edits of others in a shared checkout can stop it | Solved when the primary checkout stays clean |

**Workflow**

1. The primary checkout stays on `main` and clean. It is for integration, deployment and live checks.
2. For parallel work, an agent creates a worktree with its own short-lived branch from `main`. Small changes may still land directly on `main` while nobody else works there.
3. Before integration, it rebases its unpublished branch, runs the light checks, and fast-forwards `main` in the primary checkout. Then `git worktree remove` and `git branch -d` clean up without force.
4. One agent at a time integrates, pushes or changes the cluster. **Nobody pushes while a deployment runs**, because Argo CD then moves to another commit and the checks of the deployment stay pending. Reads can run at any time, except tests that use up a shared token budget.
5. Nobody changes the `oc` login or its project, because all agents share them.

**Shared files** — The Platform agent makes the entries that a solution needs in the [AppProject](deployment/bootstrap/README.md) and in `deployment/`. In this file, each agent edits its own section. Protected files change only through the owner’s review.

**Already works** — Separate directories and Applications for each solution, the cluster guard, explicit staging, and the ban on force pushes.

**Can go** — The rule of one agent at a time, the ban on worktrees, the full review for each further worktree, a second approval for Git operations that a task already covers, and squashing. After a squash, Git refuses the safe deletion of a branch, which is one reason why 24 old local branches are left.

**Smallest changes** — The ownership table, the principle and the coordination rules in [AGENTS.md](AGENTS.md). The workflow in [CONTRIBUTING.md](CONTRIBUTING.md#git-workflow). In [ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md), who authorizes merges and pushes, and fast-forward instead of squash. The matching row in [PROJECT.md](PROJECT.md#who-decides). A few lines in `check-governance.py`.

**Remaining limits** — Nothing enforces the order of integration and deployment. The agents have to tell each other. After a change of protected files on `main`, an older branch cannot commit until it is rebased.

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
| **MAAS-2** · The product’s [cleanup of API keys fails](gitops/platform/components/models-as-a-service/README.md#limitations) | Old records stay in the database. Expired and revoked keys are refused all the same. | A release calls `maas-api` by its full name, and a run of the job completes |
| **MAAS-4** · [Usage pages without a secret](gitops/platform/components/openshift-ai/README.md#usage-pages-without-a-secret) | **Usage** shows only errors. **My Usage** and the usage in the MaaS Portal are expected to do the same. Records, limits and accounting work. | Cluster Observability brings the corrected converter, or OpenShift AI writes `v1alpha2` |
| **OBS-2** · GPU utilization on **LLM Utilization** | The panel shows `Bad Request`. Its request carries no project, and the metrics proxy refuses that. It probably leaves before the list of projects is loaded, because the later requests carry one. The metric exists for Qwen, and the [NVIDIA dashboard](gitops/platform/components/gpu-operator-certified/README.md#operations) of the OpenShift console shows GPU utilization. | A release sends the project with this panel |
| **MAAS-3** · [No metrics from `maas-api` itself](gitops/platform/components/models-as-a-service/README.md#limitations) | No rate, errors or duration of that API. Token accounting works. The owner accepted the gap on 2026-12-28. | A release brings a monitor that the collectors accept |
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
| Models-as-a-Service | 09–13 | [MaaS steps 1–9](demos/models-as-a-service/README.md#step-1--follow-qwen-from-private-inference-to-maas). Show the approved service, Portal and personal usage. |
| Platform extensions | 14 | Optional MCP servers and external models, outside profile acceptance. |

- **09 and 12** — First candidate for consolidation. Prepare Loki and its bucket alongside the gateway and database. Keep Operator approvals and confirm the storage credentials are ready before enabling usage logs.
- **03 and 04** — Check whether project access and infrastructure can reconcile independently, and whether waiting for storage would delay the first dashboard visit.
- **10 and 13** — Investigate enabling MaaS, usage and the Portal together. Keep separate if telemetry needs resources created during activation. Aim to account for the first published request.
- **11** — Keep publication separate. Verify enforcement before access changes and retain the [approved candidate comparison](deployment/README.md#who-gets-access-at-stage-11).

Keep the two [profile acceptance decisions](gitops/platform/ARCHITECTURE.md#acceptance), prerequisite checks and mandatory tests. No new gates. Before changing overlays, get owner approval and agree how [existing clusters will recognize their stage](deployment/README.md#another-stage).

### Inference optimization

Compare standard with optimized inference after the qualification, with GuideLLM for the load and MLflow for the results. Change one setting at a time. Keep it only with a measured gain, confirmed compatibility, and approval where the architecture changes.

- **Kernel tuning** — [Switched off](gitops/platform/models/qwen3-8-27b/README.md#limitations), because the model could not start with it. Try it again with a newer vLLM.
- **Candidates** — Prefix caching, an FP8 KV cache, speculative decoding with MTP, the context length, GPU memory utilization, and concurrency with batching.
- **Known risks** — Red Hat’s 3.5 guide does not validate tool calling together with MTP. An earlier project had to align the Mamba cache for prefix caching, and its measurements were single runs.
