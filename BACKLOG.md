# Open work and limitations

Record the affected capability, impact, workaround if any, and evidence needed to close each item. Keep credentials and cluster details out of this file.

- **Platform lifecycle** — Check [approved targets](versions.yaml) against [release evidence](gitops/01-enterprise-ai-platform/README.md#review-status). Channels are selected for the four cataloged Operators. The complete dependency combination remains unverified. Supporting Operators for GPUs, storage, observability and Leader Worker Set have no approved target yet. Before the first deployment, record the Git pins, matching Red Hat documentation, compatibility evidence and recovery procedure using the [lifecycle review](CONTRIBUTING.md#platform-lifecycle). Close after validating the installation and user-visible checks.
- **Governance** — The local commit hook detects drift within one checkout. It cannot authenticate the reviewer. The public GitHub remote now exists and `main` has no branch protection or ruleset. Decide on shared enforcement. Verify an unapproved governance change cannot merge before closing.

## Platform ordering

[ADR 0014](docs/decisions/0014-platform-operator-and-readiness-order.md) corrects the [protected order](gitops/01-enterprise-ai-platform/ARCHITECTURE.md#dependency-graph). Keep these validation items open until clean installation and upgrade have both been tested on the selected builds.

- **[Connectivity Link](gitops/01-enterprise-ai-platform/governance/maas-operators/README.md#product-alignment)** — Show that the Operator check can complete before Core, then verify Kuadrant, TLS and policy enforcement after Core. Confirm a missing dependency or policy prevents exposure. Test invalid credentials and throttling with a restricted model. Record any recovery and recheck enforcement. See [3.6 known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes).
- **[Kueue](gitops/01-enterprise-ai-platform/infrastructure/compute/kueue/README.md#product-alignment)** — RHDP supplies cert-manager on the reference cluster. Verify its readiness before the external Operator and decide what to do if an environment lacks it. Confirm DSC activation, admission and single queue ownership after Core. Exercise a GPU job within quota and one exceeding quota. See [3.6 workload management](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue).
- **Leader Worker Set** — [OpenShift AI 3.6 requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) list this Operator for llm-d. None of the 15 components owns it. The owner deferred the ownership decision until a model and GPU layout are chosen. Then confirm whether that topology needs it and settle ownership before enabling llm-d.

## RHDP validation

Verify the [reference environment](deployment/environments/rhdp-aws/README.md) on a fresh request, after a stop and restart, and on a replacement cluster. Confirm demo logins and retained data. Check whether RHDP also stops, restarts and removes project GPU instances. Record any separately managed resources before relying on cost savings. The [first review](deployment/environments/rhdp-aws/README.md#observed-state) found no GPU capacity and no Lightspeed installation, although Lightspeed was selected in the order. Resolve the missing installation with RHDP and check regional AWS quota. Confirm Lightspeed ownership, installed release and supported MaaS integration before adoption. Close with a governed request and repeatable demo results.

## Demonstration evidence

The [modernization walkthrough](demos/README.md) is a presentation plan. Until the demos run, use the synthetic examples for discussion and label estimates as illustrative. The following items track evidence for the demos separately from Platform readiness.

| Area | Open question | Evidence needed to close |
| --- | --- | --- |
| [Enterprise AI Platform](gitops/01-enterprise-ai-platform/model-lifecycle/README.md) | Can a candidate be evaluated without exposing it to developers? | Show evaluator access, denied consumer access, blocked promotion on failure, human approval on success, controlled publication and recovery. |
| [AI Development Platform](demos/enterprise-development/README.md) | Does tuning improve the cost of an accepted change? | Repeat a fixed workload at comparable quality and concurrency. Report latency, tokens, GPU usage, allocation assumptions, cost and unsuccessful attempts. |
| [Data](demos/enterprise-rag/README.md) | Does retrieval honor revisions and permissions? | Trace citations to the current source, verify denied retrieval and revocation, then compare two settings on the same evaluation set. |
| [Agents](demos/enterprise-agents/README.md) | Can an operator reconstruct and constrain a delegated task? | Verify runtime support, isolation, separate identities, enforced tool denial, human review and revocation using synthetic inputs. |
| Shared services | Can a second demo reuse the platform without disrupting the first? | Run RAG independently, add another profile and repeat the original checks. Verify shared Application identities and attributed usage. |

## Future comparison

**Hybrid infrastructure and provider choice** — Only the initial infrastructure example is described. For now, describe portability as a design goal. A comparison could replay the same synthetic task across approved locations or providers through MaaS. Before introducing a new target or data path, review [ADR 0003](docs/decisions/0003-governed-model-access.md) and obtain [owner approval](PROJECT.md#who-decides) for any architecture or trust change. Close with release evidence and a comparison of data destinations, policy enforcement, quality, latency and cost.
