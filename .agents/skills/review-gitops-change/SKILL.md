---
name: review-gitops-change
metadata:
  author: rhai-demo
  version: 1.5.0
  skill-group: Architecture
description: >
  Use when reviewing Kustomize, Argo CD Applications and ApplicationSets, Operator configuration or changes to the platform lifecycle, including installation, upgrades and removal.
---

# Review a GitOps or lifecycle change

Review without deploying. Start from the reported [validation](../../../CONTRIBUTING.md#report-and-review) and repeat a check only when you doubt it or its assumptions changed. Read the [GitOps guide](../../../gitops/README.md#place-a-component) and [the lifecycle checklist](../../../CONTRIBUTING.md#platform-lifecycle). Use [review-module-boundaries](../review-module-boundaries/SKILL.md) when ownership or dependencies change.

1. Identify affected profiles, the component owner, the stage that selects it and the actual Git pin. For anything custom, check that [ADR 0024](../../../docs/decisions/0024-prefer-supported-native-capabilities.md) was applied: which requirement can no supported capability meet? Compare current and proposed behavior. For product changes verify release-specific documentation, lifecycle phase, known issues, compatibility and update path. Flag unknown support and missing recovery evidence before rollout. Check every capability that the change turns on or off, including by a product default, against the [capability decisions](../../../gitops/platform/ARCHITECTURE.md#product-capabilities). Only **Adopt** permits implementation. For a release, expect the [comparison of capabilities](../../../CONTRIBUTING.md#compare-capabilities).
2. Check the entry in `argocd/overlays/` of the Platform or solution. The ApplicationSet generates the Application from it. Confirm that a stage keeps every earlier component under its name, that a changed directory is an overlay of the same component and comes after what it needs, that every dependency is in an earlier stage, and that the ApplicationSet still cannot delete Applications or their resources. Confirm that `operator/` only installs, `instance/` only configures and `aggregate/` only combines the two. Confirm that nothing in `gitops/` runs, and that the README justifies each step for the component under `deployment/`. Run `oc kustomize` locally on the last stage and on each affected source. Compare before and after identities by API group, kind, namespace and name across the profile. Check omitted files, duplicate YAML keys, orphaned resources, lost sync options and unexpected deletions. Account for generated names and scoped patches.
3. Trace selectors, routes, ports, service accounts, Secret references, permissions and dependencies. Confirm Operator readiness precedes custom resources. Check where prompts and credentials go, including external providers. Model consumers must use MaaS.
4. For moves, inspect pruning, tracking, finalizers and retained data. Require a sequence that preserves resource identity, plus recovery evidence. A change of the resource owner is [reserved](../../../docs/README.md#who-decides). A sync policy change can activate dormant workloads.
5. Report blockers with paths and consequences. Separate static findings from live evidence. Name the exact post-change checks for reconciliation, actual versions, data continuity and user-visible access. Leave missing evidence pending.
