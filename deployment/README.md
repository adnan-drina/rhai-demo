# Deployment

Start with the [RHDP environment](environments/rhdp-aws/README.md), run its [preflight](environments/rhdp-aws/README.md#preflight) and continue with [GitOps bootstrap](../gitops/bootstrap/README.md). Follow the [three Platform layers](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#platform-deployment-layers) and verify [readiness](../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#readiness-gates) before enabling consumers.

| Directory | Purpose |
| --- | --- |
| [environments/](environments/) | Where to deploy and what the provider supplies |
| [profiles/](profiles/README.md) | Which components to select, including mandatory Platform dependencies |
| [scripts/](scripts/) | The [environment preflight](scripts/preflight.sh), its [offline tests](scripts/test-preflight.sh) and shared Bash functions, including the [cluster guard](scripts/lib.sh) |

[Bootstrap](../gitops/bootstrap/README.md#deploy) has its own scripts because it runs before any Application exists. Applications, profiles and the root `deploy.sh` and `validate.sh` commands are planned. See the [component example](../docs/decisions/0012-modular-component-and-deployment-contract.md#identity-and-layout), [revision rules](../CONTRIBUTING.md#argo-cd-revisions) and [GitOps guidance](../gitops/AGENTS.md).
