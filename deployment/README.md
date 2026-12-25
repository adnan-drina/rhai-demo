# Deployment

One command deploys, checks and operates the demonstration. Nobody needs to know the directories behind it.

```bash
./deployment/deploy.sh help
```

Argo CD and Kustomize do the deployment itself. The Platform and every solution have their own [ApplicationSet](../gitops/platform/argocd/base/applicationset.yaml), which generates an Application for each component. Kustomize [overlays](../gitops/platform/argocd/overlays/) select the components of each stage. The command adds only [what the products do not provide](#what-the-scripts-add).

## Commands

| Command | What it does | Changes the cluster |
| --- | --- | --- |
| `preflight` | Checks whether the environment suits the demonstration | No |
| `status` | Shows what is deployed, at which stage and revision. It judges nothing. | No |
| `plan <target>` | Shows what a deployment would change | No |
| `validate <target>` | Checks whether everything is ready | No |
| `bootstrap` | Installs OpenShift GitOps | Yes |
| `apply <target>` | Deploys every stage up to the target, configures it and shows whether it is ready | Yes |
| `test <target>` | Runs the functional tests | Yes, [test data](#test) |
| `gpu status` | Shows whether GPU capacity is running | No |
| `gpu pause`, `gpu resume` | Stops or starts GPU capacity | Yes |

**A target** names what you want. `help` lists all of them, because they come from the stages in Git.

| Target | Means |
| --- | --- |
| `platform` | The complete Enterprise AI Platform with governed model inference |
| `openshift-ai-foundation`, `models-as-a-service` | One of the two Platform profiles |
| The directory name of a [solution](../gitops/README.md#solutions) | That solution without any other one. It needs the complete Platform. |
| `01-operators` | One stage, with everything before it. The number is optional. |
| `bootstrap` | OpenShift GitOps itself, for `plan`, `validate` and `test` |

If two targets share a name, put the first part in front, as in `platform/01-operators`.

**What is not there yet is never reported as done.** `models-as-a-service` and the solutions are planned, so the command refuses them and says so. `platform` deploys and checks everything that Git has, then names the parts that are still missing and ends with exit code 2.

**A solution or demo builds on the complete Platform**, including governed model access. `plan` always works. `apply` starts nothing of it until every Platform component is deployed and ready and the functional tests of both profiles pass in the same run, which needs `--test`. `validate` and `test` for a solution or one of its components also cover the Platform. No other solution counts.

**Parts of a deployment**, for a controlled rollout, recovery or a closer look:

- `apply --stage <stage>` deploys only that stage.
- `validate --component <ID>` and `test --component <ID>` look at single components, for example `platform-mlflow`.

| Exit code | Meaning |
| --- | --- |
| 0 | Done: deployed, ready or validated, as the last lines say |
| 1 | Failed or refused. The message names the next action. |
| 2 | Waiting for approval, for a new commit to sync, for workloads that are still starting or for paused GPU capacity |

## Start on a new cluster

Prepare the [RHDP environment](environments/rhdp-aws/README.md) and its login first. Then run these in order.

```bash
./deployment/deploy.sh preflight
```

```bash
./deployment/deploy.sh bootstrap
```

```bash
./deployment/deploy.sh plan openshift-ai-foundation
```

```bash
./deployment/deploy.sh apply openshift-ai-foundation
```

`bootstrap` and `apply` stop with exit code 2 whenever a person has to approve something, and name the option for it. Add it and rerun the same command. It continues where it stopped. A GPU machine starts only with a [separate command](#pause-and-resume-the-gpu). Until then the foundation is deployed, but not ready. Once the GPU runs:

```bash
./deployment/deploy.sh validate openshift-ai-foundation
```

```bash
./deployment/deploy.sh test openshift-ai-foundation
```

`apply openshift-ai-foundation --test` combines the last three steps on a cluster with a running GPU.

## Return after a shutdown

Run `gpu pause` before the environment stops. After the restart:

```bash
./deployment/deploy.sh preflight
```

```bash
./deployment/deploy.sh status
```

```bash
./deployment/deploy.sh validate openshift-ai-foundation --deployed
```

Argo CD restores the desired state by itself, so nothing has to be deployed again. Then [resume the GPU](#pause-and-resume-the-gpu) and validate without `--deployed`. Follow the [environment lifecycle](environments/rhdp-aws/README.md#lifecycle) for a rebuild.

## Deploy

A stage includes all earlier ones. `apply` starts at the stage that the cluster is at and walks up to the target. For each stage it applies the ApplicationSet, and Argo CD creates the resources from the [published commit](../CONTRIBUTING.md#argo-cd-revisions). The [Platform stages](../gitops/platform/ARCHITECTURE.md#deployment-stages) and [readiness gates](../gitops/platform/ARCHITECTURE.md#readiness-gates) define the order.

**Before the first write of a stage** the command checks:

- the components in Git, the cluster and user guard, and OpenShift GitOps
- that this checkout matches the commit Argo CD reads, so publish a change first. This covers the ApplicationSet with all its stages, the sources of every component up to the target, the commands and their steps, the Platform architecture and `versions.yaml`. New files count too, even ignored ones. Guides do not.
- that every existing resource carries the complete Argo CD identity of its component, because Argo CD would take over anything else silently
- that nobody added settings to the ApplicationSet, because applying Git cannot remove them
- that every earlier stage is deployed, and that the cluster is not at a later one
- before anything of a next profile, a solution or a demo starts, that what it builds on is ready with a running GPU and passes its functional tests in this run, which needs `--test`. Adopting an existing Application counts as a start, and so does the rerun after an interruption.
- that no build of the same Operator is left without its Subscription, because deploying could take it over or install a second copy
- each component’s own prerequisites

Argo CD then starts all new components of the stage together. The command follows them one at a time, runs the few settings that cannot be manifests and stops at the first component that is not deployed. The next stage starts only after that. It never deletes, forces or adopts anything on its own.

**What one stage has shown counts for the rest of the same command.** `apply <target>` checks each component completely when it deploys or changes it, before the next profile starts, and once more at the end.

| | During one uninterrupted `apply <target>` |
| --- | --- |
| Checked at every stage | The guard, OpenShift GitOps, the published commit, ownership, takeovers, prerequisites and approvals |
| Reduced for a component that this command has already checked and that the stage does not change | Argo CD must still report it as Git defines it, `Synced` and `Healthy` at the expected commit. If not, the complete check runs. The component’s own `validate_…` step always runs before a stage starts anything, because it shows what Argo CD cannot see, such as enforced authentication on the gateway. A failure stops the deployment. |
| Runs once | The offline component check, and the functional tests of what a new profile, solution or demo builds on |
| Runs at the end, for everything | The complete readiness check, and with `--test` the functional tests of the target straight after it |

Nothing of this is stored. A rerun, `apply --stage`, `validate` and `test` establish the present state themselves.

`plan` also works for changes that are not published. It names the files that differ and writes nothing. `validate` and `test` of a target fail in that case, because their result would describe another commit. For a single component they only say so.

**Approvals.** Starting a deployment approves nothing. Each of these needs its own option, which names exactly one thing. Repeat it for more. `plan` lists every Operator build up to the target, so approvals that the owner has already given can be named from the start. The two resources of OpenShift AI appear in a plan only after its Operator has created them.

| Option | Approves |
| --- | --- |
| `--approve-install-plan <build>` | The installation of this Operator build. Only the InstallPlan that the component’s own Subscription names counts, and only if it contains exactly the pinned build and any builds that Git lists with it in `rhai-demo/installs-with`. |
| `--take-over <name>` | Managing an existing resource from Git. This is possible only for `default-dsci` and `odh-dashboard-config`, which OpenShift AI creates with its [defaults](../gitops/platform/ARCHITECTURE.md#shared-resource-ownership). The plan lists every setting that changes, with its new and its present value. Applications from before the ApplicationSet need the [same consent](#move-to-the-applicationset). |
| `gpu resume --zone <zone> --accept-cost` | One GPU machine that AWS bills |

```bash
./deployment/deploy.sh apply openshift-ai-foundation --approve-install-plan kueue-operator.v1.5.1
```

**Summary.** `apply` ends with three separate answers: deployed, ready and validated. It succeeds when everything is deployed, even while paused GPU capacity keeps it from being ready, and says so. A failed readiness check fails the command. It never reports functional tests that did not run as passed. With `--test` it succeeds only if everything is ready and the tests pass. Only a complete profile, solution or demo is ever called validated.

**Interruption.** Rerun the same command. It continues at the stage that the cluster is at and changes nothing that already matches.

**Another revision.** Name a [release](../CONTRIBUTING.md#demo-releases) with `--revision <tag>`. The command accepts only an annotated tag that is published and whose commit is on `main`. A commit SHA instead of a tag is a [temporary pin](../docs/decisions/0017-git-workflow-and-demo-releases.md#temporary-pins), which needs owner approval and never counts as a release. Either applies to all Applications of the Platform or of that solution. A solution and the Platform below it must follow the same one, so move the Platform first. A later run without `--revision` returns them to `main`, and the plan shows that.

## Validate

The command answers one of [three questions](../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness).

| Command | Exit 0 means |
| --- | --- |
| `validate <target> --deployed` | **Deployed.** The configuration is applied. GPU capacity may be paused. |
| `validate <target>` | **Ready.** All services and all required capacity work. No functional test ran. |
| `test <target>` | **Validated**, for a complete profile, solution or demo. Everything is ready and all functional tests pass. For a single stage or component it says only that these tests pass. |

Validation is read-only and covers:

- **Revision** — The ApplicationSet and every Application of the stage follow `main`, or what `--revision` names, and have reconciled its commit. Mixed revisions fail.
- **Applications** — Settings, health and errors, and the owner of each resource
- **Operators** — Each Subscription against Git, every Deployment of the pinned build, and every API that the build declares or that the platform requires
- **Resources** — What each custom resource reports about itself. A resource without a status that the check understands stays pending.
- **What only this product needs** — The component’s own step, if it has one

A missing or stopped controller, a changed setting or a wrong owner is a failure, because waiting does not fix it. A controller that is still starting, or a passing problem in reading Git, is pending.

## Test

Functional tests show a user outcome, so they write to the cluster. They run only with `test` or `apply --test`, and `test <target>` first checks that everything is ready. Use them after the first deployment and after an upgrade.

**A missing or skipped test is never a pass.** The [Platform architecture](../gitops/platform/ARCHITECTURE.md#deployment-stages) names the mandatory tests of each profile, and the component check refuses a profile without one of them. A test that ends without showing a result counts as pending. If no test covers a target, the command fails. No result is stored, so a later run shows it again.

| Test | Writes | Cleanup |
| --- | --- | --- |
| `bootstrap` | The Application `bootstrap-smoke-test` with one namespace and one ConfigMap | Stays to show reconciliation after a restart. Remove it with `test bootstrap --remove`. |
| `platform-object-storage` | One ObjectBucketClaim with its bucket in `openshift-storage` | Removed at the end, also after a failure |
| `platform-mlflow` | One experiment in the project `model-evaluation` | Deleted at the end. MLflow keeps a deleted experiment until garbage collection. |
| `platform-model-qwen3-8-27b` | Nothing. It requests two tokens and sends one short synthetic prompt, which needs a running GPU. | The tokens expire after 10 minutes |

## Pause and resume the GPU

```bash
./deployment/deploy.sh gpu status
```

`gpu pause` stops the models and removes the GPU machine. Run it before every shutdown of the environment. `gpu resume` starts billing, so it needs approval, a zone and `--accept-cost`. No other command starts a GPU. See [GPU workers](../gitops/platform/cluster-configs/gpu-workers/README.md#operations).

## What is where

| Path | Holds |
| --- | --- |
| [deploy.sh](deploy.sh) | The only command that people use. It resolves names and options, passes the work on and stays small. |
| [bootstrap/](bootstrap/README.md) | The OpenShift GitOps installation, which has its own lifecycle. Its command and tests are with the others. |
| [environments/](environments/) | Where to deploy and what the provider supplies, one directory each |
| [commands/](commands/) | One file for each command, and the offline [component check](commands/check-components.sh) |
| [lib/](lib/) | Shared functions: the cluster [guard](lib/guard.sh), [reporting, cluster reads and Operator checks](lib/common.sh), [stages and components](lib/gitops.sh) and the [bootstrap](lib/bootstrap.sh) |
| [lib/platform/](lib/platform/) | The few steps that single Platform components need beside their manifests, grouped by topic. A solution would get a directory of its own name. |
| [tests/functional/](tests/functional/) | One file for each component with a functional test, named after its ID |
| [tests/regression/](tests/regression/) | Offline tests of the commands |
| [tests/rehearsal/](tests/rehearsal/README.md) | The disposable rehearsal of the [move to the ApplicationSet](#move-to-the-applicationset). It goes away after the move. |

## What the scripts add

Under [ADR 0024](../docs/decisions/0024-prefer-supported-native-capabilities.md) the scripts hold only what the products do not provide. Reconsider this list at every upgrade.

| Added | Why the product is not enough (OpenShift GitOps 1.23) |
| --- | --- |
| Cluster and user guard | `oc` writes to whatever cluster the current login points at |
| Order of the stages and checks between them | An ApplicationSet creates its Applications in any order. Progressive syncs would wait, but Red Hat lists them as a [Technology Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/whats_new-compatibility_and_support_matrix). |
| InstallPlan approval | OLM approves updates automatically or waits for a person. Only the build that Git pins may be approved. |
| Ownership and takeover checks | Argo CD and the ApplicationSet controller adopt existing resources of the same name without asking |
| Checks of required APIs, controllers and the status of custom resources | Argo CD reports `Healthy` for every kind that it has no rule for, and not whether an Operator still provides what the platform needs |
| One intended revision | Each Application reports only its own commit. Nothing compares them with each other, with a release or with the checkout that a person reviewed. |
| Steps of some components | See the exceptions below. Each component README explains its own. |
| Pausing the GPU | It costs money while it runs, so a person decides |

Everything else is declared in Git by [one owner](../docs/decisions/0012-modular-component-and-deployment-contract.md#ownership). These are the only writes outside Git, and none touches a resource of another component.

| Written at run time | Why it cannot be in Git |
| --- | --- |
| TLS settings on the `Authorino` that Kuadrant creates, and the certificate request on its Service | Kuadrant generates both. Red Hat’s procedure changes them after installation. |
| One entry in the console’s list of plugins | OpenShift owns the list, and each Operator owns its entry |
| The demo users, and `ai-admin` as a member of `rhods-admins` | Git holds no passwords, and OpenShift AI creates the group |
| Entries in the model registry, and their IDs as labels on the private model | The registry keeps its entries in a database and assigns the IDs. The component labels its own model. |
| GPU MachineSets, their size and the pause of a model | They depend on the cluster’s zones and image, and a person decides about the cost |
| Database credentials, once | Secrets stay out of Git |

The command applies the ApplicationSet itself. An App of Apps would have to manage objects in the Argo CD namespace, which the project’s [AppProject](bootstrap/instance/app-project.yaml) rules out on purpose.

## Check without a cluster

```bash
bash .agents/tools/check-harness.sh --quick
```

This includes the [component check](commands/check-components.sh), which enforces the [component contract](../CONTRIBUTING.md#component-check) and also runs once in every deployment and validation. It lists what a later stage changes in an earlier component. Once its target is approved, add a new Operator package to the list at the top of the check and to `package_for` and `product_activity` in the [preflight](commands/preflight.sh).

```bash
bash .agents/tools/check-harness.sh --targeted components
```

This adds the regression tests, which run the public command against an imitation of OLM, Argo CD and its ApplicationSet controller. [CONTRIBUTING.md](../CONTRIBUTING.md#validation-levels) lists the other suites.

## Change the automation

[ADR 0009](../docs/decisions/0009-bash-first-automation.md) sets the direction. Argo CD, Kustomize and OLM come first. Add only what they cannot do, and record why [above](#what-the-scripts-add).

### Add a component step

A component needs none. Before adding one, show that neither a manifest nor the shared checks can do its work. Write a function that carries the component ID, such as `configure_platform_mlflow`, and explain and link it in the component README. The [component check](../CONTRIBUTING.md#component-check) requires that. It rejects steps that no stage uses and changes to the resources of another component.

| Step | Only for |
| --- | --- |
| `preflight_…` | What OLM does not check before the installation. Read-only. |
| `configure_…` | What Git cannot declare. Describe side effects and rerun behavior above the function. It never waits for a condition that it must first establish itself. |
| `validate_…` | What no status shows. Read-only. |
| `test_…` | A user outcome. Document its identity, side effects and cleanup. A deployment never runs it unasked. |

Keep the special case of a component out of the shared functions. A function that a second owner needs moves to `lib/`.

### Write it

- Use Bash with `set -euo pipefail` and resolve paths from the script. Use `oc` with explicit namespaces, `jq` for JSON, Ruby’s standard YAML library for YAML, `curl` for HTTP and Git for revision checks. Reach Argo CD through the OpenShift API, not its own CLI. A library changes nothing when someone sources it.
- Call the guard before any other cluster call and abort on any error. Never switch target or identity after that. Use bounded requests and waits.
- Check dependencies, ownership, permissions and prerequisites before the first write. A rerun continues and changes nothing that already matches. Keep persistent state in GitOps.
- Read-only commands stay read-only. Billing, an InstallPlan, a takeover, model access and a removal each need the option that names them.
- Exit 0 when done, 1 for failure and 2 for waiting. Only 0 releases the next stage, and an unknown state is pending. Name the next action in every message.
- Read targets and components from the stages in Git, never from a list of your own.
- Pass sensitive data through protected input streams, never through arguments, logs or shell traces.
- Test success, a controlled failure and a rerun through `deploy.sh`.

## Move to the ApplicationSet

This is a one-time move of the five Applications that were registered directly: the OpenShift AI Operator, the observability Operators, Connectivity Link, Kueue and Core. The ApplicationSet becomes their owner and gives them the new directories. Names, resources and the owner of every resource stay the same, because Argo CD tracks a resource by the name of its Application.

| What moves | How | What stays the same |
| --- | --- | --- |
| The five Platform Applications | The ApplicationSet adopts them and sets the new directory | Names, resources and owners. Only `spec.source.path` differs. |
| The test Application `bootstrap-smoke-test` | `test bootstrap` registers it again with its new directory | Name, namespace and ConfigMap |
| The bootstrap itself, now in `deployment/bootstrap/` | Nothing to do. A command applies it, and no Application reads it. | Its rendered resources are identical |

### Sequence

The correction of Core and the new structure stay apart until Core runs. Each step marked with ● needs its own owner approval, and none includes the next.

| Step | Where | Result |
| --- | --- | --- |
| 1. Finish the offline corrections | New checkout | The full validation passes. Nothing is committed. |
| 2. Complete and review the correction of Core, with both open fixes of the earlier scripts | Core checkout | One reviewed change in the published structure |
| 3. ● Publish it and recover Core | Core checkout | Core is deployed |
| 4. Confirm health | Core checkout | The five and `bootstrap-smoke-test` are `Synced` and `Healthy` at one commit, and no synchronization runs |
| 5. Reconcile the new structure with the published correction | New checkout | It contains the correction, and it renders what is deployed |
| 6. ● Accept the final governance baseline | New checkout, by the owner | The commit hook passes |
| 7. ● Commit the new structure | New checkout | A local commit |
| 8. ● [Rehearse](tests/rehearsal/README.md) with disposable resources | New checkout | Adoption, release and restoration are proven live, or the move stops here |
| 9. ● [Pin, publish and move](#migrate-from-the-earlier-layout) | Core checkout for the pin, then the new checkout | The ApplicationSet owns the five |
| 10. Verify ownership, health, one revision and an unchanged rerun | New checkout | The move is complete |

**Keep the two checkouts apart.** The *Core checkout* is a separate clone of the published structure. The *new checkout* holds the new structure. Use a clone, not a linked worktree: linked worktrees share their commit hooks, so an acceptance in one would decide about the other. A clone has its own governance baseline and hook, and a fresh one needs a [full review](../PROJECT.md#who-decides) before its first acceptance. Accepting one baseline changes nothing in the other. Each clone also needs its own `.env`. The scripts of the published structure still read the earlier variable names, which that structure’s `env.example` lists. Type the values in again, never copy the file. Keep the Core checkout until step 10 passes.

### What the controller must allow

The [ApplicationSet](../gitops/platform/argocd/base/applicationset.yaml) never deletes an Application or its resources. Its own settings count only if the controller does not overrule them.

| Requirement | Why |
| --- | --- |
| No policy on the controller: neither `applicationsetcontroller.policy` in the ConfigMap `argocd-cmd-params-cm` nor `--policy` | A policy there replaces `applicationsSync` in every ApplicationSet, unless the controller also allows overrides. Without one, `create-update` applies as Git declares it. |
| No dry run on the controller | It would report success and change nothing |
| `applicationsSync: create-update` | The controller creates and updates Applications and never deletes them |
| `preserveResourcesOnDeletion: true` | Applications get no finalizer, so their resources survive even if an Application is lost |
| The finalizer on the ApplicationSet, and deletion in the background | `create-update` alone does not stop Kubernetes from deleting Applications with their owner. With the finalizer the controller first removes the owner references. Argo CD documents this for background deletion only. |

`validate bootstrap` checks the first two on the cluster. The component check and every deployment enforce the other three. Always delete the ApplicationSet with `--cascade=background`, never with `foreground` and never by removing its finalizer.

### Migrate from the earlier layout

This is step 9. The pin is a [temporary pin](../docs/decisions/0017-git-workflow-and-demo-releases.md#temporary-pins) and no validated release. The owner approves exactly this with it:

| | |
| --- | --- |
| Purpose | Publish the new directories without an Application losing its source in between |
| Commit | The published `main` with the corrected Core, at which all six are healthy |
| Scope | These five Applications and `bootstrap-smoke-test`, and nothing else |
| Recovery | The rollback below, which ends at the same commit |
| End | All six follow `main` again and step 10 passes. After a rollback, the same holds for the earlier structure. |

**Before you start**, step 4 still holds and the rehearsal passed. Publish nothing else until step 10 is done. The new command cannot pin the five, because they do not belong to the ApplicationSet yet. The earlier command does not know the ApplicationSet.

1. **Pin, from the Core checkout.** Name its full commit SHA. Then run the plan with it, which must report `Unchanged` for all five. The last command pins the test Application. It edits and restores its own ConfigMap.

   ```bash
   ./deployment/scripts/deploy.sh --component platform-rhoai-core --revision <published commit SHA>
   ```

   ```bash
   ./deployment/scripts/deploy.sh --component platform-rhoai-core --revision <published commit SHA> --plan
   ```

   ```bash
   ./gitops/bootstrap/tests/functional.sh --revision <published commit SHA>
   ```

2. **Publish** the commit with the new structure. Nothing changes on the cluster, because the Applications read the pinned commit. **From here on use the new checkout** of that commit.

   ```bash
   ./deployment/deploy.sh validate bootstrap
   ```

3. **Move the test Application.** It carries nothing important, so it proves first that Argo CD reads the new structure.

   ```bash
   ./deployment/deploy.sh test bootstrap
   ```

4. **Move the five.** The plan names the old and new directory and commit of each one. Keep its output for the rollback. The deployment continues only if every one is named, `Synced` and `Healthy`. `--stage` keeps the run to the components that are already deployed.

   ```bash
   ./deployment/deploy.sh plan 02-openshift-ai
   ```

   ```bash
   ./deployment/deploy.sh apply --stage 02-openshift-ai \
     --take-over platform-rhoai-operator --take-over platform-observability-operators --take-over platform-maas-operators \
     --take-over platform-kueue --take-over platform-rhoai-core
   ```

   For each Application the controller sets owner, directory and `main` in one change. The plan also reports one new annotation, `rhai-demo/required-apis`, on six Subscriptions and `DataScienceCluster`. It changes no behavior.
5. **Verify**, which is step 10. Validation passes only if the ApplicationSet owns all five, all are healthy and all follow `main` at its commit. Then the plan reports `Unchanged` five times, and the same `apply` without `--take-over` changes nothing.

   ```bash
   ./deployment/deploy.sh validate 02-openshift-ai
   ```

   ```bash
   ./deployment/deploy.sh plan 02-openshift-ai
   ```

   ```bash
   ./deployment/deploy.sh apply --stage 02-openshift-ai
   ```

| If | Then |
| --- | --- |
| Pinning stops halfway | Repeat 1. To give up, run its first and last command from the Core checkout without `--revision`. Nothing is published yet. |
| The move stops halfway | Moved Applications follow `main` and the others their pinned commit. Both deliver the same resources. The controller continues by itself. `validate` names the Applications that are left: pending while the controller works, failed for mixed revisions once it stopped. Resolve the finding and repeat 4. |
| The new structure was published without the pin | The Applications lose their source and keep their resources. Pin them from the Core checkout, then continue with 3. The move accepts only Applications that are `Synced` and `Healthy`. |
| The test Application does not sync | Stop before 4. Nothing else has moved. Correct Git, or pin it again from the Core checkout. |
| An Application does not sync | Its resources keep running. Prefer to correct Git and repeat 4. |
| The move has to be undone | Follow the rollback. Never publish the `git revert` first. |

**Rollback.** It uses the same commands as the rehearsal. Define [its helpers](tests/rehearsal/README.md#prepare) first. Each command stops if the guard or the commit cannot be verified.

1. Confirm that `validate bootstrap` still reports no overriding policy. Then delete the ApplicationSet. Its Applications and their resources stay.

   ```bash
   load_env && check_oc_logged_in && oc delete applicationset enterprise-ai-platform -n openshift-gitops --cascade=background
   ```

2. Wait until no Application has an `ownerReferences` entry and all five still exist. Stop if one is missing. Its resources stay, and 4 registers it again.
3. Give each of the five its earlier directory and the pinned commit in one patch. The plan from the move shows both. Set `sha` yourself, because the helpers read the present `main`.

   ```bash
   sha=<pinned commit SHA>
   verify_revision && load_env && check_oc_logged_in && oc patch applications.argoproj.io <name> -n openshift-gitops --type=merge -p "{\"spec\":{\"source\":{\"path\":\"<earlier directory>\",\"targetRevision\":\"$sha\"}}}"
   ```

4. From the Core checkout, repeat the first two commands of the pin. The plan must report `Unchanged` five times. Pin the test Application again with the third.
5. Publish the `git revert`, check it out and run the first and last command of the pin without `--revision`.

### What is certain and what is not

An offline rehearsal with the real manifests of both structures and both commands covered the move of the five, an interruption, the rerun and the complete rollback. It imitates Argo CD, so it proves the commands and not the product. The live rehearsal must confirm the rest.

| Behavior | Source | Confirmed by |
| --- | --- | --- |
| `create-update` never deletes an Application, and `preserveResourcesOnDeletion` keeps what it deployed | [Argo CD documentation](https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/applicationset/Controlling-Resource-Modification/) | Rehearsal 4 |
| With the finalizer, a background deletion of the ApplicationSet releases its Applications | [Argo CD documentation](https://argo-cd.readthedocs.io/en/release-3.6/operator-manual/applicationset/Application-Deletion/) | Rehearsal 4 |
| The controller adopts an Application of the same name that has no owner | Source of Argo CD 3.6. **Not documented** by Argo CD or Red Hat. | Rehearsal 2 |
| After the release, the earlier command can manage the Application again without a conflict | Kubernetes server-side apply | Rehearsal 5 |
| The default Argo CD instance runs the controller, and no policy overrides ours | Read on the reference cluster on 2026-12-24, OpenShift GitOps 1.23.1 | `validate bootstrap`, again before the rehearsal and the move |
| A change of directory and owner at the same time keeps all resources | Follows from tracking by Application name. The rehearsal changes only owner and revision. | `bootstrap-smoke-test` for the directory, then the first Application of the move |
| The five behave like one harmless Application | Assumption. They are larger and have sync waves. | Verification, with the rollback ready |

## Move a component later

A new directory changes only the source path. After approval of a [temporary pin](../docs/decisions/0017-git-workflow-and-demo-releases.md#temporary-pins), pin the Platform or solution to the published commit with `apply --stage <current stage> --revision <SHA>`, publish the new directory together with the changed entry in its stage, then apply the stage without `--revision`, which ends the pin. [Another configuration in a later stage](../gitops/README.md#change-a-component-in-a-later-stage) needs no pin, because the earlier directory stays.
