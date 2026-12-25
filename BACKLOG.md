# Open work and limitations

Record the affected capability, impact, workaround if any, and evidence needed to close each item. Keep credentials and cluster details out of this file.

- **Platform lifecycle** — Check [approved targets](versions.yaml) against [release evidence](gitops/01-enterprise-ai-platform/README.md#review-status). Channels are selected for every cataloged Operator. The complete dependency combination remains unverified. Before the first deployment, record the Git pins, matching Red Hat documentation, compatibility evidence and recovery procedure using the [lifecycle review](CONTRIBUTING.md#platform-lifecycle). Close after validating the installation and user-visible checks.
- **Governance** — The local commit hook detects drift within one checkout. It cannot authenticate the reviewer. The public GitHub remote now exists and `main` has no branch protection or ruleset. Decide on shared enforcement. Verify an unapproved governance change cannot merge before closing.

## Component deployment

[The deployment commands](deployment/README.md#deploy-a-component) installed the Operators of four components on the reference cluster on 2026-12-24, and a rerun changed nothing. Close each item with live evidence.

- **First deployment** — Validate all four components again after an overnight stop. A deployment of Connectivity Link on a cluster that never had Istio is still untested.
- **InstallPlan approval** — Since 2026-12-24 only the plan that our Subscription names is approved. Offline tests cover this, but no live plan has been approved this way. Close with the next Operator installation or upgrade.
- **OpenShift AI defaults** — The [Operator](gitops/01-enterprise-ai-platform/infrastructure/openshift-ai/operator/README.md#architecture) created `default-dsci`, a gateway and a login proxy. [Core](gitops/01-enterprise-ai-platform/infrastructure/openshift-ai/core/README.md#architecture) takes over that `DSCInitialization` in place. Close when the handoff has worked live.
- **Observability Operators** — After Core configures metrics storage, verify that `default-monitoring` reports `COOVersionCompatible` for [the installed build](gitops/01-enterprise-ai-platform/observability/operators/README.md#settings).
- **Permission for monitoring resources** — OpenShift AI 3.6.0 lacks a permission, so we ship [our own Role](gitops/01-enterprise-ai-platform/infrastructure/openshift-ai/core/README.md#architecture). Check at every OpenShift AI upgrade. Close when the installed build brings the permission for the monitoring module, KServe and the dashboard module, and our Role is removed.
- **Observability support** — Red Hat’s listed full support for OpenTelemetry 0.158 and Tempo 0.22 ended on 2026-12-18 without a newer release. The owner approved a [temporary exception](gitops/01-enterprise-ai-platform/observability/operators/README.md#support) for synthetic data until 2027-01-24 or a supported release, whichever comes first. Close with a newer release or a confirmation from Red Hat.
- **Profiles** — All `openshift-ai-foundation` components exist, but `deploy.sh` has no `--profile` yet.
- **Foundation rollout** — Thirteen components are written and checked offline, but not deployed. The installed `platform-maas-operators` follows `main`, so publishing creates its five new resources at once. Keep this order, with approval for each step:
  1. Commit locally after the baseline review. Run `bootstrap.sh --plan`, then `bootstrap.sh`, from that commit. Argo CD gets its new permissions and the health rule, and no component changes.
  2. Publish that same commit to `main`. Argo CD creates the namespace `kuadrant-system`, Kuadrant, and the internal gateway with its class and options. The gateway has no routes and is reachable only inside the cluster.
  3. Deploy `platform-maas-operators` right away. This turns on TLS for Authorino and verifies the result. Continue with the other components only after it passes.

  If a commit was published too early, run bootstrap, start a sync in Argo CD if it does not retry by itself, and continue with step 3. Nothing has to be removed.
- **Foundation evidence** — Prove in particular that Kuadrant becomes ready before Core, that the internal gateway gets its certificate and its authentication, and that Argo CD waits for `DataScienceCluster`.
- **GPU capacity** — Confirm 8 vCPU of AWS quota for G instances and approve the cost before the first `gpu.sh resume`. Then prove the driver, admission, the refusal of excess work, telemetry and the model.
- **Qwen artifact** — Confirm that the Model Catalog offers the approved digest and that the cluster may pull it. Otherwise the registration stops and the owner decides.
- **Registry link** — OpenShift AI does not record the deployment of an llm-d model in the registry, so labels link the two. `validate.sh` compares them with the actual registry IDs. Confirm this live and in the dashboard. Remove the labels once OpenShift AI keeps the link itself.
- **Recovery** — Test one restore each for the object storage database and a PostgreSQL volume.
- **Storage console page** — `odf-console` is off. The owner decides whether to enable it.
- **Waiting for Task 006** — Benchmarks and standard evaluations against the private model, usage and gateway metrics, consumer access and publication.
- **External models (Task 006)** — Proposed direction: they are optional. The Platform can be complete without them, and once enabled their functional test is mandatory. It must show governed external inference and the access controls of the provider. The owner settles this formally in Task 006.

## Platform ordering

[ADR 0013](docs/decisions/0013-protected-platform-architecture.md) defines the [protected order](gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph). Keep these validation items open until clean installation and upgrade have both been tested on the selected builds.

- **[Connectivity Link](gitops/01-enterprise-ai-platform/governance/maas-operators/README.md#product-alignment)** — Show that the Operator check can complete before Core, then verify Kuadrant, TLS and policy enforcement after Core. Confirm a missing dependency or policy prevents exposure. Test invalid credentials and throttling with a restricted model. Record any recovery and recheck enforcement. See [3.6 known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes).
- **[Kueue](gitops/01-enterprise-ai-platform/infrastructure/compute/kueue/README.md#product-alignment)** — RHDP supplies cert-manager on the reference cluster. Verify its readiness before the external Operator and decide what to do if an environment lacks it. Confirm DSC activation, admission and single queue ownership after Core. Exercise a GPU job within quota and one exceeding quota. See [3.6 workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue).
- **Leader Worker Set** — [OpenShift AI 3.6 requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) list this Operator for llm-d. The [llm-d guide](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) calls it optional and needs it only when one server spans more than 8 accelerators. The owner deferred it in Task 005, because the first model uses one GPU. Decide who owns it before a model needs several nodes.

## RHDP validation

Verify the [reference environment](deployment/environments/rhdp-aws/README.md) on a fresh request, after a stop and restart, and on a replacement cluster. Confirm demo logins and retained data. Check whether RHDP also stops, restarts and removes project GPU instances. Record any separately managed resources before relying on cost savings. The [first review](deployment/environments/rhdp-aws/README.md#observed-state) found no GPU capacity. Check regional AWS quota. Close with a governed request and repeatable demo results.

The [preflight](deployment/environments/rhdp-aws/README.md#preflight) completed on the fresh RHDP cluster on 2026-12-23 with no blocking findings. It blocked bootstrap while ingress recovered from a restart on 2026-12-24, then returned the same result as before. Repeat it on a replacement cluster. Its GPU, Lightspeed and demo identity checks have only met an empty cluster, so confirm them live once each component exists. Leftover, conflicting and foreign installations are covered by synthetic tests alone. [ADR 0019](docs/decisions/0019-lightweight-demo-security.md) accepts the risk of credential interception when the demo API certificate is unverified. The live run reported this as information and passed the server and user guard.

## GitOps bootstrap

[Bootstrap](gitops/bootstrap/README.md) installed OpenShift GitOps on the reference cluster on 2026-12-24. A rerun changed nothing, preflight recognized the installation, and the functional test proved sync, tracking and self-healing. Repeat validation after an overnight stop, on a replacement cluster and with the first Operator upgrade. Remove this item once each step has evidence.

## AI Ops

[ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) gives the [AI Ops module](gitops/05-ai-ops/README.md) the complete OpenShift Lightspeed lifecycle. Installation has not started.

- **Provider installation** — The current cluster was ordered with Lightspeed but arrived without it. Confirm RHDP does not add it later. Close when a replacement ordered without Lightspeed passes preflight.
- **Ownership check** — Preflight accepts any Application in this repository under `gitops/05-ai-ops/`, because no component IDs exist yet. When they are approved, compare the exact Applications. Confirm tracking, destination and overlapping claims against a live Argo CD. Consider the same check for Platform Operators, which preflight reports only as tracked.
- **Product selection** — Lightspeed has no approved version or channel. Propose both with lifecycle evidence before writing manifests.
- **Model route** — Confirm that Lightspeed works with a model published through MaaS, including authentication, streaming, tool calls and usage attribution. Close with an attributed request and a denied user.
- **Data path** — Lightspeed sends chats and feedback to Red Hat while cluster telemetry is on. Decide whether synthetic prompts are a sufficient control.
- **Planned capabilities** — Agentic troubleshooting, the OpenShift MCP Server, the MCP Gateway and human-approved remediation each need an architecture review. Settle who owns the MCP Gateway and MCP Lifecycle Operator settings first, because Platform owns Connectivity Link and OpenShift AI.

## Demonstration evidence

The [modernization walkthrough](demos/README.md) is a presentation plan. Until the demos run, use the synthetic examples for discussion and label estimates as illustrative. The following items track evidence for the demos separately from Platform readiness.

| Area | Open question | Evidence needed to close |
| --- | --- | --- |
| [Enterprise AI Platform](gitops/01-enterprise-ai-platform/model-lifecycle/README.md) | Can a candidate be evaluated without exposing it to developers? | Show evaluator access, denied consumer access, blocked promotion on failure, human approval on success, controlled publication and recovery. |
| [AI Development Platform](demos/enterprise-development/README.md) | Does tuning improve the cost of an accepted change? | Repeat a fixed workload at comparable quality and concurrency. Report latency, tokens, GPU usage, allocation assumptions, cost and unsuccessful attempts. |
| [Data](demos/enterprise-rag/README.md) | Does retrieval honor revisions and permissions? | Trace citations to the current source, verify denied retrieval and revocation, then compare two settings on the same evaluation set. |
| [Agents](demos/enterprise-agents/README.md) | Can an operator reconstruct and constrain a delegated task? | Verify runtime support, isolation, separate identities, enforced tool denial, human review and revocation using synthetic inputs. |
| [AI Ops](demos/ai-ops/README.md) | Can an assistant speed up an investigation without gaining control? | Trace the evidence used, a refused write, a human decision, the verified result and its rollback. |
| Shared services | Can a second demo reuse the platform without disrupting the first? | Run RAG independently, add another profile and repeat the original checks. Verify shared Application identities and attributed usage. |

## Future comparison

**Hybrid infrastructure and provider choice** — Only the initial infrastructure example is described. For now, describe portability as a design goal. A comparison could replay the same synthetic task across approved locations or providers through MaaS. Before introducing a new target or data path, review [ADR 0003](docs/decisions/0003-governed-model-access.md) and obtain [owner approval](PROJECT.md#who-decides) for any architecture or trust change. Close with release evidence and a comparison of data destinations, policy enforcement, quality, latency and cost.
