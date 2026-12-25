# Deployment

Start with the [RHDP environment](environments/rhdp-aws/README.md), run its [preflight](environments/rhdp-aws/README.md#preflight) and continue with [GitOps bootstrap](../gitops/bootstrap/README.md). Follow the [two Platform profiles](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#deployment-profiles) and verify [readiness](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#readiness-gates) before enabling consumers.

| Directory | Purpose |
| --- | --- |
| [environments/](environments/) | Where to deploy and what the provider supplies |
| [profiles/](profiles/README.md) | Which components to select, including mandatory Platform dependencies |
| [scripts/](scripts/) | The two commands below, the [environment preflight](scripts/preflight.sh), the [component check](scripts/validate-components.sh), offline tests and the shared libraries for the [cluster guard](scripts/lib.sh), [operations](scripts/operations.sh), [components](scripts/components.sh), the [model registry](scripts/registry.sh) and [GPU workers](scripts/gpu-workers.sh) |

[Bootstrap](../gitops/bootstrap/README.md#deploy) has its own scripts because it runs before any Application exists. Everything after it uses the two commands below.

## Deploy a component

[deploy.sh](scripts/deploy.sh) deploys a component after everything it requires. It registers Applications, and Argo CD creates the resources from the [published commit](../CONTRIBUTING.md#argo-cd-revisions). Start with the plan, which writes nothing.

```bash
./deployment/scripts/deploy.sh --component platform-kueue --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-kueue
```

Every Operator build needs approval. Without it the command stops with exit code 2 and names the build. Rerun with that name, or name it from the start if the owner has already approved it. Repeat `--component` and `--approve-install-plan` for more than one.

```bash
./deployment/scripts/deploy.sh --component platform-kueue --approve-install-plan kueue-operator.v1.5.1
```

Before its first write the command checks:

- the components in Git, the cluster and user guard, and OpenShift GitOps
- that this checkout matches the commit Argo CD reads, so publish a change first
- that every existing resource carries the complete Argo CD identity of its component, because Argo CD would take over anything else silently
- that nobody added settings to the Application, because applying Git cannot remove them
- that no build of the same Operator is left without its Subscription, because deploying could take it over or install a second copy
- each component’s own prerequisites

It then handles one component at a time and stops at the first that is not ready. If a component has a `configure.sh`, the command runs it for the few settings that cannot be manifests. It approves only the InstallPlan that the component’s own Subscription names, and only if that plan contains exactly the pinned build and any builds that Git lists with it in `rhai-demo/installs-with`. It never deletes, forces or adopts anything. Rerun the same command after an interruption. The only exceptions are `default-dsci` and `odh-dashboard-config`, which OpenShift AI creates with its defaults. The plan names the fields that change, but not their current values, and `deploy.sh` continues only after you name the resource with `--take-over <name>`. This does not hold back an Application that already exists, so [save and compare the values](../gitops/01-enterprise-ai-platform/infrastructure/openshift-ai/core/README.md#before-a-takeover) before you publish. The [Platform architecture](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#shared-resource-ownership) records this limit.

Use `--revision <full commit SHA>` for a [release](../CONTRIBUTING.md#demo-releases). The published `main` must contain the commit, because Argo CD reads GitHub. Otherwise nothing is changed. A later run without it returns the Application to `main`, and the plan shows that.

## Validate a component

[validate.sh](scripts/validate.sh) is read-only. It checks the component and everything it requires: the complete Application against Git, its commit, health and errors, and the owner of each resource. The component’s own `validate.sh` then compares each Subscription with Git and checks that every Deployment of the build runs.

A missing or stopped controller, a changed setting or a wrong owner is a failure, because waiting does not fix it. A controller that is still starting, or a passing problem in reading Git, is reported as pending.

```bash
./deployment/scripts/validate.sh --component platform-kueue
```

| Exit code | Meaning |
| --- | --- |
| 0 | Ready |
| 1 | Failed or blocked. The message names the next action. |
| 2 | Waiting for approval, for a new commit to sync or for workloads that are still starting |

## Pause and resume the GPU

```bash
./deployment/scripts/gpu.sh status
```

[gpu.sh](scripts/gpu.sh) also pauses and resumes the GPU machine and the models on it. A resume starts billing, so it needs approval, a zone and `--accept-cost`. Pause before every shutdown of the environment. See [GPU workers](../gitops/01-enterprise-ai-platform/infrastructure/compute/gpu-workers/README.md#operations).

## Test the services

Three components have a functional test, which writes and removes its own test data. Run it after the first deployment and after an upgrade: [object storage](../gitops/01-enterprise-ai-platform/infrastructure/storage/object-storage/README.md#verify), [MLflow](../gitops/01-enterprise-ai-platform/model-services/mlflow/README.md#verify) and the [private model](../gitops/01-enterprise-ai-platform/models/qwen3-8-27b/README.md#verify).

## Check without a cluster

```bash
./deployment/scripts/validate-components.sh
```

This checks every component against [ADR 0012](../docs/decisions/0012-modular-component-and-deployment-contract.md): descriptors, dependencies, Applications, rendered resources, single ownership and pinned builds against [versions.yaml](../versions.yaml). `deploy.sh` and `validate.sh` run it first. Once its target is approved, add a new Operator package to the list at the top of the script and to `package_for` and `product_activity` in the preflight.

```bash
bash .agents/tools/check-harness.sh --targeted components
```

This runs the [quick checks](../CONTRIBUTING.md#validation-levels) and the regression tests, which imitate OLM and Argo CD.

## Not implemented yet

`--profile` is not implemented. Name components by ID. Everything they require is included, so `platform-model-qwen3-8-27b`, `platform-evaluation` and `platform-observability` together select the whole `openshift-ai-foundation` profile.
