# Project charter

This is the authoritative guide to the purpose, the architecture and the decision rights of **rhai-demo**. The [project introduction](../README.md) presents it to an audience.

## Purpose

The project demonstrates how an enterprise can serve private models, connect them to authorized knowledge and govern agent actions on Red Hat OpenShift AI. Keep the scope focused on [large language models and generative AI](decisions/0021-enterprise-ai-platform-and-capability-modules.md#project-scope). Introduce a technology only when it serves an agreed use case.

An experienced OpenShift administrator should recognize how this project works. Four decisions shape it: [prefer supported native capabilities](decisions/0024-prefer-supported-native-capabilities.md), [let governance serve delivery and validate on the real products](decisions/0018-pragmatic-engineering-and-lightweight-governance.md), [keep demo security lightweight](decisions/0019-lightweight-demo-security.md) and [stay aligned with Red Hat](decisions/0015-product-version-management-and-controlled-upgrades.md). [CONTRIBUTING.md](../CONTRIBUTING.md) turns them into daily work.

## Architecture at a glance

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

[ADR 0021](decisions/0021-enterprise-ai-platform-and-capability-modules.md) defines two layers and what each part owns.

- **Platform** — Enterprise AI Platform is mandatory. It supplies the GPU infrastructure and the shared services, and it already includes the first solution, integrated model inference.
- **Solutions** — AI Development Platform, Enterprise Data, Agentic AI and AI Ops build on the Platform. Select each one by itself. None requires another.

[Bootstrap](../deployment/bootstrap/README.md) sets up the GitOps infrastructure for both layers and has its own lifecycle. A [demo](../demos/README.md) shows one or more solutions and keeps what only it needs. No solution requires a demo.

Platform has two [profiles](../gitops/platform/ARCHITECTURE.md#deployment-stages), which together deliver governed inference. `openshift-ai-foundation` ends with a private model that administrators can discover and try in a Playground. Only they and automated checks can call it. `models-as-a-service` opens governed access, once Foundation is ready and validated. Every solution uses MaaS for model access. The [Platform guide](../gitops/platform/README.md#acceptance-and-known-limitations) shows how much of this exists today.

Platform provides the shared evaluation services, qualifies every model and decides about its [promotion](../gitops/platform/models/README.md#model-lifecycle). Enterprise Data owns [advanced evaluation](decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation) and reuses those services. Candidates stay restricted to evaluators through MaaS until a person approves the model revision, serving configuration and intended use.

Independent [components](decisions/0012-modular-component-and-deployment-contract.md) make up every deployment. Each has one Argo CD Application, and each managed resource has one owner. RHDP supplies the [reference environment](../deployment/environments/rhdp-aws/README.md).

## Authoritative sources

Each subject has one source. Other documents summarize it in a sentence and link to it. If two disagree, the source below counts. Report the conflict.

| Subject | Source |
| --- | --- |
| Project purpose and [decision rights](#who-decides) | This document |
| Introduction for an audience | [Root README](../README.md) |
| Enduring architectural decisions | The [decision records](#current-decisions) |
| Project scope, Platform, solutions and what each owns | [ADR 0021](decisions/0021-enterprise-ai-platform-and-capability-modules.md) |
| Repository layout and the place of each document | [ADR 0020](decisions/0020-repository-layout-and-component-ownership.md) |
| Shared live environment, its lifecycle and operating windows | [ADR 0016](decisions/0016-demo-environment-ownership-and-lifecycle.md) |
| Model access, qualification, promotion and accounting exceptions | [ADR 0003](decisions/0003-governed-model-access.md) |
| Component contract | [ADR 0012](decisions/0012-modular-component-and-deployment-contract.md) |
| Platform stages, product capabilities, component inventory, resource ownership, dependency graph and readiness | [Platform architecture](../gitops/platform/ARCHITECTURE.md) |
| Introduction to the Platform, with navigation and first steps | [Platform guide](../gitops/platform/README.md) |
| Product versions, channels and builds | The Subscriptions and pinned images in Git, under [ADR 0015](decisions/0015-product-version-management-and-controlled-upgrades.md) |
| Implementation, configuration, product alignment, deviations, lifecycle and evidence of a component | Its README |
| Deployment procedures, the command interface and automation conventions | [deployment/README.md](../deployment/README.md) |
| Contributor workflow, lifecycle review and validation | [CONTRIBUTING.md](../CONTRIBUTING.md) |
| Component authoring and file placement | [gitops/README.md](../gitops/README.md#place-a-component) |
| Walkthrough catalog, presentation and visuals | [demos/README.md](../demos/README.md) |
| Demonstration procedure and what users could see in it | The walkthrough of the demo |
| Mandatory behavior of coding agents, and which guide they read | [AGENTS.md](../AGENTS.md), the only instruction file |
| Outstanding work, unresolved decisions and known limitations | [docs/BACKLOG.md](BACKLOG.md) |

A guide may explain how a decision is carried out. It never changes or relaxes one, and it is never the only place of a mandatory rule.

## Who decides

The **project owner** is the human responsible for this repository. The owner delegates authority and manages by exception. Contributors complete their work independently, by hand or with AI assistants. The owner decides what only the owner can decide. This table is the only list of decision rights. Where another document names an approval, it applies a category of this table and never adds one.

- **Autonomous** — Decide, implement and report.
- **Delegated** — The owner agrees once, for an assignment or an operating window. Nobody asks again for its steps.
- **Reserved** — The owner decides explicitly, before the work starts.

| Subject | Autonomous | Delegated | Reserved |
| --- | --- | --- | --- |
| **Scope and architecture** | Implement approved capabilities. Choose among supported patterns. Make routine configuration and engineering decisions. | Investigate, design and implement an agreed objective | New project scope, solutions and significant architectural changes. New technologies, capabilities and previews. Architectural exceptions |
| **Quality and documentation** | Fix defects, simplify code and remove unnecessary mechanisms. Improve existing validation, documentation and walkthroughs. | Correct defects within the objective and repeat the deployment | |
| **Git** | Commit validated changes locally. Publish [routine documentation](decisions/0017-git-workflow-and-demo-releases.md#who-may-publish). | Merge and publish the implementation | Release tags |
| **Live environment** | Investigate read-only, troubleshoot and coordinate with others | Deploy and verify the live outcome. In an [operating window](decisions/0016-demo-environment-ownership-and-lifecycle.md#operating-window): start and stop the environment, GPUs and models, and carry out routine recovery | Destructive or irreversible operations |
| **Product versions** | Assess an upgrade and report compatibility and recovery | Carry out a version change that the owner approved | Material upgrades. Changes to approved lifecycle policies |
| **Models** | Prepare and review evidence | Run an agreed evaluation | Promotion. More authorized audiences |
| **Spending** | | Within the agreed limits | Outside them |
| **Ownership and security** | Work within the existing boundaries | | Changes to resource ownership, trust boundaries or security controls |
| **Governance** | Propose changes | | This charter, the Platform architecture, decision records, agent rules, skills and enforcement |

**An assignment covers the whole way to its outcome**: investigation, design, implementation, validation, commit, merge, publication, deployment, live verification, corrections and documentation. The owner can end it earlier, for example with a result for review. If the end or the spending is unclear, ask once, at the start.

- **Failures do not end it.** Ordinary failures and corrections within scope stay covered.
- **It never grows by itself.** Reserved decisions and more spending need the owner, also when they come up on the way or indirectly through manifests, scripts, profiles or documentation.
- **It comes from the owner.** Silence, a recommendation, the approval of an AI assistant or a passing check authorizes nothing. Permission prompts of a tool still apply.

## Changing a decision

For decisions that are [reserved for the owner](#who-decides):

1. **Propose before editing.** In conversation, cite the affected decision and describe the problem, options, recommendation, affected consumers and how to verify the change. Continue independent work while the affected change waits.
2. **Confirm scope.** Use explicit owner approval already given for that exact change. Otherwise wait for the owner. If scope expands or concurrent work changes the assumptions, raise the difference before proceeding.
3. **Update the decision at its source.** Follow [ADR 0007](decisions/0007-architectural-authority.md). Amend or consolidate an existing ADR when a decision changes. Create a file under `docs/decisions/` only for a new subject. Move a retired record to `docs/decisions/retired/`. Keep the [index](#current-decisions) current. Include status, context, decision and consequences. Preserve the original acceptance date and record the latest owner approval date and a non-sensitive description of its scope.
4. **Align and verify.** Update affected guidance, implementation and checks. Report the approval scope, changed files and validation. If records and implementation disagree, surface the conflict to the owner.

See [AGENTS.md](../AGENTS.md) for the local check. The local Git hook compares staged files with one baseline, which all worktrees of the repository share. It protects:

- this charter, `docs/README.md`, the decision records in `docs/decisions/` and `gitops/platform/ARCHITECTURE.md`
- `AGENTS.md`, and any other agent instruction file that appears
- `.agents/`, except the two skills for writing
- the tool configuration, `.gitignore` and the cluster guard in `deployment/lib/guard.sh`

The hook cannot verify a person's identity or detect design changes hidden in implementation code.

Run `python3 .agents/tools/check-governance.py` at the repository root before acceptance.

- **Full review** for a new clone or a missing, invalid or untrusted baseline. Review every protected file, including the checker and untracked files. Use `--full-review` if you doubt the baseline. Verify removals against trusted history where available.
- **Incremental review** for later updates with a trusted baseline. Review the content and impact of every added, modified and removed protected file listed by the checker. Inspect staged and unstaged changes and read new files directly. The baseline stores hashes. Use the last accepted Git contents for comparison. If you cannot establish what changed, repeat the full review.

Only the owner runs the following command, in the primary checkout, after reviewing the exact working copy. It records the entire protected set and installs the local hook.

```bash
python3 .agents/tools/check-governance.py --accept-reviewed
```

Stage the reviewed changes together and verify with `python3 .agents/tools/check-governance.py --staged`.

## Current decisions

Each active ADR describes the current owner-approved decision on one subject. Git preserves earlier revisions. See [how to change a decision](#changing-a-decision).

**Project and engineering principles**

- [0007 · Reserve architectural decisions for the project owner](decisions/0007-architectural-authority.md)
- [0018 · Pragmatic engineering and lightweight governance](decisions/0018-pragmatic-engineering-and-lightweight-governance.md)
- [0019 · Lightweight demo security](decisions/0019-lightweight-demo-security.md)
- [0024 · Prefer supported native capabilities](decisions/0024-prefer-supported-native-capabilities.md)

**Architecture and delivery**

- [0008 · Kustomize-first GitOps delivery](decisions/0008-kustomize-first-gitops.md)
- [0009 · Bash-first operational automation](decisions/0009-bash-first-automation.md)
- [0012 · Modular component and deployment contract](decisions/0012-modular-component-and-deployment-contract.md)
- [0013 · Protect the Platform architecture and shared resource ownership](decisions/0013-protected-platform-architecture.md)
- [0020 · Repository layout and component ownership](decisions/0020-repository-layout-and-component-ownership.md)
- [0021 · Enterprise AI Platform, project scope and solution boundaries](decisions/0021-enterprise-ai-platform-and-capability-modules.md)

**Product and model lifecycle**

- [0003 · Governed model access, qualification and promotion](decisions/0003-governed-model-access.md)
- [0015 · Product alignment, version management and lifecycle](decisions/0015-product-version-management-and-controlled-upgrades.md)

**Operations and collaboration**

- [0010 · Shared, tool-independent agent harness](decisions/0010-shared-agent-harness.md)
- [0016 · Demo environment ownership, reproducibility and lifecycle](decisions/0016-demo-environment-ownership-and-lifecycle.md)
- [0017 · Git workflow and demo releases](decisions/0017-git-workflow-and-demo-releases.md)

**Retired records** give no current guidance. Their numbers remain reserved. The next available number is 0025.

- [0001 · Build on a shared Platform](decisions/retired/0001-platform-and-capability-areas.md), consolidated into 0021
- [0002 · Require GPU infrastructure](decisions/retired/0002-mandatory-gpu-infrastructure.md), consolidated into 0021
- [0004 · Keep demonstrations separate from reusable capabilities](decisions/retired/0004-separation-of-demos-and-capabilities.md), consolidated into 0020
- [0005 · Compose profiles from single-owner GitOps components](decisions/retired/0005-gitops-and-profiles.md), consolidated into 0012
- [0006 · Focus on generative AI](decisions/retired/0006-generative-ai-scope.md), consolidated into 0021 and 0015
- [0011 · Red Hat product alignment and lifecycle management](decisions/retired/0011-red-hat-product-alignment-and-lifecycle-management.md), consolidated into 0015
- [0014 · Order Platform Operators and readiness checks](decisions/retired/0014-platform-operator-and-readiness-order.md), consolidated into 0013
- [0022 · Certificate verification on RHDP demo clusters](decisions/retired/0022-rhdp-demo-certificate-verification.md), consolidated into 0019
- 0023, withdrawn into 0016 and 0021 before it had a file
