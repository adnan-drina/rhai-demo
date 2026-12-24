# Deployment

Start with the [RHDP environment](environments/rhdp-aws/README.md), run its [preflight](environments/rhdp-aws/README.md#preflight) and continue with [GitOps bootstrap](../gitops/bootstrap/README.md). Follow the [three Platform layers](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#platform-deployment-layers) and verify [readiness](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#readiness-gates) before enabling consumers.

| Directory | Purpose |
| --- | --- |
| [environments/](environments/) | Where to deploy and what the provider supplies |
| [profiles/](profiles/README.md) | Which components to select, including mandatory Platform dependencies |
| [scripts/](scripts/) | The [environment preflight](scripts/preflight.sh), the [component check](scripts/validate-components.sh), offline tests and shared Bash functions, including the [cluster guard](scripts/lib.sh) |

[Bootstrap](../gitops/bootstrap/README.md#deploy) has its own scripts because it runs before any Application exists. Everything after it uses the two commands below.

## Deploy a component

[deploy.sh](../deploy.sh) deploys a component after everything it requires. It registers Applications, and Argo CD creates the resources from the [published commit](../CONTRIBUTING.md#argo-cd-revisions). Start with the plan, which writes nothing.

```bash
./deploy.sh --component platform-kueue --plan
```

```bash
./deploy.sh --component platform-kueue
```

Every Operator build needs approval. Without it the command stops with exit code 2 and names the build. Rerun with that name, or name it from the start if the owner has already approved it. Repeat `--component` and `--approve-install-plan` for more than one.

```bash
./deploy.sh --component platform-kueue --approve-install-plan kueue-operator.v1.5.1
```

Before its first write the command checks:

- the components in Git, the cluster and user guard, and OpenShift GitOps
- that this checkout matches the commit Argo CD reads, so publish a change first
- that nothing else owns the resources, because Argo CD would take them over silently
- each component’s own prerequisites

It then handles one component at a time and stops at the first that is not ready. If a component has a `configure.sh`, the command runs it for the few settings that cannot be manifests. It approves an InstallPlan only if it contains exactly the pinned build. It never deletes, forces or adopts anything. Rerun the same command after an interruption. Use `--revision <full commit SHA>` for a [release](../CONTRIBUTING.md#demo-releases). A later run without it returns the Application to `main`, and the plan shows that.

## Validate a component

[validate.sh](../validate.sh) is read-only. It checks the component and everything it requires: the Application against Git, its commit and health, then the component’s own `validate.sh`.

```bash
./validate.sh --component platform-kueue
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
bash deployment/scripts/test-components.sh
```

The offline tests imitate OLM and Argo CD.

## Not implemented yet

`--profile` needs a complete profile. Until all 15 `platform-core` components exist, select components by ID.
