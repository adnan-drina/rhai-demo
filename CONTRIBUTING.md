# Contributing to rhai-demo

Read the [project charter](docs/README.md) first. It says [who decides](docs/README.md#who-decides). Keep changes small, reproducible and limited to the agreed outcome. Leave other repositories untouched.

## Clean Code principles

[ADR 0018](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md) asks us to write for the people who will read, operate and maintain this project. These principles adapt [Clean Code](https://gist.github.com/wojteklu/73c6914cc446146b8b533c0988cf8d29) to a declarative platform. The linked guides hold the concrete rules.

**Simplicity and product alignment**

- Prefer [native capabilities and official recommendations](docs/decisions/0024-prefer-supported-native-capabilities.md).
- Build only what is needed.
- Address root causes and retire unnecessary workarounds.

**Modularity and ownership**

- Give each component a clear responsibility.
- Keep dependencies explicit and minimal.
- Maintain one authoritative owner for each resource and configuration.

**Declarative configuration**, following the [GitOps guide](gitops/README.md#write-the-manifests)

- Express persistent desired state through GitOps.
- Compose existing resources before copying them.
- Keep manifests intentional and free of generated metadata, unnecessary defaults and speculative configuration.

**Readability and maintainability**

- Use meaningful, searchable names and consistent product terminology.
- Keep related functionality together and units focused.
- Follow consistent formatting. Explain constraints and trade-offs through purposeful comments.

**Operational automation**, following the [automation conventions](deployment/README.md#change-the-automation)

- Keep automation thin and avoid reproducing controller behavior.
- Make operations repeatable, predictable and explicit about side effects.
- Use authoritative structured results and distinguish pending conditions from failures.

**Validation and continuous improvement**, following the [validation steps](#validation)

- Validate meaningful requirements and observable user outcomes.
- Prefer the simplest sufficient evidence.
- Remove obsolete code, configuration, checks and documentation within the scope of each change.

These principles need engineering judgment. Avoid enforcing DRY, function size or abstraction at the expense of clarity and simplicity. Five questions help while you work. Nobody has to report the answers.

1. Is this necessary?
2. Can a supported native capability already provide it?
3. Can another engineer easily understand and modify it?
4. Is the responsibility in the right place?
5. Can we remove or simplify something?

### Simplified Technical English

Use [ASD-STE100](https://www.asd-ste100.org/assets/files/ASD-STE100_ISSUE9.pdf) as a writing guide when you edit documentation. Clarity takes priority over word counts.

- Use active voice. Use one term for each concept. Keep product names, interface labels, commands and resource names exact.
- In procedures, put the condition first. Give one instruction per sentence. State the expected result and what to do if it differs.
- Aim for at most 20 words per instruction and 25 per descriptive sentence.
- Keep [walkthroughs](demos/README.md#walkthrough-style) conversational. In decision records, explain why the choice matters.

> If preflight reports that the cluster Operators are still starting, wait a few minutes. Run preflight again. Continue only when preflight returns `0`.

## Platform lifecycle

Git holds the approved versions, in the places that [ADR 0015](docs/decisions/0015-product-version-management-and-controlled-upgrades.md) names. Compare them with the observed versions, and follow the ADR before changing a release or channel.

Use this review for every component, including supporting Operators. Record the evidence in the owning component README and the change review. For a profile, verify the combination as well as each component. The review steps are project policy.

### Establish support

| Check | Official reference |
| --- | --- |
| OpenShift release, update eligibility and support window | [OpenShift life cycle](https://access.redhat.com/support/policy/updates/openshift) and [OpenShift documentation](https://docs.redhat.com/en/documentation/openshift_container_platform) |
| OpenShift AI release, component-specific support windows and update channels | [OpenShift AI Self-Managed life cycle](https://access.redhat.com/support/policy/updates/rhoai) and [OpenShift AI documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai) |
| Compatibility with OpenShift, accelerators, architectures and prerequisites | [OpenShift AI 3.x supported configurations](https://access.redhat.com/kb/7133798) for that family and the selected release’s requirements |
| Operator versions, supported OpenShift combinations and upgrade guidance | [Operator life cycles](https://access.redhat.com/support/policy/updates/openshift_operators), [OpenShift GitOps documentation](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops) and each Operator’s product guide |

Select the **actual release** in the documentation. Link the exact section and release notes in each component README. Record the review date, current and proposed versions, Git pin location, support phase and next support deadline. Separate supported features, previews and upstream experiments. Verify configuration fields against the release documentation or installed schema. Schema acceptance alone cannot establish support.

If compatibility, support status or the procedure is unclear, stop the affected rollout and identify the missing evidence. Present documented alternatives and any proposed exception to the owner. Project approval cannot change vendor support status.

### Operate and change the platform

1. **Install.** Verify the combination above, required capacity, storage, access and network prerequisites. Record the selected channel and update approval strategy, including which changes may happen automatically. Follow the documented installation order. Establish the owning Operator before its custom resources.
2. **Verify and maintain.** Before an update, check whether a supported capability now covers one of [our own extensions](deployment/README.md#what-the-scripts-add), and retire it if so. Inspect the reconciled Git revision, Application health, Operator and operand conditions. Prove a user-visible result and check monitoring. Record observed versions separately from desired versions. Recheck support deadlines, advisories, patch availability and drift during maintenance planning and before any change.
3. **Plan an update.** [Compare the capabilities](#compare-capabilities) first. Check recommended OpenShift updates and the documented Operator upgrade path, including intermediate steps. Read release notes, removals, known issues and migration requirements for every affected component. Verify compatibility at each step. Plan interruption, capacity, stop conditions and a recovery owner. Never force an unsupported hop.
4. **Protect state.** Before a disruptive change, identify affected data, confirm required backups and verify the corresponding restore procedure. Account separately for cluster state, application databases, persistent volumes and object storage. Agree the way back with the owner before a risky migration.
5. **Execute and verify.** Follow the product’s order and approval procedure. Change the Git source, checks and documentation together. Verify each step before continuing. Repeat the affected profile checks, including access controls, model requests and retained data. If a check fails, stop and preserve diagnostics. Use documented recovery or escalate to Red Hat Support. A Git revert alone cannot restore migrated data or guarantee a supported downgrade.
6. **Retire.** Identify all consumers across profiles. Agree retention and removal with the owner, prevent unintended reconciliation, then follow the documented uninstall procedure. Verify remaining profiles, retained data and cleanup. Deleting an Application alone is insufficient proof of removal.

For model changes, follow the [model lifecycle](gitops/platform/models/README.md#model-lifecycle). Include the intended use, exact candidate configuration, test results, human approval and recovery target in the promotion review.

### Compare capabilities

Part of every release review, under [ADR 0015](docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Compare the official documentation of the proposed release with the [accepted decisions](gitops/platform/ARCHITECTURE.md#product-capabilities) and the deployed configuration. Identify:

- new capabilities, and those whose maturity or support status changed
- changed defaults, dependencies and prerequisites
- deprecated, frozen and removed features
- deviations and exceptions to reconsider
- custom implementations that a native capability can now replace, and other ways to simplify
- changes that are needed to keep the intended behavior

Present the relevant differences with a recommendation for each. The owner approves them before implementation. Then update the decision in the architecture and the details in the component README. Prepare a comprehensive feature inventory only when the release justifies it, and keep it outside Git.

### Component documentation

Use the [writing guidance](#simplified-technical-english) for each component README. Cover architecture, dependencies, deployment, verification, operations, recovery and removal, product alignment and limitations.

For **product alignment**, compare each lifecycle procedure with the official guidance for the installed and proposed releases. Include installation, configuration, operation, maintenance, upgrade, recovery and removal. Use one row for each applicable recommendation.

| Procedure or setting | Red Hat guidance and section link | Project choice and Git path | Evidence and review date | Alignment or deviation ID |
| --- | --- | --- | --- | --- |
| Example topic | Release-specific recommendation | Actual implementation | Check and result | Pending, aligned or deviation |

Record product and support status, Git version pin, channel and update strategy, observed version, compatibility, support deadline and review date. If guidance is missing or unclear, mark the item pending and pause the affected rollout.

Update a row in the same change as its configuration. Mark it aligned only when all applicable checks passed and no exception remains. An upgrade reopens the affected rows.

**Document every deviation** there with an ID, the official source and recommendation, the actual difference, rationale, affected profiles, risk and support impact, mitigation, validation, recovery, owner approval with date, and the condition for its review or removal. The owner approves it before it is implemented. Link ongoing limitations from [docs/BACKLOG.md](docs/BACKLOG.md). Approval cannot confer vendor support.

### Component check

[check-components.sh](deployment/commands/check-components.sh) renders every stage and component with Kustomize and checks what neither Kustomize nor Argo CD enforces:

- Stages are cumulative, and an ApplicationSet never deletes or prunes.
- Every resource has one owner, and the shared OpenShift AI configuration belongs to one component.
- Every Subscription names its channel and pins an exact build with manual approval.
- Nothing in a GitOps directory runs, and no resource uses a hook or hides differences.

People review the rest, including the order of the stages against the [Platform architecture](gitops/platform/ARCHITECTURE.md#dependency-graph).

## Git workflow

[ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md) keeps `main` as the only long-lived branch. Pull requests are optional. Every change follows **Implement → Validate → Integrate → Verify → Clean up**, whoever makes it.

1. **Start cleanly.** Check the branch, status, remote and upstream. Fetch when configured. Fast-forward a clean, behind-only `main`. Stop on divergence or overlapping edits. Develop in a [worktree](#work-in-parallel).
2. **Choose the scope.** Commit directly on `main` only what belongs to an integration or a deployment, such as a small fix or its evidence. Use `feat/<name>`, `fix/<name>` or `upgrade/<name>` for larger changes and in every worktree. Keep each commit to one logical change with its documentation. Use a short `type(scope): description` such as `fix(platform): correct GPU readiness check`.
3. **Review and integrate.** Stage explicit paths, inspect the staged diff and run the [light checks](#validation). If you [may publish](docs/decisions/0017-git-workflow-and-demo-releases.md#who-may-publish) the change, fast-forward `main` to the branch. Rebase an unpublished branch first if `main` has moved on. Squash only a fragmented or experimental history.
4. **Publish deliberately.** Review all outgoing commits, the destination and the affected Applications. Publish only if all of them meet the [four conditions](docs/decisions/0017-git-workflow-and-demo-releases.md#who-may-publish). Name the verified GitHub remote and exactly one ref per push, for example `git push origin main` or `git push origin refs/tags/rhocp-5.0-rhoai-3.6-r1`. Confirm the remote SHA and report any remaining local changes. Use `git revert` for published mistakes and follow the [recovery procedure](#platform-lifecycle) for stateful changes.
5. **Clean up.** The change is complete only after this step. Whoever completed the integration agrees it with the original contributor. Once the result is verified, remove the worktree with `git worktree remove <directory>` and the branch with `git branch -d <branch>`. Preserve unintegrated work and worktrees that are in use. If Git refuses safe deletion, for example after a squash, do not force it. Report the branch and why it stays.

### Work in parallel

Develop each change in a Git worktree of its own. Keep the primary checkout on `main` and clean.

```bash
git worktree add -b feat/<name> <directory> main
```

Choose a directory outside the repository or one that Git ignores.

- **Protected files** — Every worktree uses the baseline that the owner accepted in the primary checkout. If the check reports files that you did not change, `main` has moved on. Rebase your unpublished branch. Prepare a change of protected files in your worktree like any other. Then place it, uncommitted, in the primary checkout, because only there can the owner accept it. Choose a moment when no deployment runs from that checkout.
- **Cluster** — A worktree has no `.env`. Never copy one. Integrate first, then deploy and verify in the primary checkout.
- **One at a time** — The primary checkout and a [live environment](docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#shared-environment) can have several users. Before you integrate, push, deploy or test live, make sure that nobody else is doing so. Tell the others when you start and when you finish. If the state is unclear, ask first.
- **Login** — All terminals on one computer share the `oc` login. Do not change it while other work uses it.
- **Publication** — A push during a deployment moves Argo CD to another commit. Hold back whatever could disrupt a running deployment or demonstration.
- **GPU** — Agree with its other users before you start an evaluation or stop a model.

Agreeing on a moment replaces no [authorization](docs/README.md#who-decides), and work in a worktree needs neither. In messages, three words describe the live environment. Nothing stores or tracks them.

- 🟢 **Available** — Ready for coordinated use
- 🟡 **Maintenance** — A deployment, an upgrade, a recovery or an agreed evaluation is running
- 🔴 **Unavailable** — Stopped, being provisioned or blocked by a failure

### Argo CD revisions

The Platform and each solution have one ApplicationSet. It names the approved GitHub repository and the revision for all of its Applications. Its stages add the source directory of each component. Every Application has an explicit [targetRevision](https://argo-cd.readthedocs.io/en/stable/user-guide/tracking_strategies/).

| Use | Project Git revision |
| --- | --- |
| Development and validation | `refs/heads/main`. A push can deploy changes to Applications with [automated sync](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/). Document each Application’s sync and prune policy. |
| Repeatable demo or rebuild | Name the approved release tag with `deploy.sh --revision`. The command resolves it to its commit and sets that on the ApplicationSet and so on every Application that it generates. |
| Migration or recovery | A [temporary pin](docs/decisions/0017-git-workflow-and-demo-releases.md#temporary-pins) to a published commit, only with owner approval of its purpose, scope, recovery and end, which an assignment can give. Name the full SHA with `--revision`. It is never a release. |

Keep temporary branches and implicit `HEAD` out of deployed Applications. A local checkout alone pins nothing. After sync, verify each Application’s `status.sync.revision` against the intended SHA, require `Synced` and `Healthy`, then run component and profile checks. `deploy.sh validate` does this for a whole stage. A push alone supplies no readiness evidence.

### Demo releases

1. Validate the exact published `main` commit on [RHDP](deployment/environments/rhdp-aws/README.md). For the complete Platform, this is a successful deployment into a freshly provisioned environment. Record the commit, profiles, observed builds and successful live results. Resolve pending checks for the release scope before tagging.
2. Read the OpenShift release from that commit’s [environment.yaml](deployment/environments/rhdp-aws/environment.yaml) and the OpenShift AI release from its [Subscription](gitops/platform/components/openshift-ai/operator/subscription.yaml). Use `rhocp-<ocp>-rhoai-<ai>-r<N>`. Start each pair at `r1`, then increment its highest revision. For example, `rhocp-5.0-rhoai-3.6-r1` and `rhocp-5.0-rhoai-3.6-r2` identify two demo releases on the same pair.
3. Check local and remote tags for collisions. Obtain owner approval for the tag name, commit and publication. Create an [annotated tag](https://git-scm.com/docs/git-tag) on that SHA with the validation summary. Push only that tag and verify the remote tag resolves to the same commit. Never replace or delete a release tag.

## Work and review

- Keep the manifests and the guide of a component in [its own directory](gitops/README.md#place-a-component), and follow the [GitOps guide](gitops/README.md#write-the-manifests). Everything that runs belongs under `deployment/` and follows [its conventions](deployment/README.md#change-the-automation).
- Consult the evidence in component READMEs before researching a product again. Return to the official documentation when a change affects product behavior, versions or a lifecycle procedure.
- A change to protected files requires the [owner review step](docs/README.md#changing-a-decision). Include untracked and staged files in the review.

### Validation

[ADR 0018](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md) sets the principle. For every change to a product:

1. Consult the official documentation of the selected release with the [Red Hat documentation MCP](.agents/README.md#tool-setup).
2. Compare the proposed configuration with it.
3. Declare the configuration in Git with supported product capabilities.
4. Run the light checks. They need Git, Bash, Python 3, Ruby and `oc`, take seconds and never contact a cluster. Exit code 2 means that only the owner’s review of protected files is outstanding.

   ```bash
   bash .agents/tools/check-harness.sh
   ```

5. [Publish](#git-workflow) and deploy to RHDP through [the command](deployment/README.md).
6. Verify on the cluster that the product is ready and that the function works, with `validate` and `test` or by hand.
7. Record evidence, limitations and deviations in the component README.

Documentation, decisions and scripts need only step 4. Try a changed command live, starting with its read-only form. Evidence stays valid while its relevant inputs stay the same.

### Report and review

Reviewers build on the reported evidence, compare the configuration with the documentation and look for architectural errors. They repeat a check only when they doubt its result or its assumptions changed.

Report the change, rationale, affected files, actual checks, risks, deployment path and recovery. Name what was not verified live. Disclose material AI assistance and human review status. Keep temporary reports outside Git. Record limitations and their exit criteria in [docs/BACKLOG.md](docs/BACKLOG.md).
