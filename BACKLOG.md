# Open work and limitations

Record the affected capability, impact, workaround if any, and evidence needed to close each item. Keep credentials and cluster details out of this file.

- **Platform lifecycle** — Check [approved targets](versions.yaml) against [release evidence](gitops/platform/README.md#review-status). Channels are selected for every cataloged Operator. The complete dependency combination runs on the reference cluster since 2026-12-25. Close after a successful deployment into a [fresh environment](#rhdp-validation).
- **Governance** — The local commit hook detects drift within one checkout. It cannot authenticate the reviewer. Linked worktrees share the hook and are unsupported. The public GitHub remote now exists and `main` has no branch protection or ruleset. Decide on shared enforcement. Verify an unapproved governance change cannot merge before closing.

## Delivery roadmap

The milestones organize delivery and owner reviews of the Platform. They are no deployment profiles and add nothing to the [stages](gitops/platform/ARCHITECTURE.md#deployment-stages), which stay the only order of deployment. Each one ends with its review, and the next starts only after it. The [approvals](PROJECT.md#who-decides) for publication, takeovers, InstallPlans, storage and GPU cost stay separate.

| Task | Milestone | GitOps stages | Review checkpoint |
| --- | --- | --- | --- |
| 005.1 | GitOps restructuring and Core recovery | 01–02 | Healthy, migrated Core. Reached on 2026-12-25 |
| 005.2 | Platform Access | 03 | First dashboard walkthrough |
| 005.3 | AI Infrastructure | 04–05 | Storage and GPU infrastructure |
| 005.4 | Shared Platform Services | 06 | Registry, MLflow, observability and quotas |
| 005.5 | Inference and Evaluation | 07–08 | First private model and Foundation acceptance with the [complete walkthrough](demos/enterprise-ai-platform/README.md#foundation-acceptance). Accepted on 2026-12-25 with three waived checks |

- **005.2** has a mandatory checkpoint: the owner explores the OpenShift AI dashboard together with the agent. Task 005.3 does not start before that.
- The items below name the evidence that each milestone still needs.

[Task 006](#task-006-models-as-a-service) follows the Foundation acceptance and ends with its own [walkthrough](demos/models-as-a-service/README.md#profile-acceptance). It uses the [stages 09–11](gitops/platform/ARCHITECTURE.md#deployment-stages): MaaS infrastructure, MaaS enablement and Models-as-a-Service. Once both profiles are complete, a [fresh environment](#rhdp-validation) shows that they can be reproduced.

## Component deployment

The [Platform review](gitops/platform/README.md#review-status) shows what runs on the reference cluster. Close each item with live evidence.

- **First deployment** — Validate all deployed components again after an overnight stop. A deployment of Connectivity Link on a cluster that never had Istio is still untested.
- **OpenShift AI defaults** — The [Operator](gitops/platform/components/openshift-ai/README.md#architecture) created `default-dsci`, a gateway and a login proxy. [Core](gitops/platform/components/openshift-ai/README.md#architecture) took over that `DSCInitialization` on 2026-12-24 and `odh-dashboard-config` with the eight approved settings on 2026-12-25. Close when both have survived a restart of the Operator.
- **Permission for monitoring resources** — OpenShift AI 3.6.0 lacks a permission, so we ship [our own Roles](gitops/platform/components/openshift-ai/README.md#core). They work since 2026-12-25. The metrics of the pipelines controller still do not arrive, because Prometheus may not look up services in `redhat-ods-applications`. Decide whether we need them. Granting read access there needs owner approval. Check at every OpenShift AI upgrade. Close when the installed build brings the permission for the monitoring module, KServe, the dashboard module and AI Pipelines, and our Roles are removed.
- **Telemetry on a new cluster** — The OpenTelemetry Operator needs [one restart](gitops/platform/components/observability-operators/README.md#operations) after OpenShift AI is installed. No installation order avoids it, because OpenShift AI grants the missing permission only after it finds the running Operator. The validation names the cause. The owner keeps the restart manual until the [fresh deployment](#rhdp-validation) shows whether more is justified. Close when Red Hat fixes it.
- **Version check of Cluster Observability** — `default-monitoring` reports `COOVersionCompatible=False` with `VersionUnavailable`, although the pinned 1.5.8 is supported. OpenShift AI 3.6.0 also counts the copies that OLM places in every namespace, and expects exactly one. It is a warning and blocks nothing. Check again at the next OpenShift AI upgrade.
- **Observability separation** — `platform-observability-operators` installs three Operators with one Application. The owner decided on 2026-12-24 to keep it that way for now. Consider one component for each Operator once the Foundation is operational, preferably with a fresh RHDP environment, because no ownership has to move there.
- **Observability support** — Red Hat’s listed full support for OpenTelemetry 0.158 and Tempo 0.22 ended on 2026-12-18 without a newer release. The owner approved a [temporary exception](gitops/platform/components/observability-operators/README.md#support) for synthetic data until 2027-01-24 or a supported release, whichever comes first. Preferably close it with a supported upgrade or a clarification from Red Hat Support. If neither comes in time, the owner reviews it explicitly before that date. Nobody has asked Red Hat Support yet.
- **Updates of the storage dependencies** — `odf-operator` [approves the builds of its dependencies itself](gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies), so they get no approval of their own. The owner approved this as exception ODF-1 for this product only. Compare the installed versions after the first upgrade. Close when that showed only reviewed builds, or when Red Hat documents the behavior.
- **Progressive syncs** — They could replace the readiness checks between stages, but are a [Technology Preview](deployment/README.md#what-the-scripts-add). Check their status at each OpenShift GitOps upgrade.
- **Dashboard sign-in** — On 2026-12-25 the owner signed in as both users, and each saw the [intended projects and menus](gitops/platform/cluster-configs/users-and-projects/README.md). The owner waived the full visit for the acceptance. Close with steps 1–3 of the [dashboard walkthrough](demos/enterprise-ai-platform/README.md) as both users, including the project boundaries and empty-state actions.
- **Gen AI Studio** — The OGX Operator runs and Qwen is labelled as an AI asset endpoint since 2026-12-25. The owner approved [OGX-1](gitops/platform/components/openshift-ai/README.md#limitations), which leaves out the Service Mesh 3 Operator. On the same day a Playground in `private-models` answered `ai-admin`, its pods started beside the GPU queue, and a request without a token got no answer. Deleting it left nothing behind. The owner accepted tracing as a Technology Preview, and the first traces reached MLflow on the same day. Confirm whether a fresh environment needs the [manual restart](gitops/platform/components/openshift-ai/README.md#operations), and that deleting a traced Playground removes the trace collector. Close with the [walkthrough](demos/enterprise-ai-platform/README.md#step-7--try-the-model-in-a-playground).
- **Dashboard prerequisites** — [Trainer requires JobSet](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-installing_jobset), which was unconfirmed on 2026-12-25. Verify or obtain approval for missing dependencies before enabling their consumers. Check Data Connect Hub support before using its flag. Workbenches and AI Pipelines met theirs on 2026-12-25. Close after the [Core checks](gitops/platform/components/openshift-ai/README.md#dashboard-features) and user walkthrough.
- **Gateway authentication on a new cluster** — [The policy](gitops/platform/components/redhat-connectivity-link/README.md#architecture) is enforced only once a route exists, while `platform-inference-services` and the stage of the first model wait for that enforcement before the model brings its route. On 2026-12-25 a temporary route without a working service closed the gap and was removed afterwards. The owner keeps this as a [manual step](gitops/platform/components/redhat-connectivity-link/README.md#operations), without a permanent route. Confirm it on the fresh environment.
- **GPU capacity** — The driver, telemetry and the admission of an `LLMInferenceService` are proven since 2026-12-25. Show the refusal of work beyond the quota.
- **Evaluation limits** — In an earlier project with 3.5 the EvalHub sidecar ended model requests after 30 seconds, and evaluations failed after a restart until EvalHub found MLflow again. Check both on 3.6 with the first benchmark.
- **Registry link** — OpenShift AI does not record the deployment of an llm-d model in the registry, so labels link the two. Validation compares them with the actual registry IDs, and they match since 2026-12-25. Confirm the link in the dashboard. Remove the labels once OpenShift AI keeps the link itself.
- **Recovery** — Test one restore each for the object storage database and a PostgreSQL volume.
- **Storage of the sandbox** — The owner waived the check from a workbench for the acceptance. Close it with point 2 of the [acceptance session](demos/enterprise-ai-platform/README.md#acceptance-session). The first pipeline server is gone. When a demonstration needs pipelines, configure a new one with [Demo sandbox pipelines](gitops/platform/cluster-configs/users-and-projects/README.md#limitations) and let a run store an artifact.
- **Database credentials** — The deployment creates those of EvalHub, MLflow and the model registry once. The External Secrets Operator could replace that part, but is another component that needs owner approval.
- **Ready before it answers** — An `LLMInferenceService` with one replica reports Ready while its only pod still loads, because its Deployment tolerates one unavailable pod. The check of the model therefore looks at the pod as well. Check again at each OpenShift AI upgrade.
- **Time limit of a deployment** — A new GPU machine first pulls about 25 GB, so the first deployment of the model can outlast the wait of ten minutes. Rerun the command, which continues.
- **First start of a model on a new machine** — Kueue 1.5 [evicts work that is not ready within 30 minutes](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-kueue_configuring_gangscheduling) and starts it again. On 2026-12-25 pulling the images took about 20 of them, and Kueue evicted the first Qwen pod. Its replacement found the images on the machine. The owner keeps this limit. Reconsider it only if the fresh deployment shows a recurring problem. OpenShift AI creates that Kueue resource, so setting it in Git would need an owner decision.
- **Name of a demo’s ApplicationSet** — The demo and the solution AI Ops have the same directory name, and an ApplicationSet carries that name. Both cannot be deployed at once. The owner decides on another name before this demo gets its first component.
- **Waiting for Task 006** — Benchmarks and standard evaluations against the private model, usage and gateway metrics, consumer access and publication.

## Task 006: Models-as-a-Service

Started on 2026-12-25. Stage 09 is deployed and waits for the review of the owner. The owner confirmed on 2026-12-25 [what its functional tests must show](gitops/platform/ARCHITECTURE.md#deployment-stages). Close each item with a test that ran live.

- **Stages** — The owner agreed on [stages 09–11](gitops/platform/ARCHITECTURE.md#deployment-stages) and their order: infrastructure, activation by Core, then shared policies and publication. PostgreSQL belongs to `platform-maas`. Implement them in this order, each with its own review.
- **Database Secret** — `platform-maas` creates it [before MaaS is turned on](gitops/platform/components/models-as-a-service/README.md#architecture). Close when `maas-api` starts with its database in stage 10, without a restart by hand.
- **Address of the MaaS gateway** — A [Route](gitops/platform/components/redhat-connectivity-link/README.md#architecture) is the public entry. Close when the dashboard shows its address for Qwen and a request from outside the cluster is answered through it.
- **Consumer access** — Show how it stays closed while stage 11 is deployed, since Argo CD reconciles the shared policies and the publication independently. Open it with a separate change after proven enforcement and human approval.
- **Controlled change of the gateway** — Meet the [requirements for transition, rollback and closure](gitops/platform/ARCHITECTURE.md#private-model-serving) for Qwen. Show each of them live before any consumer gets access.
- **Metered endpoints only** — Start with `/v1/chat/completions`. Show that consumers cannot reach `/v1/messages`, `/v1/responses` or any other inference endpoint whose tokens are not counted. A Playground may need `/v1/responses`, so settle that before developers use one.
- **Dashboard and Playground** — Extend the [Core overlay](gitops/platform/README.md#models-as-a-service-planned) with the MaaS controls and reuse the OGX Operator. Confirm that `ai-developer` can create a Playground in `demo-sandbox`, which holds no model of its own, and that its requests consume the subscription. Red Hat documents this, but also that calls to `/v1/responses` are not counted, so check the counters.
- **AI asset label** — Remove `opendatahub.io/genai-asset` from Qwen in the change that moves it to the MaaS gateway. The dashboard does the same when it publishes a model through MaaS. Otherwise the model could appear twice, once without a subscription.
- **Mandatory tests** — Write the tests of `platform-maas` and `platform-model-publication`. No solution starts before both exist and pass.
- **External models** — `platform-external-models` needs its test as soon as it is enabled. Decide whether the Platform is also complete without external models.
- **Validation follows the route** — The [Qwen test](deployment/tests/functional/platform-model-qwen3-8-27b.sh) always calls the inference gateway of the Foundation, so it would fail once the model [moves to the MaaS gateway](gitops/platform/ARCHITECTURE.md#private-model-serving). Before the move, make it follow the gateway that the model names. After the move, prove governed access through MaaS and that the earlier direct route gives no access.
- **Both profiles during the move** — If the model changed its gateway in one stage and got access through MaaS only in a later one, no caller could reach it in between and the Foundation could not be verified. Deliver the change together with restricted access for evaluators and the check account. Test the return to the earlier gateway as well.
- **Usage view** — Attribution of an individual request or user is pending. OpenShift AI 3.6 records [no user names by default](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability), and counts refused requests without user, subscription or model. Until then the [walkthrough](demos/models-as-a-service/README.md#step-7--relate-the-requests-to-usage-metrics) compares the client’s responses with totals. The new log-based usage pages need Loki and object storage, and show [all users to cluster administrators only](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-ai_grid_known_limits_3_6). Confirm live what the metrics-based page shows.
- **Promotion** — Keep [qualification and explicit human approval](gitops/platform/models/README.md#model-lifecycle) before any publication, and the evaluation of the Platform apart from the advanced evaluation of Enterprise Data. No test result publishes a model.

## Inference optimization

After the first private model runs and has a measured baseline. The planned demonstration compares standard with optimized inference, with GuideLLM for the load and MLflow for the results. Change one setting at a time and keep it only with a measured gain, confirmed compatibility and approval where the architecture changes.

- **Kernel tuning** — It is [switched off](gitops/platform/models/qwen3-8-27b/README.md#limitations), because the model could not start with it. Measure the speed first, and try it again when OpenShift AI brings a newer vLLM.
- **Candidates** — Prefix caching, an FP8 KV cache, speculative decoding with MTP, the context length, GPU memory utilization, and concurrency with batching.
- **Known risks** — Red Hat’s 3.5 guide does not validate tool calling together with MTP. An earlier project had to align the Mamba cache for prefix caching. Its measurements were single runs, so they only show where to look first.

## Platform ordering

The [Platform architecture](gitops/platform/ARCHITECTURE.md#readiness-gates) defines the protected order. Keep these validation items open until clean installation and upgrade have both been tested on the selected builds.

- **[Connectivity Link](gitops/platform/components/redhat-connectivity-link/README.md#product-alignment)** — Show that the Operator check can complete before Core, then verify Kuadrant, TLS and policy enforcement after Core. Confirm a missing dependency or policy prevents exposure. Test invalid credentials and throttling with a restricted model. Record any recovery and recheck enforcement. See [3.6 known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes).
- **[Kueue](gitops/platform/components/redhat-build-of-kueue/README.md#product-alignment)** — RHDP supplies cert-manager on the reference cluster. Verify its readiness before the external Operator and decide what to do if an environment lacks it. Confirm DSC activation, admission and single queue ownership after Core. Exercise a GPU job within quota and one exceeding quota. See [3.6 workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue).
- **Leader Worker Set** — [OpenShift AI 3.6 requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) list this Operator for llm-d. The [llm-d guide](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) calls it optional and needs it only when one server spans more than 8 accelerators. The owner deferred it in Task 005, because the first model uses one GPU. Decide who owns it before a model needs several nodes.

## RHDP validation

**Reproduce both Platform profiles** — The owner intends to validate `openshift-ai-foundation` and `models-as-a-service` on a fresh RHDP environment once both are complete here. Deploy the Foundation first and accept it on its own, with its functional tests and its [walkthrough](demos/enterprise-ai-platform/README.md#foundation-acceptance). Only then continue with Models-as-a-Service and its [walkthrough](demos/models-as-a-service/README.md#profile-acceptance). Use the documented commands and the [order of the manual steps](deployment/README.md#where-a-person-steps-in). Record every manual step and difference from this cluster. Close when both profiles pass without an undocumented step.

Verify the [reference environment](deployment/environments/rhdp-aws/README.md) on a fresh request, after a stop and restart, and on a replacement cluster. Confirm demo logins and retained data. Check whether RHDP also stops, restarts and removes project GPU instances. Record any separately managed resources before relying on cost savings. The [first review](deployment/environments/rhdp-aws/README.md#observed-state) found no GPU capacity. Check regional AWS quota. Close with a governed request and repeatable demo results.

The [preflight](deployment/environments/rhdp-aws/README.md#preflight) completed on the fresh RHDP cluster on 2026-12-23 with no blocking findings. It blocked bootstrap while ingress recovered from a restart on 2026-12-24, then returned the same result as before. Repeat it on a replacement cluster. [ADR 0019](docs/decisions/0019-lightweight-demo-security.md) accepts the risk of credential interception when the demo API certificate is unverified. The live run reported this as information and passed the server and user guard.

## GitOps bootstrap

[Bootstrap](deployment/bootstrap/README.md) installed OpenShift GitOps on the reference cluster on 2026-12-24. A rerun changed nothing, preflight recognized the installation, and the functional test proved sync, tracking and self-healing. Repeat validation after an overnight stop, on a replacement cluster and with the first Operator upgrade. Remove this item once each step has evidence.

## AI Ops

[ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) gives the solution [AI Ops](gitops/solutions/ai-ops/README.md) the complete OpenShift Lightspeed lifecycle. Installation has not started.

- **Provider installation** — The current cluster was ordered with Lightspeed but arrived without it. Confirm RHDP does not add it later. Close when a replacement ordered without Lightspeed passes preflight.
- **Ownership check** — Preflight only reports that Lightspeed is installed. Before the first deployment, the takeover check of `deploy.sh` must refuse an installation that AI Ops did not create. Confirm that live.
- **Product selection** — Lightspeed has no approved version or channel. Propose both with lifecycle evidence before writing manifests.
- **Model route** — Confirm that Lightspeed works with a model published through MaaS, including authentication, streaming, tool calls and usage attribution. Close with an attributed request and a denied user.
- **Data path** — Lightspeed sends chats and feedback to Red Hat while cluster telemetry is on. Decide whether synthetic prompts are a sufficient control.
- **Planned capabilities** — Agentic troubleshooting, the OpenShift MCP Server, the MCP Gateway and human-approved remediation each need an architecture review. Settle who owns the MCP Gateway and MCP Lifecycle Operator settings first, because Platform owns Connectivity Link and OpenShift AI.

## Demonstration evidence

The [modernization walkthrough](demos/README.md) is a presentation plan. Until the demos run, use the synthetic examples for discussion and label estimates as illustrative. The following items track evidence for the demos separately from Platform readiness.

| Area | Open question | Evidence needed to close |
| --- | --- | --- |
| [Enterprise AI Platform](demos/enterprise-ai-platform/README.md#foundation-acceptance) | Is the platform ready for a private model that nobody can use without permission? | Complete all steps with a running GPU. Show the registered artifact, an answer from it in a Playground and the refused requests. |
| [Models-as-a-Service](demos/models-as-a-service/README.md#profile-acceptance) | Can a candidate be evaluated without exposing it to developers? | Show evaluator access, denied consumer access, blocked promotion on failure, human approval on success, controlled publication, enforced limits, usage by subscription and recovery. |
| [AI Development Platform](demos/enterprise-development/README.md) | Does tuning improve the cost of an accepted change? | Repeat a fixed workload at comparable quality and concurrency. Report latency, tokens, GPU usage, allocation assumptions, cost and unsuccessful attempts. |
| [Data](demos/enterprise-rag/README.md) | Does retrieval honor revisions and permissions? | Trace citations to the current source, verify denied retrieval and revocation, then compare two settings on the same evaluation set. |
| [Agents](demos/enterprise-agents/README.md) | Can an operator reconstruct and constrain a delegated task? | Verify runtime support, isolation, separate identities, enforced tool denial, human review and revocation using synthetic inputs. |
| [AI Ops](demos/ai-ops/README.md) | Can an assistant speed up an investigation without gaining control? | Trace the evidence used, a refused write, a human decision, the verified result and its rollback. |
| Shared services | Can a second demo reuse the platform without disrupting the first? | Run RAG independently, add another solution and repeat the original checks. Verify shared Application identities and attributed usage. |

## Future comparison

**Hybrid infrastructure and provider choice** — Only the initial infrastructure example is described. For now, describe portability as a design goal. A comparison could replay the same synthetic task across approved locations or providers through MaaS. Before introducing a new target or data path, review [ADR 0003](docs/decisions/0003-governed-model-access.md) and obtain [owner approval](PROJECT.md#who-decides) for any architecture or trust change. Close with release evidence and a comparison of data destinations, policy enforcement, quality, latency and cost.
