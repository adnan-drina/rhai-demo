# 0020 · Repository layout and component ownership

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved one place for each kind of document, with the project charter and the backlog in `docs/`. Automation belongs to the module that it serves. Git holds the earlier amendments.

## Context

A single GitOps directory makes reusable desired state easy to find. Contributors should be able to understand and maintain a component without searching unrelated directories. One enterprise scenario can use services from several areas. Numbered directories side by side suggested an order that does not exist. Bundling each service with its first demo would force later demos to install unrelated software or duplicate resources. Scripts between the manifests hide what is declared and make people look for the right command.

## Decision

Use four visible root directories. Any other root file or directory needs explicit owner approval, apart from the project guides, the environment template and hidden tooling.

| Place | Responsibility | Documentation |
| --- | --- | --- |
| Root | The project guides, the environment template and hidden tooling | Project introduction, contribution guidance and agent instructions |
| [docs/](../README.md) | Documents that concern the whole project | Project charter, project-wide architecture, decision records and outstanding work |
| [deployment/](../../deployment/README.md) | Environment definitions, the bootstrap and all automation for deployment, configuration, validation and testing | Deployment and operational procedures |
| [gitops/](../../gitops/README.md) | Desired state of the Platform and the solutions, nothing else | Module architecture and the guide of each component |
| [demos/](../../demos/README.md) | One directory per scenario with everything that only this scenario needs | Demonstration catalog, presentation guidance, walkthroughs and visuals |

**The architecture of a module stays beside its implementation.** Give it a document of its own, as the Platform has, only when its actual complexity justifies one. Otherwise the README of the module is enough.

The three parts with a lifecycle of their own are visible in the paths:

| Path | Holds |
| --- | --- |
| `gitops/platform/` | [Enterprise AI Platform](../../gitops/platform/README.md) with its protected architecture and integrated model inference |
| `gitops/solutions/<solution>/` | One directory for each [approved solution](0021-enterprise-ai-platform-and-capability-modules.md#solutions), laid out like the Platform |
| `deployment/bootstrap/` | The [bootstrap](0009-bash-first-automation.md) of OpenShift GitOps |

`platform/` is the directory. The product-facing name is Enterprise AI Platform, which its ApplicationSet `enterprise-ai-platform` carries. Directories of modules have no numbers, because the layers are no sequence. Deployment stages and decision records keep theirs.

**Reusable capabilities stay separate from demonstrations.** A reusable component belongs to the [module](0021-enterprise-ai-platform-and-capability-modules.md) that owns the capability. Walkthroughs, source code, fixtures and components of one scenario stay with that demo. They follow the same [component contract](0012-modular-component-and-deployment-contract.md). A reusable module never requires a demo.

**Desired state is separate from operational automation.**

> GitOps components are declarative and self-contained. Each component owns its desired state and documentation. Deployment, operational automation and testing belong under `deployment/`. Shared tooling provides a consistent interface across all modules. Component-specific automation is exceptional and must be justified.

Automation belongs to the module that it serves. That of a solution is in `deployment/lib/<solution>/`. The Platform owns `deploy.sh`, the shared functions and everything else under `deployment/`.

The same separation applies to the GitOps components of a demo. The checks and tools for contributors stay in `.agents/`. `deployment/` never repeats the hierarchy of components.

**A component is self-contained.** Its manifests, its guide and the instructions to deploy, check, operate and remove it are in its own directory. Its registration in the owning module and a justified step under `deployment/` are the only entries elsewhere. There is no repository-wide index, copy, wrapper or symbolic link.

**Components follow product responsibility and lifecycle.** Name them after the product that an administrator knows. A dependency that only one component uses stays with it. Shared infrastructure and capabilities with a lifecycle of their own are separate components. Do not split further.

The [GitOps guide](../../gitops/README.md#place-a-component) and the [deployment guide](../../deployment/README.md#what-is-where) show where each file goes. The groups within a module follow Red Hat’s [ai-accelerator](https://github.com/redhat-ai-services/ai-accelerator) reference.

## Consequences

The module boundaries can evolve without changing the root layout. Retrieval, for example, can serve both RAG and agents. Move a file rather than leaving an alias at its old path, and create a directory together with its first content.

[Current decisions and approval process](../README.md)
