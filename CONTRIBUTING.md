# Contributing to rhai-demo

Read [PROJECT.md](PROJECT.md) first. The owner approves architectural changes, including new technologies and dependencies, before implementation. Keep changes small, reproducible and limited to the agreed outcome. Leave other repositories untouched.

## Platform lifecycle

Compare [approved targets](versions.yaml) with the actual deployment pins and observed versions. Follow [ADR 0015](docs/decisions/0015-product-version-management-and-controlled-upgrades.md) before changing releases or channels.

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
3. **Plan an update.** Check recommended OpenShift updates and the documented Operator upgrade path, including intermediate steps. Read release notes, removals, known issues and migration requirements for every affected component. Verify compatibility at each step. Plan interruption, capacity, stop conditions and a recovery owner. Never force an unsupported hop.
4. **Protect state.** Before a disruptive change, identify affected data, confirm required backups and verify the corresponding restore procedure. Account separately for cluster state, application databases, persistent volumes and object storage. Rehearse a risky migration and recovery in a representative environment first.
5. **Execute and verify.** Follow the product’s order and approval procedure. Change the Git source, checks and documentation together. Verify each step before continuing. Repeat the affected profile checks, including access controls, model requests and retained data. If a check fails, stop and preserve diagnostics. Use documented recovery or escalate to Red Hat Support. A Git revert alone cannot restore migrated data or guarantee a supported downgrade.
6. **Retire.** Identify all consumers across profiles. Agree retention and removal with the owner, prevent unintended reconciliation, then follow the documented uninstall procedure. Verify remaining profiles, retained data and cleanup. Deleting an Application alone is insufficient proof of removal.

