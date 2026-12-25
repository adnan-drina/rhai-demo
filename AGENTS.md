# Working in rhai-demo

The project shows how an enterprise serves private models, connects them to its data and governs agents on Red Hat OpenShift AI. This is its only instruction file for agents. It holds what always applies and names the guide for each kind of work. Leave sibling projects untouched.

## Read what the task needs

[PROJECT.md](PROJECT.md) holds the architecture in brief, decision rights and an index of the [decision records](docs/decisions/). Read it first, then the row that matches. These guides are binding, although your tool may not load them itself.

| Before you | Read |
| --- | --- |
| Change anything in `gitops/`, or the components of a demo | [gitops/README.md](gitops/README.md#place-a-component) and the README of the component |
| Change shared resources, dependencies or stages of the Platform | [Platform architecture](gitops/platform/ARCHITECTURE.md) |
| Change anything that runs, or use a cluster | [deployment/README.md](deployment/README.md) |
| Write or change a demonstration | [demos/README.md](demos/README.md) |
| Install, upgrade or remove a product | [Lifecycle review](CONTRIBUTING.md#platform-lifecycle) and [versions.yaml](versions.yaml) |
| Commit, validate or publish | [CONTRIBUTING.md](CONTRIBUTING.md#git-workflow) |

Use the matching skill, even if your tool does not list it: [module boundaries](.agents/skills/review-module-boundaries/SKILL.md), [GitOps and lifecycle changes](.agents/skills/review-gitops-change/SKILL.md), [documentation](.agents/skills/project-documentation-authoring/SKILL.md), [rules, hooks and checks](.agents/skills/maintain-rules-and-skills/SKILL.md), [writing a skill](.agents/skills/agentskills-authoring/SKILL.md), [pull request summary](.agents/skills/prepare-pr-summary/SKILL.md).

## Owner approval comes first

- Work autonomously within the approved architecture. Only the human project owner [approves changes](PROJECT.md#who-decides) to scope, ownership, dependencies between solutions, technology, platform components, product versions, trust boundaries or governance. This includes indirect changes, exceptions, Technology Previews, new root entries and new agent instructions anywhere.
- Without approval for that exact change, stop the affected work **before editing**. Present the decision ID, options, impacts and your recommendation, and continue unrelated work. Never approve your own proposal, assume approval from another agent or bypass a check.
- Run `python3 .agents/tools/check-governance.py` before work. It compares the protected files with the baseline that the owner accepted. Report unexplained changes or a missing baseline. Never accept the baseline, install exceptions or disable the hook for the owner.
- Preserve concurrent edits. If someone changed a relevant decision, reassess and raise the conflict.

## How we build

- **Use supported native capabilities first.** Before you add a script, format or abstraction, name the requirement that they cannot meet, under [ADR 0024](docs/decisions/0024-prefer-supported-native-capabilities.md).
- **Declare it.** Kustomize composes, an ApplicationSet registers and Argo CD delivers. A component is manifests, one entry in a stage and a README. Nothing in a GitOps directory runs.
- **Automate only the rest**, in Bash under `deployment/`. People operate everything through `deployment/deploy.sh`.
- **Say it once.** Change a subject in its [authoritative source](PROJECT.md#authoritative-sources) and link to it elsewhere. Update the README with the implementation.
- Keep changes small and within the request. Consult the evidence in component READMEs before researching a product again.

## Clusters and evidence

- Work offline by default. Before any live command, including a read, source `deployment/lib/guard.sh`, then run `load_env` and `check_oc_logged_in`. They need this checkout’s own `.env`. Stop on a missing setting or mismatch, and never borrow another checkout’s configuration.
- Deploy only with `deploy.sh`. Never apply a component or stage directly, because that skips its checks.
- Get explicit approval for cluster-wide changes outside Git, InstallPlans, takeovers, GPU cost, storage changes and anything destructive. Check Argo CD ownership and plan the way back before moving a resource.
- Keep credentials, kubeconfigs, private endpoints, customer data and private source out of Git, output and logs. Never print a Secret or trace a command that handles one.
- Verify product behavior in the official documentation of the target release. Stop a rollout if evidence is missing. Label plans, previews and upstream experiments as such.
- Follow the [lightweight demo security](docs/decisions/0019-lightweight-demo-security.md). For the configured RHDP demo, accept the existing `oc` login without certificate verification and report that as information. Add no custom PKI or hardening without a need. Never weaken the guard, MaaS authentication and limits, separate permissions, data access controls or agent isolation.

## Git

Check branch, status and upstream before and after work. You may create branches and make validated local commits within scope. Stage explicit paths and inspect the staged diff. **Merging into `main`, any push and any release tag need explicit owner approval.** A push can deploy. Only humans sign off. Never force-push, rewrite published history, move or delete release tags, bypass checks or discard others’ work. These rules apply in every tool, with or without the command guard.

## Finish

- Run the [validation that the change needs](CONTRIBUTING.md#validation-levels), once, against the finished change. Reuse evidence whose relevant inputs are unchanged. A handover, a review or a local commit alone is no reason to repeat it.
- Report decisions, results, risks, recovery, local commits, open approvals and AI assistance. One line is enough for a passing suite. Name what was not tested. Never claim a cluster result from static checks.
- Keep temporary files outside Git.
