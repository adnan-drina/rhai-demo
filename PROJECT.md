# Project charter and architecture

This is the authoritative guide to the approved architecture of **rhai-demo**. The [README](README.md) explains the demonstrations and implementation status. The [decision records](docs/decisions/) explain why the project works this way.

The project demonstrates how an enterprise can serve private models, connect them to authorized knowledge and govern agent actions on Red Hat OpenShift AI. Keep the scope focused on large language models and generative AI. Introduce a technology only when it serves an agreed use case.

## Ownership

| Area | Owns |
| --- | --- |
| [Enterprise AI Platform](gitops/01-enterprise-ai-platform/) | Mandatory GPU infrastructure, scheduling, identity, storage, OpenShift AI, serving, MaaS, monitoring, MLflow, shared evaluation and model lifecycle from onboarding to retirement |
| [AI Development Platform](gitops/02-ai-development-platform/) | Portal, workspaces, coding assistants, templates, CI/CD and modernization workflows |
| [Enterprise Data](gitops/03-enterprise-data/) | Private data processing, retrieval, customization, advanced evaluation and application guardrails |
| [Agentic AI](gitops/04-agentic-ai/) | Isolated execution, agent identities, access to tools, collaboration, evaluation and AgentOps |
| [AI Ops](gitops/05-ai-ops/) | Optional AI-assisted cluster operations, including the complete OpenShift Lightspeed lifecycle |
| [Demos](demos/) | One directory per scenario with its walkthrough, example code, fixtures and [demo-specific components](demos/README.md#deployable-examples) |
| [Profiles](deployment/profiles/) | Selection of components and their dependencies |
| [Environments](deployment/environments/rhdp-aws/README.md) | Provider inputs, ownership boundaries and lifecycle expectations |

“Platform” means Enterprise AI Platform. Deploy its [two profiles](gitops/01-enterprise-ai-platform/ARCHITECTURE.md#deployment-profiles) in order. `openshift-ai-foundation` ends with a private model that only administrators and automated checks can call. `models-as-a-service` opens governed access. Add only the capabilities the chosen scenario requires. Every consumer uses MaaS for model access. Each deployable component has one Argo CD Application and each managed resource has one owner. Profiles reuse components across demonstrations.

Platform owns [model evaluation and promotion](gitops/01-enterprise-ai-platform/model-lifecycle/README.md). Keep candidates restricted to evaluators through MaaS. Require passing evidence and explicit human approval of the model revision, serving configuration and intended use before consumers receive access.

## Current decisions

Each active ADR describes the current owner-approved decision on one subject. Git preserves earlier revisions. See [how to change a decision](#changing-a-decision).

- [0001 · Build on a shared Platform](docs/decisions/0001-platform-and-capability-areas.md)
- [0002 · Require GPU infrastructure](docs/decisions/0002-mandatory-gpu-infrastructure.md)
- [0003 · Route model consumption through MaaS](docs/decisions/0003-governed-model-access.md)
- [0004 · Keep demonstrations separate from reusable capabilities](docs/decisions/0004-separation-of-demos-and-capabilities.md)
- [0005 · Compose profiles from single-owner GitOps components](docs/decisions/0005-gitops-and-profiles.md)
- [0006 · Focus on generative AI](docs/decisions/0006-generative-ai-scope.md)
- [0007 · Reserve architectural decisions for the project owner](docs/decisions/0007-architectural-authority.md)
- [0008 · Kustomize-first GitOps delivery](docs/decisions/0008-kustomize-first-gitops.md)
- [0009 · Bash-first operational automation](docs/decisions/0009-bash-first-automation.md)
- [0010 · Shared, tool-independent agent harness](docs/decisions/0010-shared-agent-harness.md)
- [0011 · Red Hat product alignment and lifecycle management](docs/decisions/0011-red-hat-product-alignment-and-lifecycle-management.md)
- [0012 · Modular component and deployment contract](docs/decisions/0012-modular-component-and-deployment-contract.md)
- [0013 · Protect the Platform architecture and shared resource ownership](docs/decisions/0013-protected-platform-architecture.md)
- [0015 · Product version management and controlled upgrades](docs/decisions/0015-product-version-management-and-controlled-upgrades.md)
- [0016 · Demo environment ownership, reproducibility and lifecycle](docs/decisions/0016-demo-environment-ownership-and-lifecycle.md)
- [0017 · Git workflow and demo releases](docs/decisions/0017-git-workflow-and-demo-releases.md)
- [0018 · Pragmatic engineering and lightweight governance](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md)
- [0019 · Lightweight demo security](docs/decisions/0019-lightweight-demo-security.md)
- [0020 · Repository layout and component ownership](docs/decisions/0020-repository-layout-and-component-ownership.md)
- [0021 · Enterprise AI Platform and capability modules](docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

**Retired records** give no current guidance. Their numbers remain reserved. The next available number is 0024.

- [0014 · Order Platform Operators and readiness checks](docs/decisions/retired/0014-platform-operator-and-readiness-order.md), consolidated into 0013
- [0022 · Certificate verification on RHDP demo clusters](docs/decisions/retired/0022-rhdp-demo-certificate-verification.md), consolidated into 0019
- 0023, withdrawn into 0016 and 0021 before it had a file

## Component contract

Follow [ADR 0020](docs/decisions/0020-repository-layout-and-component-ownership.md) for the [numbered modules](gitops/README.md) and [deployment layout](deployment/README.md). Numbers are for navigation only. Keep reusable components in the numbered `gitops/` modules and [demo-specific components](demos/README.md#deployable-examples) with their demo. Everything required to understand, deploy, validate and operate a component belongs in its own directory, including its Argo CD Application.

Use [rhdp-aws](deployment/environments/rhdp-aws/README.md) as the primary validation environment. Keep provider details out of reusable components. Platform manages demo identities. AI Ops installs and operates Lightspeed, which consumes an approved model through MaaS after Platform readiness. Leave Lightspeed unchecked in the RHDP request.

Use [versions.yaml](versions.yaml) for approved product targets and channels. Follow [ADR 0013](docs/decisions/0013-protected-platform-architecture.md) for Operator prerequisites and post-Core verification. Confirm the complete release combination before deployment.

The [protected Platform architecture](gitops/01-enterprise-ai-platform/ARCHITECTURE.md) defines the mandatory inventory, ownership and dependency graph. Keep [operational evidence](gitops/01-enterprise-ai-platform/README.md) separate. Bootstrap GitOps first. Require all `openshift-ai-foundation` components, including GPUs, object storage and MLflow, to pass readiness before `models-as-a-service`. [Profiles](deployment/profiles/README.md) reuse approved models across capabilities.

Follow [ADR 0012](docs/decisions/0012-modular-component-and-deployment-contract.md) for stable component IDs, direct dependencies in `component.yaml` and shared Bash deployment and validation. Gate dependents on readiness and verify user outcomes separately.

Track each component’s alignment with release-specific Red Hat guidance throughout its lifecycle. Document every deviation and obtain explicit owner approval before implementing it. Pause the affected rollout while evidence or approval is missing.

Follow [ADR 0015](docs/decisions/0015-product-version-management-and-controlled-upgrades.md) for release changes. Keep product versions out of this charter, the Platform architecture and ADRs. A routine upgrade within the approved design requires owner approval and baseline review without a new ADR.

## Engineering principles

**[Governance serves delivery](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md).** Choose the simplest approach that meets the requirement. Add rules, tools or abstractions only for demonstrated needs or material risks. Avoid duplication and propose retiring controls that no longer earn their upkeep. Validate in proportion to risk and reuse evidence that still applies. Preserve owner authority, security and Red Hat alignment.

Before adding complexity, ask “Does this improve the demo, make it more reliable to operate or reduce future maintenance?”

**[Keep demo security lightweight](docs/decisions/0019-lightweight-demo-security.md).** Use documented product defaults and existing certificate services on RHDP. Under the RHDP exception, authenticated `oc` operations on the configured RHDP demo may skip API certificate verification. Keep the server and user guard active. Preserve governed model access, persona separation, data permissions and agent isolation.

Use the [platform lifecycle review](CONTRIBUTING.md#platform-lifecycle) for installation, operation, updates and removal. Red Hat determines support for a configuration. The owner chooses project scope and approves deviations. Keep work reproducible from Git, change only what the task requires and verify outcomes with evidence.

Follow the [Git workflow](CONTRIBUTING.md#git-workflow). Argo CD follows `main` during development and the exact commit of an approved, live-validated release tag for a repeatable demo.

## Who decides

The **project owner** is the human responsible for this repository. Only the owner can authorize a new architectural decision, amendment or retirement.

| Agents may proceed within the approved design | Obtain explicit owner approval first |
| --- | --- |
| Create temporary branches and commit validated local changes within scope | Merge into `main`, push to GitHub, create or publish release tags |
| Implement an approved capability, fix a bug or refactor within its boundary | Change scope, a principle, a module boundary or resource ownership |
| Use an existing dependency or compose already approved capabilities | Add a cross-module dependency, platform component or technology |
| Improve walkthroughs, tests and validation without changing requirements | Change a trust boundary, weaken a control or introduce an exception |
| Assess an upgrade and report compatibility and recovery options | Change the release catalog, product versions, channels or automatic update behavior |
| Review a design and propose alternatives in conversation | Change this charter, Platform architecture, decision records, agent rules, skills or enforcement mechanisms |

Approval applies to the specific change the owner authorized. A task assignment, silence, another agent’s recommendation or a passing check cannot authorize a different decision. Apply the same rule to changes made indirectly through manifests, scripts, profiles or documentation.

## Changing a decision

1. **Propose before editing.** In conversation, cite the affected decision and describe the problem, options, recommendation, affected consumers and how to verify the change. Continue independent work while the affected change waits.
2. **Confirm scope.** Use explicit owner approval already given for that exact change. Otherwise wait for the owner. If scope expands or concurrent work changes the assumptions, raise the difference before proceeding.
3. **Update the decision at its source.** Follow [ADR 0007](docs/decisions/0007-architectural-authority.md). Amend the existing ADR when a decision changes. Create a file under `docs/decisions/` only for a new subject. Move a retired record to `docs/decisions/retired/`. Keep the index above current. Include status, context, decision and consequences. Preserve the original acceptance date and record the latest owner approval date and a non-sensitive description of its scope.
4. **Align and verify.** Update affected guidance, implementation and checks. Report the approval scope, changed files and validation. If records and implementation disagree, surface the conflict to the owner.

See [AGENTS.md](AGENTS.md) for the local check. The local Git hook compares staged files with a baseline for this checkout. It protects `versions.yaml`, `PROJECT.md`, `gitops/01-enterprise-ai-platform/ARCHITECTURE.md`, every `AGENTS.md`, `docs/decisions/`, `.agents/`, the shared tool configuration, `.gitignore`, `CONTRIBUTING.md`, `env.example` and the cluster guard in `deployment/scripts/lib.sh`. It cannot verify a person's identity or detect design changes hidden in implementation code.

Run `python3 .agents/tools/check-governance.py` at the repository root before acceptance.

- **Full review** for the founding baseline, a fresh clone or a missing, invalid or untrusted baseline. Review every protected file, including the checker and untracked files. Use `--full-review` if you doubt the baseline. Verify removals against trusted history where available.
- **Incremental review** for later updates with a trusted baseline. Review the content and impact of every added, modified and removed protected file listed by the checker. Inspect staged and unstaged changes and read new files directly. The baseline stores hashes. Use the last accepted Git contents for comparison. If you cannot establish what changed, repeat the full review.

Only the owner runs the following command after reviewing the exact working copy. It records the entire protected set and installs the local hook.

```bash
python3 .agents/tools/check-governance.py --accept-reviewed
```

Stage the reviewed changes together and verify with `python3 .agents/tools/check-governance.py --staged`. Include all protected files in the first commit.
