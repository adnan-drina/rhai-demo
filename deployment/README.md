# Deployment

One command deploys, checks and operates the demonstration. Nobody needs to know the directories behind it. If you [share the environment](../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#shared-environment), coordinate an operation before you start it.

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
| `platform` | Every stage of the Platform |
| `openshift-ai-foundation` | The first Platform profile |
| `models-as-a-service` | The second Platform profile, with its usage dashboards. It includes the first. |
| `solutions/ai-appdev`, `demos/ai-ops` | The last stage of that [solution](../gitops/README.md#solutions) or demo |
| `02-openshift-ai` | One stage, with everything before it. The number is optional. |
| `bootstrap` | OpenShift GitOps itself, for `plan`, `validate` and `test` |

Leave out what is not needed to tell a target apart, as in `ai-appdev` or `ai-ops/lightspeed`. A solution and a demo can share a name. The command refuses a name that fits more than one target and lists the full names, such as `solutions/ai-ops` and `demos/ai-ops`. It also refuses what Git does not have yet.

**Before a solution or a demo**, the Platform tests must have ended with exit code 0, either at the end of `apply models-as-a-service --test` or with `test models-as-a-service`. One such result counts for every solution and demo that you start directly after it at the same published commit, as long as nothing of the Platform or its GPU has changed. This is a [gate that a person passes](../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness), and no result is stored. In doubt, run the tests again. Between the two Platform profiles the command runs the tests itself.

**Parts of a deployment**, for a controlled rollout, recovery or a closer look:

- `apply --stage <stage>` deploys only that stage. Everything in the stage before it must be [deployed](#validate), not only started. Otherwise nothing begins.
- `validate --component <ID>` and `test --component <ID>` look at single components of the Platform, a solution or a demo, for example `platform-mlflow`. The ID is enough, because every component belongs to one module. Each is judged as the deployed stage of its module configures it.

| Exit code | Meaning |
| --- | --- |
| 0 | Done: deployed, ready or validated, as the last lines say |
| 1 | Failed or refused. The message names the next action. |
| 2 | Waiting for a new commit to sync, for workloads that are still starting or for paused GPU capacity |

## Start on a new cluster

Order the [RHDP environment](environments/rhdp-aws/README.md), log in, fill in `.env` from [env.example](../env.example) with a password for each demo user, and check out the revision that the owner approved. Then run two commands. The first names the zones for a GPU worker, and the second needs one of them:

```bash
./deployment/deploy.sh bootstrap
```

```bash
./deployment/deploy.sh apply models-as-a-service --gpu <zone> --test
```

`bootstrap` starts with the preflight, which names the zones. The second command deploys both profiles and tests them. **Nobody needs to stay with it.** `apply openshift-ai-foundation` instead ends with the first profile.

**An assignment or an [operating window](../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#operating-window) authorizes the deployment once**, with its repetitions. It covers [what the revision names](../docs/decisions/0012-modular-component-and-deployment-contract.md#deployment-and-lifecycle): the pinned Operator builds and the three [takeovers](../gitops/platform/ARCHITECTURE.md#shared-resource-ownership). With `--gpu` it also needs to cover the cost of one GPU machine, which AWS bills until `gpu pause`. Publish nothing on `main` during the run, or name a [release](../CONTRIBUTING.md#demo-releases) with `--revision`.

### What happens on the way

| When | What the command does |
| --- | --- |
| Before the bootstrap | Compares the pinned Operator builds with the catalogs. OLM never offers a build that a catalog has dropped. A missing build of a solution is only reported. |
| At each stage with Operators | Approves their InstallPlans together, so they install at the same time. Each must contain exactly the pinned build and what Git lists with it. |
| Stage 01 | Takes over the default ingress controller, if Git describes [the load balancer that exists](../gitops/platform/components/redhat-connectivity-link/README.md#operations) |
| Stage 01, last | With `--gpu`, starts the GPU machine and waits for its node, between 2 and 8 minutes |
| Stage 02 | Takes over the two resources that OpenShift AI creates, and [restarts the OpenTelemetry Operator](../gitops/platform/components/observability-operators/README.md#operations) once if it missed cert-manager at its start |
| Stage 04 | [Restarts Gen AI Studio](../gitops/platform/components/openshift-ai/README.md#operations) once if it left tracing off |
| Stage 05 | Shows with a [temporary route](../gitops/platform/components/redhat-connectivity-link/README.md#operations) that the gateway enforces authentication |
| Stage 06 | Deploys the model and removes the temporary route. Without `--gpu` the model stays stopped. |
| Before stage 07 | Runs the functional tests of the Foundation. Nothing of Models-as-a-Service starts before they have passed. |
| At the end | Validates the target. With `--test` it also runs the functional tests, except those of the Foundation that [nothing has affected](../gitops/platform/ARCHITECTURE.md#acceptance) since they passed in this run. |

**It stops** at a build, takeover or owner that Git does not name, a failed check or test, missing GPU capacity at AWS, and an unknown stage of the cluster. Without `--gpu` it stops after stage 06, because the tests need the model. The message names the next action. Rerun the same command, and it continues. A GPU machine that was started keeps running and costs money until `gpu pause`.

**If AWS has no GPU in the zone**, the command fails at once, but OpenShift keeps asking. Run `gpu pause`. Then rerun the command with another zone. Within the agreed limits, this needs no new approval. The command never tries a second zone by itself.

**For a live private inference walkthrough**, deploy only `openshift-ai-foundation` with a GPU. Stage 03 provides the projects and storage connections. Stage 06 adds Qwen. Complete the [private access checks](../gitops/platform/README.md#foundation-checks) before you [continue with MaaS](#continue-with-models-as-a-service). A combined deployment continues automatically. At stage 10, Qwen moves to the MaaS gateway and stops answering on the private gateway.

**What stays with people** — Prepare `.env` and start the deployment. Then use the walkthroughs and review [Foundation](../gitops/platform/README.md#foundation-acceptance) and [MaaS](../gitops/platform/components/models-as-a-service/README.md#profile-acceptance) for acceptance. Tests with service accounts cannot confirm what real users experience.

**Measured on 2026-12-30** — Everything ran on a new environment at `57f6836`, at the first attempt and without a manual step. AWS had a GPU at once.

| Part | Duration |
| --- | --- |
| Bootstrap with its preflight | 2 minutes |
| Both profiles with their tests | 66 minutes |
| — Stage 01, of which object storage takes 13 minutes | 18 minutes |
| — GPU machine, from the request until its node is ready | 2 minutes, and 5 more until Kubernetes offers the GPU |
| — Qwen, from its deployment until it is ready | 19 minutes |
| Order service and Lightspeed | 10 minutes |
| AI Development, then Coolstore with its first pipeline | 24 and 9 minutes |

The final validation passed 146 checks, with 31 Applications synced and healthy. One case has not occurred live: that AWS has no GPU and the command stops at once.

### Continue with the solutions

The solutions need the validated Platform and are independent of each other. Deploy the ones that you need, for example in this order:

1. **AI Ops first, while Qwen runs.** Lightspeed needs an answer from the model for its first start. Deploy `demos/ai-ops`, then `solutions/ai-ops`. The walkthrough shows the last hour of the order service, so that service goes first. The guide names [what to check before and after](../gitops/solutions/ai-ops/README.md#launch-on-a-new-cluster), starting with a plan right after the bootstrap.
2. **AI Development needs no GPU to deploy.** Deploy `solutions/ai-appdev`, then `demos/enterprise-development`. Its [guide](../gitops/solutions/ai-appdev/README.md#deploy) describes both.

### Continue with Models-as-a-Service

`apply models-as-a-service` continues a cluster that has only the Foundation. To go one stage at a time, name them in order: `maas-infrastructure`, `maas-enablement`, `maas-services` and `models-as-a-service`. Each guide has checks for a closer look, such as [Red Hat’s verification of MaaS](../gitops/platform/components/openshift-ai/README.md#after-stage-08) and the [refusals of the MCP servers](../gitops/platform/components/openshift-mcp-servers/README.md#verify-the-refusals-by-hand). Before stage 10 the command itself requires that the gateway enforces authentication and token limits.

If you deploy one stage at a time, confirm that `ai-developer` sees no MaaS model after stage 08. After stage 09, check the [Portal and usage reporting](../gitops/platform/components/openshift-ai/README.md#after-stage-09) and the [MCP servers and gateway](../gitops/platform/components/openshift-mcp-servers/README.md#verify).

After the Foundation has passed its tests once, a paused GPU no longer stops a deployment. The model and its subscriptions then wait, and the target is not ready.

#### Who gets access at stage 10

Git decides this, not the command. The approved revision holds the access of `ai-developers` to Qwen, so stage 10 opens it at once. Usage is recorded from the first request on, because stage 09 comes before.

- **The approved Qwen, deployed again** — Needs no comparison and no new qualification. The revision fixes the model by digest, the serving images through the pinned build of OpenShift AI, and the machine type. A change to one of them needs the [model lifecycle](../gitops/platform/models/README.md#model-lifecycle) before the owner approves the revision.
- **A new candidate** — Give it an identity of its own, as the [FP8 candidate](../gitops/platform/models/qwen3-8-27b-fp8/README.md) had: a model reference, a policy and a subscription under its own name, for evaluators only. The approved model and its consumers stay as they are. [Qualify](#qualify-a-model) the candidate. Running it beside the approved model needs a second GPU worker, which Git no longer has and the owner has to approve. Consumer access follows the approval as a separate change.
- **Never a candidate under the name of an approved model** — Its consumers would reach the candidate at once. Taking their policy and subscription out of Git does not prevent that, because Argo CD never prunes. If their access has to end, follow the [procedure for it](../gitops/platform/models/model-publication/README.md#recovery-and-removal), which includes deleting the policies and checking that they are gone.

Tell nobody about the service before the [mandatory tests](../gitops/platform/ARCHITECTURE.md#acceptance) of the profile have passed. If one fails, [close the access](../gitops/platform/models/model-publication/README.md#recovery-and-removal).

### Add external models

Stage 10 completes the profile. Stage 11 is optional and adds [models of external providers](../gitops/platform/models/external-models/README.md) for evaluators. It needs no GPU, and nothing depends on it. Every request to such a model leaves the cluster and can cost money, so [set the limits at each provider](../gitops/platform/models/external-models/README.md#limit-the-spending) and the three keys in `.env` first.

```bash
./deployment/deploy.sh apply --stage external-models
```

The test sends one paid request to each provider, so it needs approval of the cost and the name of the component:

```bash
./deployment/deploy.sh test --component platform-external-models
```

One refusal needs a running Qwen, and until then this test is pending. `test platform` covers stage 11 as well, but never sends a paid request. It shows the refusals and reports the answers as pending, so it ends with exit code 2.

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

**If the Model Catalog is scaled to zero** — Its controller takes containers that the restart ended for a failed start, and does not try again. This showed as `DataImageInitializationFailed` on 2026-12-28. Ask it for a new attempt, with a value that was not used before, such as the date and time:

```bash
oc annotate catalogs.aihub.opendatahub.io catalog -n rhoai-model-registries aihub.opendatahub.io/retry-activation="restart-$(date +%F-%H%M)" --overwrite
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

**If the environment stopped without `gpu pause`** — AWS can leave the GPU machines stopped, as on 2026-12-29 and 2026-12-30. `gpu status` then says so. If nobody needs the models now, run `gpu pause`. It stops them and removes the machines, without waiting for pods on a stopped machine. This has not run live yet. If the models are needed, start the machines again at AWS. If that is not possible, have OpenShift replace them, one after the other:

```bash
oc delete machines.machine.openshift.io <name from gpu status> -n openshift-machine-api
```

This deletes the old machine with its disk, and AWS bills the new one, so the agreed limits must cover it. It is no way to save cost, because the MachineSet requests a new machine at once. On 2026-12-29 each new machine ran after about a minute, and FP8 and Qwen were ready after 25 and 35 minutes. The models started by themselves.

Otherwise [resume the GPU](#pause-and-resume-the-gpu). Then validate without `--deployed`. Follow the [environment lifecycle](environments/rhdp-aws/README.md#lifecycle) for a rebuild.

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

It then applies the ApplicationSet of the stage. Argo CD starts all its components, and OLM installs their pinned builds at the same time. After that the command goes through the components: each one is synchronized, its `configure` step runs and its resources report ready. The next stage starts only after the last one. Each of these waits may take up to 30 minutes, and a failure ends it at once. The command forces nothing and adopts only the [named resources](../gitops/platform/ARCHITECTURE.md#shared-resource-ownership). A missing permission of Argo CD shows up as the error of its synchronization.

`plan` writes nothing and also works for changes that are not published. It lists new Applications, the resources that would change, Operator builds and the settings that a step would make. Something that needs an API of an earlier stage can only be compared after that stage.

**Approvals.** A deployment covers [what its revision names](#start-on-a-new-cluster) and nothing else.

- **Operator builds** — Only the InstallPlan that the component’s own Subscription names counts, and only if it contains exactly the pinned build and any builds that Git lists with it in `rhai-demo/installs-with`. Subscriptions stay on manual approval, so no later upgrade installs itself.
- **Takeovers** — Only `default-dsci` and `odh-dashboard-config`, which OpenShift AI creates with its [defaults](../gitops/platform/ARCHITECTURE.md#shared-resource-ownership), and `default`, the ingress controller of OpenShift, and only while nothing else owns them. `plan` names them.
- **Cost** — Only `--gpu <zone>` and `gpu resume` start a GPU machine, and never a second one.

**Summary.** `apply` ends with the validation of the target, so the last lines say whether it is ready. While the GPU is paused, the target is deployed but not ready, and the exit code is 2. With `--test` it also runs the functional tests. A rerun after an interruption runs all of them.

**Interruption.** Rerun the same command. It continues at the stage that the cluster is at and changes nothing that already matches.

**Another revision.** Name a [release](../CONTRIBUTING.md#demo-releases) with `--revision <tag>`. The command accepts only an annotated tag that is published and whose commit is on `main`. A commit SHA instead of a tag is a [temporary pin](../docs/decisions/0017-git-workflow-and-demo-releases.md#temporary-pins), which needs owner approval and never counts as a release. Either applies to all Applications of the Platform or of that solution. Move the Platform first. A later run without `--revision` returns them to `main`, and the plan shows that.

## Validate

The command answers one of [three questions](../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness).

| Command | Exit 0 means |
| --- | --- |
| `validate <target> --deployed` | **Deployed.** The configuration is applied. GPU capacity may be paused. |
| `validate <target>` | **Ready.** All services and all required capacity of the target work. No functional test ran. For a solution or demo, validate `platform` as well, because its models and gateways are not part of the target. |
| `test <target>` | **Tested.** Everything is ready, and every functional test that Git has for the target ran and passed. A person decides whether that [accepts a profile](#test). |

**Paused** means that nobody requests a GPU worker, as after `gpu pause`. If one is requested but missing, or offers no GPU, that is a problem of the infrastructure. It stays pending, also with `--deployed`. Only a model that somebody stopped may wait, together with its own reference and the subscriptions that offer nothing else, and only for the reasons that MaaS gives for the missing route of a stopped model. To continue after the first deployment of a model without a GPU, run `gpu pause`, which also stops the model.

Validation is read-only. It reads what the products report:

- **Argo CD** — The ApplicationSet and each Application follow the intended revision, are Synced and Healthy, and have no error.
- **OLM** — The pinned build is installed and `Succeeded`.
- **Custom resources** — Each reports that it is ready, and for its current configuration. Argo CD calls a kind healthy if it has no rule for it, so the command reads the status itself. A resource without a status is pending. Settings of Kubernetes, such as roles and network policies, have none. Five custom resources never report one either. [gitops.sh](lib/gitops.sh) names them with the consumer that shows whether each works. Add a kind there only with such a consumer.
- **What no status shows** — The component’s own step, if it has one

A failure needs a person. Something that is still starting, or that cannot be read, is pending.

## Test

Functional tests show a user outcome, so they write to the cluster. They run with `test`, with `apply --test` and once between the two Platform profiles, and `test <target>` first checks that everything is ready. Use them after the first deployment and after an upgrade.

**A missing or skipped test is never a pass.** The [Platform architecture](../gitops/platform/ARCHITECTURE.md#acceptance) names the mandatory tests of each profile. A test ends with `completed`. One that ends earlier counts as pending. The command ends with a list of the tests that passed, failed or did not complete, and of the components without one. For a target of the Platform it fails if a mandatory test did not run. Tests that passed earlier in the same deployment are listed separately. The acceptance of a profile stays open for a person. If no test covers a target, the command fails as well. No result is stored.

A test removes its buckets, experiments and API keys at every end, also after a failure and after Ctrl+C. If the computer stops, keys and tokens end by themselves after 10 minutes, and a bucket or experiment with the name `functional-test-…` can be left.

| Test | Writes | Cleanup |
| --- | --- | --- |
| `bootstrap` | The Application `bootstrap-smoke-test` with one namespace and one ConfigMap | Stays to show reconciliation after a restart. Remove it with `test bootstrap --remove`. |
| `platform-object-storage` | One ObjectBucketClaim with its bucket in `openshift-storage` | Removed |
| `platform-nvidia-gpu-operator` | Nothing. It needs a running GPU. | — |
| `platform-observability` | One synthetic trace without content. It needs a running GPU. | Expires with the retention |
| `platform-mlflow` | One experiment in the project `model-evaluation` | Deleted with its artifact. MLflow keeps a deleted experiment until garbage collection. |
| `platform-model-qwen3-8-27b` | One API key, once the model uses MaaS. It requests one or two tokens and sends three short synthetic prompts, which needs a running GPU. | The key is revoked, and the tokens expire after 10 minutes |
| `platform-maas` | One API key. It sends a few prompts and uses up the small budget of the check account, which needs a running GPU. | The key is revoked as part of the test. The budget returns within about two minutes. |
| `platform-model-publication` | One API key. It requests two tokens and sends a few short prompts, which needs a running GPU. | The key is revoked, and the tokens expire after 10 minutes |
| `platform-mcp-servers` | Nothing. It requests three tokens and only reads, also through the MCP Gateway. | The tokens expire after 10 minutes |
| `platform-external-models` | Two API keys. It requests two tokens. Only if you name this component, it also sends one short prompt to each provider, less than a cent in all. One check needs a running GPU. | Both keys are revoked, and the tokens expire after 10 minutes |

## Qualify a model

```bash
./deployment/deploy.sh qualify
```

This runs the four [benchmarks](../gitops/platform/components/evalhub/README.md#architecture) one after the other through Models-as-a-Service. Name one or more to run only those, for example `qualify latency`. It needs a running GPU and stage 10, and can take more than an hour. Keep the terminal open. It measures `qwen3-8-27b`. Name another model of `private-models` first, as in `qualify --model <name> latency`.

- **One candidate** — It starts only if this checkout is the published commit and the model and its publication are ready there. It compares the artifact and the configuration of the model again after each run. If they changed, it stops, and that run is no evidence.
- **No key to handle** — The service account `model-evaluator` gets a key for at most four hours, of the one subscription that gives it this model. The command hands it to EvalHub as the Secret `model-access`, checks one real answer first, and never shows it.
- **Cleanup** — At the end, after a failure and after Ctrl+C, it cancels the open run, revokes the key and removes the Secret. If the computer stops, the key ends by itself and the next `qualify` removes the rest.
- **Limits** — It does not start while another evaluation is running, and leaves a Secret `model-access` that someone else created alone.

It measures and records. The approved Qwen [needs no new run](#who-gets-access-at-stage-10) on another cluster. A person decides about the [promotion](../gitops/platform/models/README.md#model-lifecycle).

## Pause and resume the GPU

```bash
./deployment/deploy.sh gpu status
```

`gpu pause` stops the models and removes the GPU machine. Run it before every shutdown of the environment. `gpu resume` starts billing, so it needs a zone, `--accept-cost` and an authorization of the cost, such as an [operating window](../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#operating-window). `apply --gpu <zone>` does the same as part of a deployment. No other command starts a GPU. See [GPU workers](../gitops/platform/cluster-configs/gpu-workers/README.md#operations).

## What is where

| Path | Holds |
| --- | --- |
| [deploy.sh](deploy.sh) | The only command that people use. It resolves names and options, passes the work on and stays small. |
| [bootstrap/](bootstrap/README.md) | The OpenShift GitOps installation, which has its own lifecycle. Its command and tests are with the others. |
| [environments/](environments/) | Where to deploy and what the provider supplies, one directory each |
| [commands/](commands/) | One file for each command, and the [component check](commands/check-components.sh) of the files in Git |
| [lib/](lib/) | Shared functions: the cluster [guard](lib/guard.sh), [reporting and cluster reads](lib/common.sh), [stages and components](lib/gitops.sh) and the [bootstrap](lib/bootstrap.sh) |
| [lib/platform/](lib/platform/) | The few steps that single Platform components need beside their manifests, grouped by topic |
| `lib/<solution>/` | The same for a solution, such as `lib/ai-ops/`. The solution [owns it](../docs/decisions/0020-repository-layout-and-component-ownership.md#decision) and creates it with the first step. |
| [tests/functional/](tests/functional/) | One file for each component with a functional test, named after its ID |

## What the scripts add

Under [ADR 0024](../docs/decisions/0024-prefer-supported-native-capabilities.md) the scripts hold only what the products do not provide. Reconsider this list at every upgrade.

| Added | Why the product is not enough (OpenShift GitOps 1.23) |
| --- | --- |
| Cluster and user guard | `oc` writes to whatever cluster the current login points at |
| Order of the stages and checks between them | An ApplicationSet creates its Applications in any order. Progressive syncs would wait, but Red Hat lists them as a [Technology Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/whats_new-compatibility_and_support_matrix). |
| InstallPlan approval | OLM approves updates automatically or waits for a person. The command approves only the build that Git pins. |
| Ownership and takeover checks | Argo CD adopts existing resources of the same name without asking |
| Installed builds and the status of custom resources | Argo CD reports `Healthy` for every kind that it has no rule for. OLM may install another build than the one in Git. |
| Published commit | Argo CD reads GitHub and knows nothing about the checkout that a person reviewed |
| Steps of some components | See the exceptions below. Each component README explains its own. |
| Pausing the GPU | It costs money while it runs, so a person decides |
| Two restarts during the installation | The OpenTelemetry Operator and Gen AI Studio look for a dependency only when they start. The owner [approved](../docs/decisions/0012-modular-component-and-deployment-contract.md#deployment-and-lifecycle) one restart of each, only if the symptom is there. |

Everything else is declared in Git by [one owner](../docs/decisions/0012-modular-component-and-deployment-contract.md#ownership). These are the only writes outside Git, and none touches a resource of another component, except for the two approved restarts above.

| Written at run time | Why it cannot be in Git |
| --- | --- |
| TLS settings on the `Authorino` that Kuadrant creates, the CA on its Deployment, and the certificate request on its Service | Kuadrant generates both. Red Hat’s procedure changes them after installation. |
| One entry for each of our Operators in the console’s list of plugins | OpenShift owns the list, and each Operator owns its entry |
| The demo users, and `ai-admin` as a member of `rhods-admins` | Git holds no passwords, and OpenShift AI creates the group |
| Entries in the model registry, and their IDs as labels on the private model | The registry keeps its entries in a database and assigns the IDs. The component labels its own model. |
| GPU MachineSets, their size and the pause of a model | They depend on the cluster’s zones and image, and a person decides about the cost |
| Database credentials, the storage connections of `demo-sandbox` and the keys of the external providers, once | Secrets stay out of Git |
| A copy of the public issuer certificate for the MCP Gateway | OpenShift creates it in a ConfigMap, and the gateway reads only a Secret |
| The telemetry of the MaaS tenant, the CA of the store for usage logs, and the login of the page Usage ([MAAS-4](../gitops/platform/components/openshift-ai/README.md#login-of-the-page-usage)) | OpenShift AI creates these resources and offers no setting that Git could own |
| Entries in the MCP registry | MLflow keeps them in its database |
| For GitLab: the credentials of its database, object storage and sign-in, its client in Keycloak, its host name, and its link in the application menu | Secrets stay out of Git, and the cluster assigns the host |
| For Dev Spaces: its application in GitLab and the Secret for it | GitLab issues the credentials when the application is registered |
| For Developer Hub: its Secret, its client in Keycloak and its link in the application menu | Secrets stay out of Git, and the cluster assigns the address |
| For SonarQube, Coolstore and OpenShift Lightspeed: their credentials and accounts, and the Application of Coolstore. The guides of [AI Development](../gitops/solutions/ai-appdev/README.md) and [AI Ops](../gitops/solutions/ai-ops/README.md) name each. | Secrets stay out of Git, and GitLab, SonarQube and MaaS issue the credentials |
| The temporary route `authentication-check`, from stage 05 to stage 06 | It only proves the authentication of the gateway and must not stay |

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
| `test_…` | A user outcome. Document its identity, side effects and cleanup. If it leaves something behind, it defines `undo`, which runs at every end. Its last line is `completed`. A deployment never runs it unasked. |

The files of all modules are loaded together, so they only define functions. Put the name of the solution into every helper. Keep the special case of a component out of the shared functions. A function that a second owner needs moves to `lib/`.

### Write it

- Use Bash with `set -euo pipefail` and resolve paths from the script. Use `oc` with explicit namespaces, `jq` for JSON, Ruby’s standard YAML library for YAML, `curl` for HTTP and Git for revision checks. Reach Argo CD through the OpenShift API, not its own CLI. A library changes nothing when someone sources it.
- Call the guard before any other cluster call and abort on any error. Never switch target or identity after that. Use bounded requests and waits.
- Check ownership and prerequisites before the first write. A rerun continues and changes nothing that already matches. Keep persistent state in GitOps.
- Read-only commands stay read-only. Billing and a removal each need the option that names them. A deployment approves only the builds and takeovers that Git names.
- Decide on exit codes and structured data, never on the text that a command prints for people.
- Exit 0 when done, 1 for failure and 2 for waiting. Only 0 releases the next stage, and an unknown state is pending. Name the next action in every message.
- Read targets and components from the stages in Git, never from a list of your own.
- Pass sensitive data through protected input streams, never through arguments, logs or shell traces.
- Try a change live through `deploy.sh`: `plan` first, then the command and a rerun.

## Another stage

The command knows the stage of a cluster only if the components and paths of its ApplicationSet match exactly one stage in Git. Otherwise it reports `unknown`, changes nothing and leaves the comparison to a person. It never picks the closest stage.

So do not change the list of components or a path in a stage that a cluster already uses. Add a later stage, which may also only [change a configuration](../gitops/README.md#change-a-component-in-a-later-stage). Changes to the files below a path are no problem.

Moving a directory changes the path in every stage that names it, so afterwards no stage matches a cluster that is already deployed. The command has no way past that. Agree the procedure with the owner before such a move.
