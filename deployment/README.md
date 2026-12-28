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
| `qualify [<benchmark>...]` | Measures the [restricted model](#qualify-a-model) and records the results in MLflow | Yes, evaluation jobs and temporary credentials |
| `gpu status` | Shows whether GPU capacity is running | No |
| `gpu pause`, `gpu resume` | Stops or starts GPU capacity | Yes |

**A target** names what you want. `help` lists all of them, because they come from the stages in Git.

| Target | Means |
| --- | --- |
| `platform` | Every stage of the Platform that Git has |
| `openshift-ai-foundation` | The first Platform profile |
| `models-as-a-service` | The second Platform profile, with its usage dashboards. On a new cluster, deploy its [stages one by one](#continue-with-models-as-a-service). |
| The directory name of a [solution](../gitops/README.md#solutions) | That solution, once it has a stage |
| `01-operators` | One stage, with everything before it. The number is optional. |
| `bootstrap` | OpenShift GitOps itself, for `plan`, `validate` and `test` |

If two targets share a name, put the first part in front, as in `platform/01-operators`. The command refuses what Git does not have yet.

**Before the next profile, a solution or a demo**, run `test` for the profile below it with a running GPU. This is a [gate that a person passes](../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness). The command does not repeat those tests.

**Parts of a deployment**, for a controlled rollout, recovery or a closer look:

- `apply --stage <stage>` deploys only that stage. Everything in the stage before it must be [deployed](#validate), not only started. Otherwise nothing begins.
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
./deployment/deploy.sh apply inference-and-evaluation
```

This ends after stage 07, before the first model. Start the [GPU](#pause-and-resume-the-gpu), then deploy the model with stage 08:

```bash
./deployment/deploy.sh apply openshift-ai-foundation
```

`bootstrap` and `apply` stop with exit code 2 whenever a person has to approve something, and name the option for it. Add it and rerun the same command. It continues where it stopped. A GPU machine starts only with its own command. Without it the foundation is deployed, but not ready. Once the model runs:

```bash
./deployment/deploy.sh validate openshift-ai-foundation
```

```bash
./deployment/deploy.sh test openshift-ai-foundation
```

`apply openshift-ai-foundation --test` combines the last three steps on a cluster with a running GPU.

### Where a person steps in

The result is what the [Foundation delivers](../gitops/platform/README.md#the-foundation-in-detail). A new cluster needs these steps on the way, in this order. Each needs approval. Rerun `apply` after each stop.

| When | What to do |
| --- | --- |
| Before the start | Prepare the [environment](environments/rhdp-aws/README.md), fill in `.env` from [env.example](../env.example) with a password for each demo user, then run the bootstrap |
| After the bootstrap | [Compare the pinned Operator builds with the catalogs](#compare-the-operator-builds) of this cluster |
| At each Operator | [Approve its build](#deploy). The plan lists all of them. Review the dependencies of `odf-operator` with it, because this approval [includes them](../gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies). |
| Stage 01 | [Take over the default ingress controller](../gitops/platform/components/redhat-connectivity-link/README.md#operations), so that Git can set its timeout |
| Stage 02 | [Take over](#deploy) the two resources that OpenShift AI creates |
| Stage 02 stops, because `DSCInitialization` is not ready | [Restart the OpenTelemetry Operator](../gitops/platform/components/observability-operators/README.md#operations) once. OpenShift AI can need 17 minutes to try again. |
| Stage 07 stops at `platform-inference-services` | [Create a temporary route](../gitops/platform/components/redhat-connectivity-link/README.md#operations), which shows that the gateway enforces authentication |
| After stage 07 | [Restart Gen AI Studio](../gitops/platform/components/openshift-ai/README.md#operations) once, if its log shows that tracing is off. Nothing stops without it, but no trace of a Playground arrives. |
| Before stage 08 | [Start the GPU](#pause-and-resume-the-gpu), which costs money |
| Stage 08 | Deploy the model. Its first start can outlast the wait, so rerun the command. |
| The model runs | [Delete the temporary route and check authentication again](../gitops/platform/components/redhat-connectivity-link/README.md#operations) |
| At the end | Run the [five functional tests](#test) and follow the [walkthrough](../demos/enterprise-ai-platform/README.md#foundation-acceptance). The owner accepts the Foundation. |

The reference cluster grew over several days, so this order combines its records with what the checks require. The [first fresh environment](../BACKLOG.md#rhdp-validation) has to confirm it. There the Foundation is deployed and accepted on its own before Models-as-a-Service follows. The two restarts and the route stay manual until then.

### Compare the Operator builds

A catalog can drop an old build. OLM then never offers it, and `apply` waits until it gives up. This command only reads. It lists each build that a Subscription in Git pins and no catalog offers:

```bash
git ls-files -z '*.yaml' | xargs -0 ruby -ryaml -e 'ARGV.each { |f| YAML.load_stream(File.read(f)) { |r| puts r["spec"]["startingCSV"] if r.is_a?(Hash) && r["kind"] == "Subscription" } }' | grep -vxFf <(oc get packagemanifests -n openshift-marketplace -o json | jq -r '.items[].status.channels[].entries[]?.name')
```

*Expect* no output. If a build is listed, stop. The owner decides about another one under [ADR 0015](../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). On 2026-12-28 the catalogs of the reference cluster offered all of them.

### Continue with Models-as-a-Service

Start after the owner accepted the Foundation, with the model running. Review `plan models-as-a-service` first. Then deploy one stage after the other, because a person checks the result in between.

| Command | What to do afterwards |
| --- | --- |
| `apply maas-infrastructure` | [Check the public entry and Authorino](../gitops/platform/components/redhat-connectivity-link/README.md#verify) once |
| `apply maas-enablement` | Follow [Red Hat’s verification](../gitops/platform/components/openshift-ai/README.md#after-stage-10). An unenforced policy blocks the next stage. |
| `apply maas-publication` | **First read [who gets access at stage 11](#who-gets-access-at-stage-11).** Then run `test maas-publication`. |
| `qualify` | Only for a new candidate: [measure the model](#qualify-a-model). A person decides about the [promotion](../gitops/platform/models/README.md#model-lifecycle). |
| `apply maas-usage` | [Approve the Loki Operator](#deploy) in stage 12, then check the [usage dashboards](../gitops/platform/components/openshift-ai/README.md#usage-dashboards). |
| `apply models-as-a-service` | Run `test --component platform-mcp-servers`, then [check the refusals](../gitops/platform/components/openshift-mcp-servers/README.md#verify-the-refusals-by-hand) once |

With a paused GPU these stages can still be deployed. The model and its subscriptions then wait, and the target is not ready. A usage record needs a request to a model.

#### Who gets access at stage 11

Git decides this, not the command. Since the [promotion](../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision) of Qwen, Git also holds the access of `ai-developers`. **Stage 11 therefore opens Qwen to them at once**, before any test has run on that cluster. Decide first which case applies.

**A new candidate, qualified for the first time** — Git must hold no access for consumers. Take the policy and the subscription of the developers out of [model-publication](../gitops/platform/models/model-publication/README.md#developer-access) and publish that reviewed change before stage 11. Then only evaluators and automated checks reach the model. Qualify it. Consumer access follows the approval as a separate change.

**The approved Qwen, deployed again** — The approval [can be reused](../gitops/platform/models/README.md#model-lifecycle) without a new qualification, but only if all of this is the same as [approved](../gitops/platform/models/qwen3-8-27b/README.md#promotion-decision):

| What | How to compare it before stage 11 |
| --- | --- |
| Artifact and serving configuration | The first command below prints nothing. It also covers the versions of the products. |
| Audience and budget | The second command prints only the files for coding assistants and OpenShift Lightspeed and the `kustomization.yaml` that lists them. The owner approved both later on 2026-12-28. |
| Running images | The third command prints the [recorded digests](../gitops/platform/models/qwen3-8-27b/README.md#what-ran-at-the-qualification) |
| Hardware | The fourth command prints the [recorded GPU and machine type](../gitops/platform/models/qwen3-8-27b/README.md#what-ran-at-the-qualification) |
| Intended use | A person confirms chat and demonstrations, with synthetic data |

```bash
git diff --stat ea7e8a9 HEAD -- gitops/platform/models/qwen3-8-27b gitops/platform/cluster-configs/hardware-profiles gitops/platform/cluster-configs/gpu-workers ':(glob)gitops/platform/components/**/*subscription.yaml' ':(exclude)*.md'
```

```bash
git diff --stat 3b206c0 HEAD -- gitops/platform/models/model-publication ':(exclude)*.md'
```

```bash
oc get pods -n private-models -l app.kubernetes.io/name=qwen3-8-27b -o json | jq -r '.items[].spec.containers[].image'
```

```bash
oc get nodes -l nvidia.com/gpu.present=true -L nvidia.com/gpu.product,node.kubernetes.io/instance-type
```

**If anything differs, stop before stage 11 and report it.** The owner decides whether the difference is material. Until then the candidate counts as new.

The approval carries over, the evidence for access control does not. Right after stage 11 run both [mandatory tests](../gitops/platform/ARCHITECTURE.md#acceptance), and tell nobody about the service before they pass. If one fails, [close the access](../gitops/platform/models/model-publication/README.md#recovery-and-removal).

### Add external models

Stage 14 completes the profile. Stage 15 is optional and adds [models of external providers](../gitops/platform/models/external-models/README.md) for evaluators. It needs no GPU, and nothing depends on it. Every request to such a model leaves the cluster and can cost money, so [set the limits at each provider](../gitops/platform/models/external-models/README.md#limit-the-spending) and the three keys in `.env` first.

```bash
./deployment/deploy.sh apply --stage external-models
```

The test sends one paid request to each provider, so it needs approval of the cost and the name of the component:

```bash
./deployment/deploy.sh test --component platform-external-models
```

One refusal needs a running Qwen, and until then this test is pending. `test platform` covers stage 15 as well, but never sends a paid request. It shows the refusals and reports the answers as pending, so it ends with exit code 2.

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

Argo CD restores the desired state by itself, so nothing has to be deployed again.

**If the Model Catalog is scaled to zero** — Its controller takes containers that the restart ended for a failed start, and does not try again. This showed as `DataImageInitializationFailed` on 2026-12-28. Ask it for a new attempt, with a value that was not used before, such as the date:

```bash
oc annotate catalogs.aihub.opendatahub.io catalog -n rhoai-model-registries aihub.opendatahub.io/retry-activation="restart-$(date +%F)" --overwrite
```

That took half a minute, and the catalog needed about two more to load the models. The retry comes from the [documentation of the controller](https://github.com/red-hat-data-services/model-registry-operator/blob/rhoai-3.6/docs/catalog-image-activation.md#failure-and-recovery). Red Hat’s product documentation does not mention it.

**If OpenShift AI reports `ogx` as degraded** — First check that the Playground server it names is ready. The OGX module does not notice when a server recovers, but it checks again after any change to its own resource. Add an annotation and remove it:

```bash
oc annotate ogxs.components.platform.opendatahub.io default-ogx rhai-demo/refresh=now --overwrite
```

```bash
oc annotate ogxs.components.platform.opendatahub.io default-ogx rhai-demo/refresh-
```

On 2026-12-28 the status was correct seconds later, and OpenShift AI was ready. This follows from the source of the module. Red Hat does not document it.

Then [resume the GPU](#pause-and-resume-the-gpu) and validate without `--deployed`. Follow the [environment lifecycle](environments/rhdp-aws/README.md#lifecycle) for a rebuild.

## Deploy

A stage includes all earlier ones. `apply` starts at the stage that the cluster is at and walks up to the target. For each stage it applies the ApplicationSet, and Argo CD creates the resources from the [published commit](../CONTRIBUTING.md#argo-cd-revisions). The [Platform stages](../gitops/platform/ARCHITECTURE.md#deployment-stages) and [readiness gates](../gitops/platform/ARCHITECTURE.md#readiness-gates) define the order.

**Before the first write** the command checks:

- the components in Git, the cluster and user guard, and OpenShift GitOps
- that this checkout matches the published commit that Argo CD reads. Publish a change first.
- that the cluster is not at a later stage than the target

**Before each stage** it checks its components:

- Every existing resource belongs to the component, because Argo CD would take over anything else silently.
- No other Subscription installs the same Operator.
- The prerequisites of a component that has a [step](#add-a-component-step) for them are met.

It then applies the ApplicationSet of the stage and follows one component after the other: Argo CD synchronizes it, OLM installs the approved build, its `configure` step runs and its resources report ready. The next stage starts only after that. The command deletes, forces and adopts nothing on its own. A missing permission of Argo CD shows up as the error of its synchronization.

`plan` writes nothing and also works for changes that are not published. It lists new Applications, the resources that would change, Operator builds that need approval and the settings that a step would make. Something that needs an API of an earlier stage can only be compared after that stage.

**Approvals.** Starting a deployment approves nothing. Each of these needs its own option, which names exactly one thing. Repeat it for more. `plan` lists every Operator build up to the target, so approvals that the owner has already given can be named from the start. The two resources of OpenShift AI appear in a plan only after its Operator has created them.

| Option | Approves |
| --- | --- |
| `--approve-install-plan <build>` | The installation of this Operator build. Only the InstallPlan that the component’s own Subscription names counts, and only if it contains exactly the pinned build and any builds that Git lists with it in `rhai-demo/installs-with`. |
| `--take-over <name>` | Managing an existing resource from Git. This is possible only for `default-dsci` and `odh-dashboard-config`, which OpenShift AI creates with its [defaults](../gitops/platform/ARCHITECTURE.md#shared-resource-ownership), and for `default`, the ingress controller of OpenShift. The plan names the resource. `oc diff` shows its settings. |
| `gpu resume --zone <zone> --accept-cost` | One GPU machine that AWS bills |

```bash
./deployment/deploy.sh apply openshift-ai-foundation --approve-install-plan kueue-operator.v1.5.1
```

**Summary.** `apply` ends with the validation of the target, so the last lines say whether it is ready. While the GPU is paused, the target is deployed but not ready, and the exit code is 2. With `--test` it also runs the functional tests.

**Interruption.** Rerun the same command. It continues at the stage that the cluster is at and changes nothing that already matches.

**Another revision.** Name a [release](../CONTRIBUTING.md#demo-releases) with `--revision <tag>`. The command accepts only an annotated tag that is published and whose commit is on `main`. A commit SHA instead of a tag is a [temporary pin](../docs/decisions/0017-git-workflow-and-demo-releases.md#temporary-pins), which needs owner approval and never counts as a release. Either applies to all Applications of the Platform or of that solution. Move the Platform first. A later run without `--revision` returns them to `main`, and the plan shows that.

## Validate

The command answers one of [three questions](../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness).

| Command | Exit 0 means |
| --- | --- |
| `validate <target> --deployed` | **Deployed.** The configuration is applied. GPU capacity may be paused. |
| `validate <target>` | **Ready.** All services and all required capacity work. No functional test ran. |
| `test <target>` | **Tested.** Everything is ready, and every functional test that Git has for the target ran and passed. A person decides whether that [accepts a profile](#test). |

**Paused** means that nobody requests a GPU worker, as after `gpu pause`. If one is requested but missing, or offers no GPU, that is a problem of the infrastructure. It stays pending, also with `--deployed`. Only a model that somebody stopped may wait, together with its reference and its subscriptions. To continue after the first deployment of a model without a GPU, run `gpu pause`, which also stops the model.

Validation is read-only. It reads what the products report:

- **Argo CD** — The ApplicationSet and each Application follow the intended revision, are Synced and Healthy, and have no error.
- **OLM** — The pinned build is installed and `Succeeded`.
- **Custom resources** — None reports a problem. Argo CD calls a kind healthy if it has no rule for it, so the command reads the status itself. A kind that never reports one is no finding. The functional tests show whether it works.
- **What no status shows** — The component’s own step, if it has one

A failure needs a person. Something that is still starting, or that cannot be read, is pending.

## Test

Functional tests show a user outcome, so they write to the cluster. They run only with `test` or `apply --test`, and `test <target>` first checks that everything is ready. Use them after the first deployment and after an upgrade.

**A missing or skipped test is never a pass.** The [Platform architecture](../gitops/platform/ARCHITECTURE.md#acceptance) names the mandatory tests of each profile. A test ends with `completed`. One that ends earlier counts as pending. The command ends with a list of the tests that passed, failed or did not complete, and of the components without one. The acceptance of a profile stays open for a person, who compares the list with the mandatory tests. If no test covers a target, the command fails. No result is stored.

| Test | Writes | Cleanup |
| --- | --- | --- |
| `bootstrap` | The Application `bootstrap-smoke-test` with one namespace and one ConfigMap | Stays to show reconciliation after a restart. Remove it with `test bootstrap --remove`. |
| `platform-object-storage` | One ObjectBucketClaim with its bucket in `openshift-storage` | Removed at the end, also after a failure |
| `platform-nvidia-gpu-operator` | Nothing. It needs a running GPU. | — |
| `platform-observability` | One synthetic trace without content | Expires with the retention |
| `platform-mlflow` | One experiment in the project `model-evaluation` | Deleted at the end. MLflow keeps a deleted experiment until garbage collection. |
| `platform-model-qwen3-8-27b` | Nothing. It requests two tokens and sends three short synthetic prompts, which needs a running GPU. | The tokens expire after 10 minutes |
| `platform-maas` | Two API keys. It sends a few short prompts and uses up the small budget of the check account, which needs a running GPU. | Both keys are revoked. The budget returns within about two minutes. |
| `platform-model-publication` | One API key. It requests two tokens and sends a few short prompts, which needs a running GPU. | The key is revoked, and the tokens expire after 10 minutes |
| `platform-mcp-servers` | Nothing. It requests three tokens and only reads, also through the MCP Gateway. | The tokens expire after 10 minutes |
| `platform-external-models` | Two API keys. It requests two tokens. Only if you name this component, it also sends one short prompt to each provider, less than a cent in all. One check needs a running GPU. | Both keys are revoked, and the tokens expire after 10 minutes |

## Qualify a model

```bash
./deployment/deploy.sh qualify
```

This runs the four [benchmarks](../gitops/platform/components/evalhub/README.md#architecture) one after the other through Models-as-a-Service. Name one or more to run only those, for example `qualify latency`. It needs a running GPU and stage 11, and can take more than an hour. Keep the terminal open.

- **One candidate** — It starts only if this checkout is the published commit and the model and its publication are ready there. It compares the artifact and the configuration of the model again after each run. If they changed, it stops, and that run is no evidence.
- **No key to handle** — The service account `model-evaluator` gets a key of the subscription `evaluators` for at most four hours. The command hands it to EvalHub as the Secret `model-access`, checks one real answer first, and never shows it.
- **Cleanup** — At the end, after a failure and after Ctrl+C, it cancels the open run, revokes the key and removes the Secret. If the computer stops, the key ends by itself and the next `qualify` removes the rest.
- **Limits** — It does not start while another evaluation is running, and leaves a Secret `model-access` that someone else created alone.

It measures and records. The approved Qwen [needs no new run](#who-gets-access-at-stage-11) on another cluster. A person decides about the [promotion](../gitops/platform/models/README.md#model-lifecycle).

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
| [commands/](commands/) | One file for each command, and the [component check](commands/check-components.sh) of the files in Git |
| [lib/](lib/) | Shared functions: the cluster [guard](lib/guard.sh), [reporting and cluster reads](lib/common.sh), [stages and components](lib/gitops.sh) and the [bootstrap](lib/bootstrap.sh) |
| [lib/platform/](lib/platform/) | The few steps that single Platform components need beside their manifests, grouped by topic |
| `lib/<solution>/` | The same for a solution, such as `lib/ai-ops/`. Its [agent](../docs/decisions/0020-repository-layout-and-component-ownership.md#decision) owns it and creates it with the first step. |
| [tests/functional/](tests/functional/) | One file for each component with a functional test, named after its ID |

## What the scripts add

Under [ADR 0024](../docs/decisions/0024-prefer-supported-native-capabilities.md) the scripts hold only what the products do not provide. Reconsider this list at every upgrade.

| Added | Why the product is not enough (OpenShift GitOps 1.23) |
| --- | --- |
| Cluster and user guard | `oc` writes to whatever cluster the current login points at |
| Order of the stages and checks between them | An ApplicationSet creates its Applications in any order. Progressive syncs would wait, but Red Hat lists them as a [Technology Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/whats_new-compatibility_and_support_matrix). |
| InstallPlan approval | OLM approves updates automatically or waits for a person. Only the build that Git pins may be approved. |
| Ownership and takeover checks | Argo CD adopts existing resources of the same name without asking |
| Installed builds and the status of custom resources | Argo CD reports `Healthy` for every kind that it has no rule for. OLM may install another build than the one in Git. |
| Published commit | Argo CD reads GitHub and knows nothing about the checkout that a person reviewed |
| Steps of some components | See the exceptions below. Each component README explains its own. |
| Pausing the GPU | It costs money while it runs, so a person decides |

Everything else is declared in Git by [one owner](../docs/decisions/0012-modular-component-and-deployment-contract.md#ownership). These are the only writes outside Git, and none touches a resource of another component.

| Written at run time | Why it cannot be in Git |
| --- | --- |
| TLS settings on the `Authorino` that Kuadrant creates, and the certificate request on its Service | Kuadrant generates both. Red Hat’s procedure changes them after installation. |
| One entry for each of our Operators in the console’s list of plugins | OpenShift owns the list, and each Operator owns its entry |
| The demo users, and `ai-admin` as a member of `rhods-admins` | Git holds no passwords, and OpenShift AI creates the group |
| Entries in the model registry, and their IDs as labels on the private model | The registry keeps its entries in a database and assigns the IDs. The component labels its own model. |
| GPU MachineSets, their size and the pause of a model | They depend on the cluster’s zones and image, and a person decides about the cost |
| Database credentials, the storage connections of `demo-sandbox` and the keys of the external providers, once | Secrets stay out of Git |
| A copy of the public issuer certificate for the MCP Gateway | OpenShift creates it in a ConfigMap, and the gateway reads only a Secret |
| The telemetry of the MaaS tenant, and the CA of the store for usage logs | OpenShift AI creates both resources and offers no setting that Git could own |
| Entries in the MCP registry | MLflow keeps them in its database |

The command applies the ApplicationSet itself. An App of Apps would have to manage objects in the Argo CD namespace, which the project’s [AppProject](bootstrap/instance/app-project.yaml) rules out on purpose.

### What the controller must allow

The [ApplicationSet](../gitops/platform/argocd/base/applicationset.yaml) never deletes an Application or its resources. The default controller of OpenShift GitOps respects these settings. A policy or a dry run on the controller itself would overrule them, so add neither.

| Setting | Why |
| --- | --- |
| `applicationsSync: create-update` | The controller creates and updates Applications and never deletes them |
| `preserveResourcesOnDeletion: true` | Applications get no finalizer, so their resources survive even if an Application is lost |
| The finalizer on the ApplicationSet, and deletion in the background | Without them Kubernetes deletes the Applications together with their owner |

Always delete the ApplicationSet with `--cascade=background`, never with `foreground` and never by removing its finalizer.

## Change the automation

[ADR 0009](../docs/decisions/0009-bash-first-automation.md) sets the direction. Argo CD, Kustomize and OLM come first. Add only what they cannot do, and record why [above](#what-the-scripts-add).

### Add a component step

A component needs none. Before adding one, show that neither a manifest nor the shared checks can do its work. Write a function that carries the component ID, such as `configure_platform_mlflow`, and explain and link it in the component README. It never changes a resource of another component.

| Step | Only for |
| --- | --- |
| `preflight_…` | A prerequisite that neither OLM nor Argo CD checks. Read-only. With `--plan` it may only name what it would check. |
| `configure_…` | What Git cannot declare. Describe side effects and rerun behavior above the function. It never waits for a condition that it must first establish itself. |
| `validate_…` | What no status shows. Read-only. |
| `test_…` | A user outcome. Document its identity, side effects and cleanup. Its last line is `completed`. A deployment never runs it unasked. |

The files of all modules are loaded together, so they only define functions. Put the name of the solution into every helper. Keep the special case of a component out of the shared functions. A function that a second owner needs moves to `lib/`.

### Write it

- Use Bash with `set -euo pipefail` and resolve paths from the script. Use `oc` with explicit namespaces, `jq` for JSON, Ruby’s standard YAML library for YAML, `curl` for HTTP and Git for revision checks. Reach Argo CD through the OpenShift API, not its own CLI. A library changes nothing when someone sources it.
- Call the guard before any other cluster call and abort on any error. Never switch target or identity after that. Use bounded requests and waits.
- Check ownership and prerequisites before the first write. A rerun continues and changes nothing that already matches. Keep persistent state in GitOps.
- Read-only commands stay read-only. Billing, an InstallPlan, a takeover, model access and a removal each need the option that names them.
- Decide on exit codes and structured data, never on the text that a command prints for people.
- Exit 0 when done, 1 for failure and 2 for waiting. Only 0 releases the next stage, and an unknown state is pending. Name the next action in every message.
- Read targets and components from the stages in Git, never from a list of your own.
- Pass sensitive data through protected input streams, never through arguments, logs or shell traces.
- Try a change live through `deploy.sh`: `plan` first, then the command and a rerun.

## Another stage

The command knows the stage of a cluster only if the components and paths of its ApplicationSet match exactly one stage in Git. Otherwise it reports `unknown`, changes nothing and leaves the comparison to a person. It never picks the closest stage.

So do not change the list of components or a path in a stage that a cluster already uses. Add a later stage, which may also only [change a configuration](../gitops/README.md#change-a-component-in-a-later-stage). Changes to the files below a path are no problem.

Moving a directory changes the path in every stage that names it, so afterwards no stage matches a cluster that is already deployed. The command has no way past that. Agree the procedure with the owner before such a move.
