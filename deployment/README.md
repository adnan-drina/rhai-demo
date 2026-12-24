# Deployment

Start with the [RHDP environment](environments/rhdp-aws/README.md), run its [preflight](environments/rhdp-aws/README.md#preflight) and continue with [GitOps bootstrap](../gitops/bootstrap/README.md). Follow the [three Platform layers](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#platform-deployment-layers) and verify [readiness](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#readiness-gates) before enabling consumers.

| Directory | Purpose |
| --- | --- |
| [environments/](environments/) | Where to deploy and what the provider supplies |
| [profiles/](profiles/README.md) | Which components to select, including mandatory Platform dependencies |
| [scripts/](scripts/) | The two commands below, the [environment preflight](scripts/preflight.sh), the [component check](scripts/validate-components.sh), offline tests and the shared libraries for the [cluster guard](scripts/lib.sh), [operations](scripts/operations.sh) and [components](scripts/components.sh) |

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

It then handles one component at a time and stops at the first that is not ready. If a component has a `configure.sh`, the command runs it for the few settings that cannot be manifests. It approves only the InstallPlan that the component’s own Subscription names, and only if that plan contains exactly the pinned build. It never deletes, forces or adopts anything. Rerun the same command after an interruption. Use `--revision <full commit SHA>` for a [release](../CONTRIBUTING.md#demo-releases). A later run without it returns the Application to `main`, and the plan shows that.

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

`--profile` needs a complete profile. Until all 15 `platform-core` components exist, select components by ID.
