# Project charter and architecture

This is the authoritative guide to the approved architecture of **rhai-demo**. The [README](README.md) explains the demonstrations and implementation status. The [decision records](docs/decisions/) explain why the project works this way.

The project demonstrates how an enterprise can serve private models, connect them to authorized knowledge and govern agent actions on Red Hat OpenShift AI. Keep the scope focused on large language models and generative AI. Introduce a technology only when it serves an agreed use case.

## Architecture in brief

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

[ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) defines two layers and what each part owns.

- **Platform** — Enterprise AI Platform is mandatory. It supplies the GPU infrastructure and the shared services, and it already includes the first solution, integrated model inference.
- **Solutions** — AI Development Platform, Enterprise Data, Agentic AI and AI Ops build on the Platform. Select each one by itself. None requires another.

[Bootstrap](deployment/bootstrap/README.md) sets up the GitOps infrastructure for both layers and has its own lifecycle. A [demo](demos/README.md) shows one or more solutions and keeps what only it needs. No solution requires a demo.

Platform has two [profiles](gitops/platform/ARCHITECTURE.md#deployment-stages), which together deliver governed inference. `openshift-ai-foundation` ends with a private model that administrators can discover and try in a Playground. Only they and automated checks can call it. `models-as-a-service` opens governed access, once Foundation is ready and validated. Every solution uses MaaS for model access. The [Platform guide](gitops/platform/README.md#review-status) shows how much of this exists today.

Platform provides the shared evaluation services, qualifies every model and decides about its [promotion](gitops/platform/models/README.md#model-lifecycle). Enterprise Data owns [advanced evaluation](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) and reuses those services. Candidates stay restricted to evaluators through MaaS until a person approves the model revision, serving configuration and intended use.

Independent [components](docs/decisions/0012-modular-component-and-deployment-contract.md) make up every deployment. Each has one Argo CD Application, and each managed resource has one owner. RHDP supplies the [reference environment](deployment/environments/rhdp-aws/README.md).

## Authoritative sources

Each subject has one source. Other documents summarize it in a sentence and link to it. If two disagree, the source below counts. Report the conflict.

| Subject | Source |
| --- | --- |
| Project purpose and decision rights | This document |
| Enduring architectural decisions | The [decision records](#current-decisions) |
| Platform, solutions and what each owns | [ADR 0021](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) |
| Repository boundaries | [ADR 0020](docs/decisions/0020-repository-layout-and-component-ownership.md) |
| Component contract | [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md) |
| Platform stages, product capabilities, component inventory, resource ownership, dependency graph and readiness | [Platform architecture](gitops/platform/ARCHITECTURE.md) |
| Introduction to the Platform, with navigation and first steps | [Platform guide](gitops/platform/README.md) |
| Product versions, channels and builds | The Subscriptions and pinned images in Git, under [ADR 0015](docs/decisions/0015-product-version-management-and-controlled-upgrades.md) |
| Implementation, configuration, product alignment, deviations, lifecycle and evidence of a component | Its README |
| Deployment procedures, the command interface and automation conventions | [deployment/README.md](deployment/README.md) |
| Contributor workflow, lifecycle review and validation | [CONTRIBUTING.md](CONTRIBUTING.md) |
| Component authoring and file placement | [gitops/README.md](gitops/README.md#place-a-component) |
| Demonstration structure | [demos/README.md](demos/README.md) |
| Demonstration procedure and what users could see in it | The walkthrough of the demo |
| Mandatory behavior of agents, and which guide they read | [AGENTS.md](AGENTS.md), the only instruction file |
| Outstanding work, unresolved decisions and known limitations | [BACKLOG.md](BACKLOG.md) |

A guide may explain how a decision is carried out. It never changes or relaxes one, and it is never the only place of a mandatory rule.

## Current decisions

Each active ADR describes the current owner-approved decision on one subject. Git preserves earlier revisions. See [how to change a decision](#changing-a-decision).

- [0002 · Require GPU infrastructure](docs/decisions/0002-mandatory-gpu-infrastructure.md)
- [0003 · Route model consumption through MaaS](docs/decisions/0003-governed-model-access.md)
- [0006 · Focus on generative AI](docs/decisions/0006-generative-ai-scope.md)
- [0007 · Reserve architectural decisions for the project owner](docs/decisions/0007-architectural-authority.md)
- [0008 · Kustomize-first GitOps delivery](docs/decisions/0008-kustomize-first-gitops.md)
- [0009 · Bash-first operational automation](docs/decisions/0009-bash-first-automation.md)
- [0010 · Shared, tool-independent agent harness](docs/decisions/0010-shared-agent-harness.md)
- [0011 · Red Hat product alignment and lifecycle management](docs/decisions/0011-red-hat-product-alignment-and-lifecycle-management.md)
- [0012 · Modular component and deployment contract](docs/decisions/0012-modular-component-and-deployment-contract.md)
- [0013 · Protect the Platform architecture and shared resource ownership](docs/decisions/0013-protected-platform-architecture.md)
- [0015 · Product lifecycle and version management through GitOps](docs/decisions/0015-product-version-management-and-controlled-upgrades.md)
- [0016 · Demo environment ownership, reproducibility and lifecycle](docs/decisions/0016-demo-environment-ownership-and-lifecycle.md)
- [0017 · Git workflow and demo releases](docs/decisions/0017-git-workflow-and-demo-releases.md)
- [0018 · Pragmatic engineering and lightweight governance](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md)
- [0019 · Lightweight demo security](docs/decisions/0019-lightweight-demo-security.md)
- [0020 · Repository layout and component ownership](docs/decisions/0020-repository-layout-and-component-ownership.md)
- [0021 · Enterprise AI Platform and independently deployable solutions](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)
- [0024 · Prefer supported native capabilities](docs/decisions/0024-prefer-supported-native-capabilities.md)

**Retired records** give no current guidance. Their numbers remain reserved. The next available number is 0025.

- [0001 · Build on a shared Platform](docs/decisions/retired/0001-platform-and-capability-areas.md), consolidated into 0021
- [0004 · Keep demonstrations separate from reusable capabilities](docs/decisions/retired/0004-separation-of-demos-and-capabilities.md), consolidated into 0020
- [0005 · Compose profiles from single-owner GitOps components](docs/decisions/retired/0005-gitops-and-profiles.md), consolidated into 0012
- [0014 · Order Platform Operators and readiness checks](docs/decisions/retired/0014-platform-operator-and-readiness-order.md), consolidated into 0013
- [0022 · Certificate verification on RHDP demo clusters](docs/decisions/retired/0022-rhdp-demo-certificate-verification.md), consolidated into 0019
- 0023, withdrawn into 0016 and 0021 before it had a file

## Engineering principles

**[Prefer supported native capabilities](docs/decisions/0024-prefer-supported-native-capabilities.md).** An experienced OpenShift administrator should recognize how this project works. Start with Red Hat recommendations, then native product capabilities, then established community practices. Build something of our own only for a requirement that these cannot meet, and reconsider it at every upgrade.

**[Governance serves delivery](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md).** Choose the simplest approach that meets the requirement. Keep decisions separate from implementation. Add rules, tools or abstractions only for demonstrated needs or material risks. Avoid duplication and propose retiring controls that no longer earn their upkeep. Preserve owner authority, security and Red Hat alignment.

**[Validate on the real products](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md).** Validate Red Hat products using official product documentation and actual product deployments. Do not build or maintain project-specific simulations of product behavior. Keep verification proportional to the needs of a demonstration environment.

Before adding complexity, ask “Does this improve the demo, make it more reliable to operate or reduce future maintenance?”

**[Keep demo security lightweight](docs/decisions/0019-lightweight-demo-security.md).** Use documented product defaults and existing certificate services on RHDP. Under the RHDP exception, authenticated `oc` operations on the configured RHDP demo may skip API certificate verification. Keep the server and user guard active. Preserve governed model access, persona separation, data permissions and agent isolation.

Use the [platform lifecycle review](CONTRIBUTING.md#platform-lifecycle) for installation, operation, updates and removal. Red Hat determines support for a configuration. The owner chooses project scope and approves [deviations](CONTRIBUTING.md#component-documentation) before they are implemented. A routine upgrade within the approved design needs [owner approval](docs/decisions/0015-product-version-management-and-controlled-upgrades.md) and no new ADR. Keep work reproducible from Git, change only what the task requires and verify outcomes with evidence.

Follow the [Git workflow](CONTRIBUTING.md#git-workflow). Argo CD follows `main` during development and the exact commit of an approved, live-validated release tag for a repeatable demo. [ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md) governs every other revision.

## Who decides

The **project owner** is the human responsible for this repository. Only the owner can authorize a new architectural decision, amendment or retirement.

| Agents may proceed within the approved design | Obtain explicit owner approval first |
| --- | --- |
| Create temporary branches and commit validated local changes within scope | Merge into `main` or push to GitHub, unless an approved task names it. Create or publish release tags |
| Implement an approved capability, fix a bug or refactor within its boundary | Adopt a product capability, change a [capability decision](gitops/platform/ARCHITECTURE.md#product-capabilities) or use a preview. Change scope, a principle, the boundary of the Platform or a solution, or resource ownership |
| Use an existing dependency or compose already approved capabilities | Add a solution, a dependency between solutions, a platform component or a technology |
| Improve walkthroughs, live checks and functional tests without changing requirements | Change a trust boundary, weaken a control or introduce an exception |
| Assess an upgrade and report compatibility and recovery options | Change the OpenShift release, product versions, channels or automatic update behavior |
| Review a design and propose alternatives in conversation | Change this charter, Platform architecture, decision records, agent rules, skills or enforcement mechanisms |

Approval applies to the specific change the owner authorized. A task assignment, silence, another agent’s recommendation or a passing check cannot authorize a different decision. Apply the same rule to changes made indirectly through manifests, scripts, profiles or documentation.

## Changing a decision

1. **Propose before editing.** In conversation, cite the affected decision and describe the problem, options, recommendation, affected consumers and how to verify the change. Continue independent work while the affected change waits.
2. **Confirm scope.** Use explicit owner approval already given for that exact change. Otherwise wait for the owner. If scope expands or concurrent work changes the assumptions, raise the difference before proceeding.
3. **Update the decision at its source.** Follow [ADR 0007](docs/decisions/0007-architectural-authority.md). Amend or consolidate an existing ADR when a decision changes. Create a file under `docs/decisions/` only for a new subject. Move a retired record to `docs/decisions/retired/`. Keep the index above current. Include status, context, decision and consequences. Preserve the original acceptance date and record the latest owner approval date and a non-sensitive description of its scope.
4. **Align and verify.** Update affected guidance, implementation and checks. Report the approval scope, changed files and validation. If records and implementation disagree, surface the conflict to the owner.

See [AGENTS.md](AGENTS.md) for the local check. The local Git hook compares staged files with one baseline, which all worktrees of the repository share. It protects `PROJECT.md`, `gitops/platform/ARCHITECTURE.md`, `AGENTS.md` and any other agent instruction file that appears, `docs/decisions/`, `.agents/`, the tool configuration, `.gitignore`, `CONTRIBUTING.md`, `env.example` and the cluster guard in `deployment/lib/guard.sh`. It cannot verify a person's identity or detect design changes hidden in implementation code.

Run `python3 .agents/tools/check-governance.py` at the repository root before acceptance.

- **Full review** for the founding baseline, a new clone or a missing, invalid or untrusted baseline. Review every protected file, including the checker and untracked files. Use `--full-review` if you doubt the baseline. Verify removals against trusted history where available.
- **Incremental review** for later updates with a trusted baseline. Review the content and impact of every added, modified and removed protected file listed by the checker. Inspect staged and unstaged changes and read new files directly. The baseline stores hashes. Use the last accepted Git contents for comparison. If you cannot establish what changed, repeat the full review.

Only the owner runs the following command, in the primary checkout, after reviewing the exact working copy. It records the entire protected set and installs the local hook.

```bash
python3 .agents/tools/check-governance.py --accept-reviewed
```

Stage the reviewed changes together and verify with `python3 .agents/tools/check-governance.py --staged`. Include all protected files in the first commit.