For model changes, follow the [model lifecycle](gitops/platform/models/README.md#model-lifecycle). Include the intended use, exact candidate configuration, test results, human approval and recovery target in the promotion review.

### Component documentation

Every component README covers architecture, dependencies, deployment, verification, operations, recovery and removal, product alignment and limitations. **Product alignment** compares installation, configuration, operation, maintenance, upgrade, recovery and removal with the official guidance for the installed and proposed releases, with one row for each applicable recommendation.

| Procedure or setting | Red Hat guidance and section link | Project choice and Git path | Evidence and review date | Alignment or deviation ID |
| --- | --- | --- | --- | --- |
| Example topic | Release-specific recommendation | Actual implementation | Check and result | Pending, aligned or deviation |

Record product and support status, Git version pin, channel and update strategy, observed version, compatibility, support deadline and review date. If guidance is missing or unclear, mark the item pending and pause the affected rollout.

**Document every deviation** there with an ID, the official source and recommendation, the actual difference, rationale, affected profiles, risk and support impact, mitigation, validation, recovery, owner approval with date, and the condition for its review or removal. The owner approves it before it is implemented. Link ongoing limitations from [BACKLOG.md](BACKLOG.md). Approval cannot confer vendor support.

### Component check

The quick level runs [check-components.sh](deployment/commands/check-components.sh) on every reusable and demo component. It must verify:

- **Independence** — that each ApplicationSet selects only its own components, so the Platform never needs a solution or a demo, and that none manages the bootstrap.
- **Deployment** — the ApplicationSet’s safe settings, cumulative stages that agree with the Platform graph, component IDs, that a stage selects every component, and that every mandatory functional test of a profile exists. It rejects Applications written by hand.
- **Composition** — that every source and overlay renders, that every manifest reaches the render, and that a patch in the same component explains every changed value.
- **Ownership** — one owner for each resource across the Platform, all solutions, demos and the bootstrap, a single owner of the shared OpenShift AI configuration, and no hooks, ignored differences or writes to another component’s resources.
- **Content** — placement, README sections and the required APIs of each Subscription.
- **Automation** — nothing that runs in a GitOps directory, and for each component step its place, its syntax and its justification in the README.

## Git workflow

[ADR 0017](docs/decisions/0017-git-workflow-and-demo-releases.md) keeps `main` as the only long-lived branch. Pull requests are optional.

1. **Start cleanly.** Check the branch, status, remote and upstream. Fetch when configured. Fast-forward a clean, behind-only `main`. Stop on divergence or overlapping edits. Use the primary checkout for one agent at a time. For concurrent work, use independent clones, each with its own [owner-reviewed baseline and hook](PROJECT.md#changing-a-decision). Linked worktrees share hooks and are unsupported.
2. **Choose the scope.** Commit small isolated changes locally on `main`. Use `feat/<name>`, `fix/<name>` or `upgrade/<name>` for larger or parallel changes. Keep each commit to one logical change with its tests and documentation. Use a short `type(scope): description` such as `fix(platform): correct GPU readiness check`.
3. **Review and integrate.** Stage explicit paths, inspect the staged diff and run the [validation level](#validation-levels) that the change needs. Obtain owner approval to squash a temporary branch into `main`. Test the integrated result. Remove only your own temporary branch after verifying integration. If Git refuses safe deletion after a squash, leave it for owner review.
4. **Publish deliberately.** Review all outgoing commits, the destination and the affected Applications. With explicit owner approval, name the verified GitHub remote and exactly one ref per push, for example `git push origin main` or `git push origin refs/tags/rhocp-5.0-rhoai-3.6-r1`. Confirm the remote SHA and report any remaining local changes. Use `git revert` for published mistakes and follow the [recovery procedure](#platform-lifecycle) for stateful changes.

### Argo CD revisions

The Platform and each solution have one ApplicationSet. It names the approved GitHub repository and the revision for all of its Applications. Its stages add the source directory of each component. Every Application has an explicit [targetRevision](https://argo-cd.readthedocs.io/en/stable/user-guide/tracking_strategies/).

| Use | Project Git revision |
| --- | --- |
| Development and validation | `refs/heads/main`. A push can deploy changes to Applications with [automated sync](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/). Document each Application’s sync and prune policy. |
| Repeatable demo or rebuild | Name the approved release tag with `deploy.sh --revision`. The command resolves it to its commit and sets that on the ApplicationSet and so on every Application that it generates. |
| Migration or recovery | A [temporary pin](docs/decisions/0017-git-workflow-and-demo-releases.md#temporary-pins) to a published commit, only with owner approval of its purpose, scope, recovery and end. Name the full SHA with `--revision`. It is never a release. |

Keep temporary branches and implicit `HEAD` out of deployed Applications. A local checkout alone pins nothing. After sync, verify each Application’s `status.sync.revision` against the intended SHA, require `Synced` and `Healthy`, then run component and profile checks. `deploy.sh validate` does this for a whole stage and fails on mixed revisions. A push alone supplies no readiness evidence.

### Demo releases

1. Validate the exact published `main` commit on [RHDP](deployment/environments/rhdp-aws/README.md). Record the commit, profiles, observed builds and successful live results. Resolve pending checks for the release scope before tagging.
2. Read `products.openshift.version` and `products.openshift-ai.version` from that commit’s [versions.yaml](versions.yaml). Use `rhocp-<ocp>-rhoai-<ai>-r<N>`. Start each pair at `r1`, then increment its highest revision. For example, `rhocp-5.0-rhoai-3.6-r1` and `rhocp-5.0-rhoai-3.6-r2` identify two demo releases on the same pair.
3. Check local and remote tags for collisions. Obtain owner approval for the tag name, commit and publication. Create an [annotated tag](https://git-scm.com/docs/git-tag) on that SHA with the validation summary. Push only that tag and verify the remote tag resolves to the same commit. Never replace or delete a release tag.

## Work and review

- Keep the manifests and the guide of a component in [its own directory](gitops/README.md#place-a-component), and follow the [GitOps guide](gitops/README.md#write-the-manifests). Everything that runs belongs under `deployment/` and follows [its conventions](deployment/README.md#change-the-automation).
- Consult the evidence in component READMEs before researching a product again. Return to the official documentation when a change affects product behavior, versions or a lifecycle procedure.
- A change to protected files requires the [owner review step](PROJECT.md#changing-a-decision). Include untracked and staged files in the review.

### Validation levels

Run the offline checks from the repository root. They need Git, Bash, Python 3, Ruby, `jq` and `oc`, and never contact a cluster.

| Level | Use it for | Command |
| --- | --- | --- |
| Quick | Routine work, documentation and every commit. The default. | `bash .agents/tools/check-harness.sh --quick` |
| Targeted | A change to behavior that a regression suite covers | `bash .agents/tools/check-harness.sh --targeted components` |
| Full | A major structural migration, a product upgrade or a demo release | `bash .agents/tools/check-harness.sh --full` |

The targeted suites are `components`, `bootstrap`, `preflight` and `harness`. Name several for a change that affects several. Scenario names after a suite narrow it while you work, for example `--targeted components fresh rerun`.

| Change | Expected validation |
| --- | --- |
| Documentation and backlog | Quick |
| Decision records and instructions | Quick, and the [owner review](PROJECT.md#changing-a-decision) of protected files |
| Component manifests | Quick, which renders them and checks the contract, and the scenarios of the affected component |
| One script | The scenarios that cover it |
| A shared library | The suites that its change can affect. Find the callers of the changed function first. |
| The command guard, the harness and other checks | The `harness` tests that cover them |
| Major structural migration | Full, once |
| Product upgrade | Full, and live validation of what it affects |
| Demo release | Full, and [live acceptance](#demo-releases) |

Use a higher level only for a specific risk, and name it. Run the final level once, against the finished change.

**Evidence stays valid while its relevant inputs stay the same**: the files that the check reads and the product versions that it assumes. Repeat only what a later edit affects. A handover, an independent review or a local commit alone is no reason to run regression tests again. Never repeat a failed scenario until it passes. Find the cause. [ADR 0018](docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md) also asks to retire checks that no longer serve a purpose.

Exit code 2 means that only the owner’s review of protected files is outstanding.

Live validation is separate. Check what the change can affect, on a verified target with appropriate authorization. A [demo release](#demo-releases) always needs its complete live validation.

### Report and review

Summarize passing suites in one line and give the details of failures. Reviewers build on the reported evidence and look for architectural errors, regression risks and failure scenarios that no test covers. They repeat a check only when they doubt its result or its assumptions changed.

Report the change, rationale, affected files, actual checks, risks, deployment path and recovery. Disclose material AI assistance and human review status. Keep temporary reports outside Git. Record limitations and their exit criteria in [BACKLOG.md](BACKLOG.md).
