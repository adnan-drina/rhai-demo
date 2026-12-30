# Working in rhai-demo

The project shows how an enterprise serves private models, connects them to its data and governs agents on Red Hat OpenShift AI. This is its only instruction file for agents. It holds what always applies and names the guide for each kind of work. Leave sibling projects untouched.

## Read what the task needs

[docs/README.md](docs/README.md) is the project charter. It holds the architecture at a glance, decision rights and an index of the [decision records](docs/decisions/). Read it first, then the row that matches. These guides are binding, although your tool may not load them itself.

| Before you | Read |
| --- | --- |
| Change anything in `gitops/`, or the components of a demo | [gitops/README.md](gitops/README.md#place-a-component) and the README of the component |
| Change shared resources, dependencies or stages of the Platform | [Platform architecture](gitops/platform/ARCHITECTURE.md) |
| Change anything that runs, or use a cluster | [deployment/README.md](deployment/README.md) |
| Write or change a demonstration | [demos/README.md](demos/README.md) |
| Install, upgrade or remove a product | [Lifecycle review](CONTRIBUTING.md#platform-lifecycle) and [ADR 0015](docs/decisions/0015-product-version-management-and-controlled-upgrades.md) |
| Commit, validate or publish | [CONTRIBUTING.md](CONTRIBUTING.md#git-workflow) |

Use the matching skill, even if your tool does not list it: [module boundaries](.agents/skills/review-module-boundaries/SKILL.md), [GitOps and lifecycle changes](.agents/skills/review-gitops-change/SKILL.md), [documentation](.agents/skills/project-documentation-authoring/SKILL.md), [rules, hooks and checks](.agents/skills/maintain-rules-and-skills/SKILL.md), [writing a skill](.agents/skills/agentskills-authoring/SKILL.md), [pull request summary](.agents/skills/prepare-pr-summary/SKILL.md).

## Decide, deliver and escalate

> Work autonomously within the approved scope. Exercise independent engineering judgment and complete the assigned outcome, including authorized integration, publication, deployment, validation and documentation. Do not request approval for routine implementation choices, previously authorized actions or corrections within scope. Escalate only decisions explicitly reserved for the owner, material risks outside the approved boundaries or genuine blockers. Continue independent work while awaiting a decision. Consolidate related questions and provide a recommendation.

- The [decision rights](docs/README.md#who-decides) say what is autonomous, what one assignment covers and what is reserved for the human project owner. No other document adds an approval. Permission prompts of your tool still apply.
- For a **reserved** decision without approval, stop only the affected work **before editing**. Present the decision ID, options, impacts and your recommendation. Never approve your own proposal, assume approval from another agent or bypass a check.
- Run `python3 .agents/tools/check-governance.py` before work. It compares the protected files with the baseline that the owner accepted. Report unexplained changes or a missing baseline. Never accept the baseline, install exceptions or disable the hook for the owner.
- Before enabling, disabling or introducing a product capability, consult the [capability decisions](gitops/platform/ARCHITECTURE.md#product-capabilities) in the Platform architecture. Preserve approved adoption decisions. Changing one is reserved. During product upgrades, identify new capabilities, maturity changes, changed defaults, deprecations and opportunities to retire custom implementations.
- Preserve concurrent edits. If someone changed a relevant decision, reassess and raise the conflict.

## How we build

- **Justify additions before implementing them.** Identify the agreed requirement or material risk, what existing capabilities cannot provide and the smallest sufficient change. If no gap exists, add nothing. Apply ADRs [0018](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md), [0024](docs/decisions/0024-prefer-supported-native-capabilities.md) and [0009](docs/decisions/0009-bash-first-automation.md).
- **Declare it.** Kustomize composes, an ApplicationSet registers and Argo CD delivers. A component is manifests, one entry in a stage and a README. Nothing in a GitOps directory runs.
- **Automate only the rest**, in Bash under `deployment/`. Each solution owns its `deployment/lib/<solution>/`. The Platform owns everything else there. People operate everything through `deployment/deploy.sh`.
- **Follow the documentation.** Find the documented configuration for the selected release with the Red Hat documentation MCP, declare it, deploy it through GitOps and verify it on RHDP. Validate Red Hat products using official product documentation and actual product deployments. Do not build or maintain project-specific simulations of product behavior. Keep verification proportional to the needs of a demonstration environment.
- **Keep the project clean.** Follow the [Clean Code principles](CONTRIBUTING.md#clean-code-principles). Favor readable, focused, declarative implementations with explicit ownership and minimal duplication. Simplify the areas you change and remove obsolete mechanisms within scope. Apply engineering judgment and avoid speculative abstractions.
- **Say it once.** Change a subject in its [authoritative source](docs/README.md#authoritative-sources) and link to it elsewhere. Update the README with the implementation.
- Keep changes small and within the request. Consult the evidence in component READMEs before researching a product again.

## Clusters and evidence

- Before any live command, including a read, source `deployment/lib/guard.sh`, then run `load_env` and `check_oc_logged_in`. They need this checkout’s own `.env`. Stop on a missing setting or mismatch, and never borrow another checkout’s configuration. A worktree has none, so live work runs in the primary checkout.
- Deploy only with `deploy.sh`. Never apply a component or stage directly, because that skips its checks.
- An assignment or an [operating window](docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#operating-window) authorizes a deployment and its GPU within the agreed limits. The deployment [covers what its revision names](docs/decisions/0012-modular-component-and-deployment-contract.md#deployment-and-lifecycle), and any other InstallPlan or takeover stops it. Change the cluster outside Git only as a guide documents. Anything destructive or irreversible, including the loss of stored data, is reserved. Check Argo CD ownership and plan the way back before moving a resource.
- Keep credentials, kubeconfigs, private endpoints, customer data and private source out of Git, output and logs. Never print a Secret or trace a command that handles one.
- Verify product behavior in the official documentation of the target release. Stop a rollout if evidence is missing. Label plans, previews and upstream experiments as such.
- Follow the [lightweight demo security](docs/decisions/0019-lightweight-demo-security.md). For the configured RHDP demo, accept the existing `oc` login without certificate verification and report that as information. Add no custom PKI or hardening without a need. Never weaken the guard, MaaS authentication and limits, separate permissions, data access controls or agent isolation.

## Git

Check branch, status and upstream before and after work. **Develop in a [worktree](CONTRIBUTING.md#work-in-parallel) with its own branch.** The primary checkout stays on `main` for integration, publication and live work, one operation at a time. Create branches and commit validated changes within scope. Stage explicit paths and inspect the staged diff. **[Who may publish](docs/decisions/0017-git-workflow-and-demo-releases.md#who-may-publish) depends on the change.** Routine unprotected documentation needs no approval. An assignment covers its implementation. Protected files need the owner’s acceptance first. A release tag always needs its own approval. A push can deploy, so let the checks pass first and disturb no running [deployment or demonstration](docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#shared-environment). Only humans sign off. Never force-push, rewrite published history, move or delete release tags, bypass checks or discard others’ work. These rules apply in every tool, with or without the command guard.

## Finish

- Run the [light checks](CONTRIBUTING.md#validation) once, against the finished change. After a deployment, verify the affected functions live and record the evidence and limitations in the README of the component.
- After integration and verification, [clean up](CONTRIBUTING.md#git-workflow) the completed worktree and its temporary branch, together with the original contributor. Preserve unintegrated work and active worktrees.
- Report decisions, results, risks, recovery, unpublished commits, retained branches with the reason, open reserved decisions and AI assistance. Name what was not verified live. Never claim a cluster result from static checks.
- Keep temporary files outside Git.
