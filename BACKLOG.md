# Backlog

Open work, owner decisions and limitations. Keep completed evidence in the relevant guide. Remove an item here once that guide records the outcome.

## Current priorities

The environment of December 28 was destroyed on December 30, 2026. On it the owner accepted [Foundation](demos/enterprise-ai-platform/README.md#fresh-environment) and [MaaS](demos/models-as-a-service/README.md#fresh-environment) on December 28, and [AI Development](gitops/solutions/ai-appdev/README.md) and [AI Ops](demos/ai-ops/README.md) on December 29. Those results are historical. They still support the design and the model approval, but the replacement needs its own checks and acceptance.

1. **Replacement environment** — Deploy it from Git with the [fresh run](#unattended-deployment), after the owner has approved the revision, the GPU zone and the cost.
2. **First session with Qwen** — Compare two people over the [direct reads of Lightspeed](#ai-ops) and show the [Playground scenes](#component-deployment). Neither repeats Task 008.
3. **Without a cluster** — Follow up on [OBS-1](#known-limitations) before **2027-01-24**. Prepare the [MaaS support questions](#task-006-models-as-a-service) from existing evidence. Make the [second copy of the evidence](#rhdp-validation).

## Decisions required

Only the [owner](PROJECT.md#who-decides) decides these.

| Decision | When to decide |
| --- | --- |
| **Removal of the FP8 candidate** | The owner decided on December 30 [not to promote it](gitops/platform/models/qwen3-8-27b-fp8/README.md#decision-2026-12-30). Its worker, queue, access and [stages 12–13](deployment/README.md#compare-a-candidate) are not part of the fresh run. Recommendation of the Platform: take them and the `--candidate` options out of Git now, while no cluster uses these stages. Model Optimization owns the model and prepares its part. The README with the results and the private evidence stay. The MLflow experiments and the registry entry went with the cluster. Keep one ApplicationSet. |
| **External providers** | Before more paid use, confirm the applicable [provider spending controls](gitops/platform/models/external-models/README.md#limit-the-spending) and approval. Before widening access, resolve [EXT-1](#known-limitations) and qualify each model. |
| **Shared governance enforcement** | Before opening contribution beyond the current team, decide how to prevent an unreviewed governance change reaching `main`. The local hook cannot authenticate the reviewer. |

Review existing exceptions at their stated triggers under [Known limitations](#known-limitations). The [capability decisions](gitops/platform/ARCHITECTURE.md#product-capabilities) govern adoption. Revisit deferred features only for a use case or product change.

### Investigated capabilities

Research from 2026-12-26 for OpenShift AI 3.6. These recommendations are deferred pending owner review. Move any adopted decision to the [architecture](gitops/platform/ARCHITECTURE.md#product-capabilities). *Unconfirmed* means no maturity was established.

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

### Component deployment

- **Dashboard** — Check for Qwen safety scores in the catalog and [GPU showback](gitops/platform/cluster-configs/gpu-quotas/README.md#gpu-showback) in **Infrastructure → Cluster queue utilization** as `ai-admin`. The [registered artifact](demos/enterprise-ai-platform/README.md#step-4--follow-one-model-through-ai-hub) was verified. The missing deployment link is a [product limitation](#known-limitations).
- **Next approved Qwen session** — Show [document grounding and attachments](demos/enterprise-ai-platform/README.md#ground-the-answer-in-a-document). Verify image input before adding the Vision tag. Capture only demonstrated results.
- **When already planned** — Check collector removal when the last traced Playground is retired. If a demo needs a [sandbox pipeline server](gitops/platform/cluster-configs/users-and-projects/README.md#limitations), obtain storage approval and verify an artifact lands in the intended bucket. Demonstrate [GPU quota refusal](gitops/platform/cluster-configs/gpu-quotas/README.md#verify) only if useful to the audience.

### Task 006: Models-as-a-Service

- **Accounting** — Prepare the Red Hat report on [uncounted streaming output](gitops/platform/components/models-as-a-service/README.md#limitations). Include the separate [GPT-6 Luna counter discrepancy](gitops/platform/models/external-models/README.md#verify). Reuse retained records before considering more paid requests.
- **External models** — The automated account reached all three providers. [Step 10](demos/models-as-a-service/README.md#step-10--compare-private-and-external-models) still needs a person to compare a private and external response and capture the outcome after approval.
- **MCP** — Coordinate the [two-user comparison](#ai-ops). Revisit [TLS between gateway and servers](gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway) when the lifecycle operator supports it. The caller token currently crosses that hop over HTTP.
- **Inference priority** — [Classification works](gitops/platform/models/model-publication/README.md#two-kinds-of-priority). Prove ordering under contention only if the owner approves a demonstration with a temporarily lower threshold.

### RHDP validation

- **Before the fresh run and long sessions** — Check in RHDP when the environment stops and when it is destroyed. The previous one stopped unrequested around 22:00 UTC on December 29 and 04:03 UTC on December 30, and nobody has found out why. AWS left GPU machines stopped both times. Follow [manual recovery](deployment/README.md#return-after-a-shutdown) and verify actual machine state.
- **Restart** — Report the recurring Model Catalog and OGX recovery issues to Red Hat. Recheck at upgrade. Bootstrap and all stages passed their validation after the restart of December 30. Confirm retained data and sign-ins on the next one. Use an existing post-restart EvalHub run to confirm MLflow persistence where possible.
- **When encountered** — A normal pause was verified on December 30. Still verify that a degraded or outdated model remains a finding, that `gpu pause` handles AWS-stopped workers and that a waiting configuration step returns `PENDING`. Do not manufacture failures.
- **Evidence** — The originals in MLflow went with the cluster. Store the two private copies, of [Qwen](gitops/platform/models/qwen3-8-27b/README.md#where-the-evidence-is) and of the FP8 comparison, in a second place. The owner’s workstation holds the only confirmed ones.
- **Before replacing a cluster** — Export what must stay, check [quota and expiry](deployment/environments/rhdp-aws/README.md#lifecycle) and confirm that no GPU worker is left.
- **Recovery exercise** — With owner approval, demonstrate restoration of the object storage database and one PostgreSQL volume.

### Unattended deployment

**DEPLOY-1** is implemented. Its first complete [unattended run](deployment/README.md#start-on-a-new-cluster) is the fresh run on the replacement environment. [Stage 11](gitops/platform/ARCHITECTURE.md#deployment-profiles-and-stages) for external models and the stages of a candidate stay out of it. Hold publication during the run or use an approved release tag.

**Proposed order** — Preflight, bootstrap and its test. Then both Platform profiles with one GPU and their functional tests in one command. Then the solutions, which are independent of each other: `solutions/ai-appdev` with `demos/enterprise-development`, and `solutions/ai-ops` with `demos/ai-ops`. The walkthroughs and the acceptance by the owner come last. Take start, end and every manual step from the output of the commands, and record them in the guides that they concern.

- Confirm that the Operators of stage 01 install at the same time, and compare its duration with about 28 minutes, put together from the run of December 28 and the start of a GPU node.
- Validate [bootstrap](deployment/bootstrap/README.md) and [ordering](#platform-ordering). Confirm Core starts with project tools, Access with its buckets and usage logs before model publication.
- Confirm the two installation restarts and the temporary route occur only as needed. Verify the [Usage login repair](gitops/platform/components/openshift-ai/README.md#login-of-the-page-usage) without manual intervention. No status covers it, so open the page **Usage** after stage 09.
- Check that the Foundation tests gate MaaS, only affected tests repeat in the same run and a full rerun covers all. Finish both profiles without an intermediate manual step, then verify both user experiences for owner acceptance.

### Platform ordering

Confirm the [readiness gates](gitops/platform/ARCHITECTURE.md#readiness-gates) on clean installation and first Operator upgrade. Repeat bootstrap validation on that upgrade.

- **[Connectivity Link](gitops/platform/components/redhat-connectivity-link/README.md#product-alignment)** — Check readiness before Core on a cluster without preinstalled Istio. Confirm a missing dependency or policy prevents exposure.
- **[Kueue](gitops/platform/components/redhat-build-of-kueue/README.md#product-alignment)** — Resolve cert-manager ownership if the environment lacks it. Decide ownership of [Leader Worker Set](gitops/platform/components/openshift-ai/README.md#core-settings) before multi-node serving.

## Solutions

### AI Development

- **With the fresh run** — Deploy `ai-appdev` and `enterprise-development` with one command each for the first time. GitLab starts empty and gets the current [files from Git](demos/enterprise-development/repositories/). Check the labels that the validation of [Coolstore](demos/enterprise-development/gitops/coolstore/README.md#verify) reads.
- **First Coolstore session** — Run the walkthrough with Kilo Code in a new workspace. It needs Qwen. Then try the [reset by revert](demos/enterprise-development/gitops/coolstore/README.md#start-again-for-the-next-session) with the button in GitLab.
- **Deferred** — Centralize the [assistant extension](gitops/solutions/ai-appdev/components/kilo-code/README.md#if-more-projects-need-the-assistant) when a second project needs it. Revisit SonarQube sign-in if a scene needs developer access to the UI or a supported setup interface becomes available.

### AI Ops

- **With Platform** — Compare the same [direct read through Lightspeed](gitops/platform/components/openshift-mcp-servers/README.md#direct-access-for-openshift-lightspeed) as `ai-admin` and `ai-developer` where permissions differ. The [gateway write check and rollback](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#verify) already passed.
- **Next fresh cluster** — Confirm a cluster ordered without Lightspeed arrives without it. Verify the deployment refuses to take over a supplied installation when one is encountered.
- **Before broader access** — Keep Qwen limited to the approved demonstration for the two personas. Require [all five scenarios](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#qualify-qwen-for-cluster-operations) and owner approval for general use. Measure [concurrent usage](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#measured-tokens) before revising the provisional 200,000 tokens per minute.
- **During demos** — Review each chart query and proposed correction. Approval applies in chat only. Red Hat’s release notes for Lightspeed 2.0 say that the inspection of tool results can reject a large harmless one as malicious. Their workaround turns it off. Ours stays on: ask a narrower question. Revisit the [14,336-token limit](gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#limitations) if a long answer hits five minutes. [Autonomous agents](gitops/solutions/ai-ops/README.md#design-for-autonomous-agents) remain deferred pending architecture review.

### Demonstration evidence

- **AI Development, later** — Have a person judge one coding task with Qwen in Coolstore, as [Task 008 planned](gitops/platform/models/qwen3-8-27b-fp8/README.md#what-was-not-measured), and record the task, the answer and the judgment. Before claiming a cost per accepted change, compare several identical tasks at similar quality and concurrency, with retries, latency, tokens and GPU allocation.
- **[Enterprise Data](demos/enterprise-rag/README.md), planned** — Check citations, denied retrieval and revocation. Compare settings on a fixed evaluation set. [Advanced evaluation](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) belongs here.
- **[Agentic AI](demos/enterprise-agents/README.md), planned** — Verify runtime support, isolation, separate identities, tool denial, human review and revocation. Confirm the original retrieval flow and shared services still work independently when a second solution is added.

## Known limitations

Review at the next relevant upgrade or the trigger below. An accepted exception does not expand access.

| Limitation | Impact | Closes when |
| --- | --- | --- |
| **OBS-1** · [OpenTelemetry and Tempo support](gitops/platform/components/observability-operators/README.md#support) | Synthetic data exception ends 2027-01-24. A warning after expiry does not extend it. | Follow up on the December 28 support case and obtain a supported version, clarification or an owner decision before expiry. |
| **OBS-2** · GPU utilization on **LLM Utilization** | Missing project causes `Bad Request`. The [NVIDIA dashboard](gitops/platform/components/gpu-operator-certified/README.md#operations) works. | The panel sends the project and displays data. |
| **ODF-1** · [Dependency approvals](gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies) | The storage Operator approves dependencies itself. | The first upgrade uses only reviewed builds or Red Hat documents the behavior. |
| [Core monitoring permissions](gitops/platform/components/openshift-ai/README.md#core) | Local Roles supplement five accounts. | Remove them when the product grants the required rights. |
| [OpenTelemetry restart](gitops/platform/components/observability-operators/README.md#operations) | Installation needs a restart after OpenShift AI. | A release starts correctly without it. |
| `COOVersionCompatible=False` on `default-monitoring` | Copies in different namespaces trigger a false warning. | A release counts them correctly. |
| **MAAS-1** · [Route restrictions](gitops/platform/models/qwen3-8-27b/README.md#limitations) | Custom rules restrict endpoints. Istio 1.30.5 can send traffic to the wrong scheduler when rule names collide. | Keep distinct rule names until the [Istio fix](https://github.com/istio/istio/pull/61601) is verified. Retire custom rules when MaaS can meter or block all other endpoints. |
| [Gateway limits](gitops/platform/components/redhat-connectivity-link/README.md#limitations) | Eight concurrent requests per pod and a 200 ms login check can cause HTTP 500. Four pods reduce risk but do not guarantee success. | Red Hat confirms supported settings or a release resolves the limits. |
| [Streaming output](gitops/platform/components/models-as-a-service/README.md#limitations) and **EXT-1** · [external accounting](gitops/platform/models/external-models/README.md#limitations) | Budgets miss streaming output, GPT-6 Luna responses and most of its chats. External access stays evaluator-only under [ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). | Confirm complete metering against provider records for each affected path. |
| **MAAS-2** · [Key cleanup](gitops/platform/components/models-as-a-service/README.md#limitations) | Revoked and expired keys are refused but old records remain. | The cleanup job reaches the API and succeeds. |
| **MAAS-3** · [API metrics](gitops/platform/components/models-as-a-service/README.md#limitations) | No request rate, errors or duration for `maas-api`. | A supported monitor collects them. |
| **MAAS-4** · [Usage login](gitops/platform/components/openshift-ai/README.md#login-of-the-page-usage) | Stage 09 repairs a generated data source. | Remove the repair after the converter is fixed or OpenShift AI emits `v1alpha2`. |
| **MCP-1** · [Direct Playground access](gitops/platform/components/openshift-mcp-servers/README.md#review-of-mcp-1) | Limited to Demo sandbox under the existing conditions. | Review gateway compatibility before another consumer or at upgrade. |
| **MCP-2** · [One changing tool](gitops/platform/components/openshift-mcp-servers/README.md#further-limitations) | Only administrators through the gateway. A direct tool request can bypass chat approval. | Reassess enforcement at each upgrade and when interactive approvals become available. |
| **MCP-4** · [Direct Lightspeed reads](gitops/platform/components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway) | The gateway loses chart metadata. | Return via the gateway after a supported release preserves metadata and a chart works through it. |
| **GITLAB-1** · [OLM installation](gitops/solutions/ai-appdev/components/gitlab/README.md#product-alignment) | Experimental and unsupported by GitLab. | Review when vendor support changes or an upgrade fails. |
| [EvalHub request timeout](gitops/platform/components/evalhub/README.md#limitations) | 300 seconds can cut off reasoning. | The Operator exposes a supported timeout and a long answer completes. |
| [Software v1 and scoring](gitops/platform/components/evalhub/README.md#limitations) | Gallery availability does not establish a valid score. BigCodeBench cannot start there. CRUXEval-O stays excluded and `/v1/completions` stays closed. | Revisit affected tasks when shipped dependencies and scorers work on supported endpoints. |
| [Premature model readiness](gitops/platform/models/qwen3-8-27b/README.md#limitations) | The check also inspects the pod. | OpenShift AI reports readiness accurately. |
| [Registry link for llm-d](gitops/platform/components/model-registry/README.md#limitations) | Labels maintain the link to the registered version. | OpenShift AI records the link itself. |

GPU-1, GPU-2, OGX-1 and QWEN-1 are documented with their [components](gitops/platform/README.md#components).

## Future improvements

- **At upgrade** — Reassess [progressive syncs](deployment/README.md#what-the-scripts-add) when supported. Keep observability Operators together unless separate lifecycles require a change.
- **After DEPLOY-1** — Consider a shared PostgreSQL Kustomize base for MLflow, registry and EvalHub only if it reduces maintenance and renders identical resources. Preserve separate ownership and MaaS TLS. Seek owner approval before refactoring. Revisit External Secrets only for a demonstrated credential-management need.
- **When a demo requires it** — Revisit [shared prompts](gitops/platform/components/openshift-ai/README.md#gen-ai-studio) in a dedicated project readable by all dashboard users, or the extra permission for [Pipelines controller metrics](gitops/platform/components/openshift-ai/README.md#core).
- **New audiences or providers** — External identities, multiple tenants, AI Grid and hybrid comparisons require [owner review](PROJECT.md#who-decides) of data paths and trust boundaries. Compare the same synthetic task through [MaaS](docs/decisions/0003-governed-model-access.md) before claiming portability.

### Inference optimization

**Task 008** compared two versions of Qwen3.8 27B and is complete, with its [decision](gitops/platform/models/qwen3-8-27b-fp8/README.md#decision-2026-12-30) and [walkthrough](demos/model-evaluation/README.md). Reuse its [results and limits](gitops/platform/models/qwen3-8-27b-fp8/README.md#results-2026-12-30).

- **Candidates** — More context for NVFP4 for a demonstrated workload, GPU memory utilization, and concurrency with batching. Prefix caching and the FP8 KV cache are already on.
- **MTP** — Closed for now, because Red Hat [advises against it with tools](gitops/platform/models/qwen3-8-27b-fp8/README.md#limitations). Take it up when Red Hat supports both together.
- **Criteria** — The [current ones](gitops/platform/models/qwen3-8-27b/README.md#promotion-criteria) hold until the owner changes them. [Separate limits](gitops/platform/models/qwen3-8-27b-fp8/README.md#against-the-criteria) for the time per token and the pause between outputs are only a consideration.
