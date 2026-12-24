# GitOps changes

Read [PROJECT.md](../PROJECT.md), especially decisions 0005, 0008, 0020 and 0021, and use [review-gitops-change](../.agents/skills/review-gitops-change/SKILL.md). Follow the [platform lifecycle review](../CONTRIBUTING.md#platform-lifecycle) for product changes.

## Desired state

- Keep bootstrap separate. Keep everything that a component needs in [its own directory](../docs/decisions/0020-repository-layout-and-component-ownership.md#a-component-is-self-contained), in a numbered module or in `demos/<scenario>/gitops/`. Never collect Applications, manifests or component scripts elsewhere.
- Register one Application per component in `application.yaml` beside `component.yaml`. Name it after the component ID and set `spec.source.path` to the component’s `manifests/` directory or the selected overlay inside it. Choose stable names independent of a profile or sequence number.
- Use one resource per YAML file with an explicit namespace where applicable. Keep the primary manifests flat beside `kustomization.yaml` inside `manifests/`. Keep `component.yaml`, `application.yaml`, documentation and scripts outside the render. Trace every intended manifest to the render. Add overlays for actual variants only. Kustomize needs the shared part in `manifests/base/` then, beside `manifests/overlays/<variant>/`.
- Follow the supported installation method. Manage an Operator through its documented installation resources and operands through their owning custom resources. Keep generated controller state out of Git.
- Keep Git cluster-neutral. Supply environment values through documented, scoped patches. Keep real credentials out of manifests, render output and logs. Pin reviewed images and record their sources.
- For an offline Helm render, record chart source, version, digest, tool version, values, patches and reproduction steps. Review generated resources and hooks before reconciliation. No runtime Helm dependency without owner approval.

## Ownership and lifecycle

- Follow the [model lifecycle](01-enterprise-ai-platform/model-lifecycle/README.md). Keep model changes independent of core reconciliation. Consumer profiles reuse approved MaaS publications.
- Separate resources whose lifecycles differ, especially persistent data, Operators and frequently changing content. Protect retained data from prune and deletion. Document sync policy, dependency readiness and retention for each component.
- Keep a single owner for shared resources. Document delegated fields and validate the writer. Scope differences to the specific fields involved. Preserve tracking metadata. Avoid blanket sync overrides and destructive replacements.
- Let Argo CD reconcile managed objects. Never apply them directly with `oc apply -k`. Use the OpenShift API for automation without requiring the Argo CD CLI.
- Before a rename, move, split or removal, compare rendered identities and plan a reviewed handoff. Account for pruning, finalizers, cluster-specific patches, rollback and dependent profiles. Verify tracking and resource continuity after the change.
