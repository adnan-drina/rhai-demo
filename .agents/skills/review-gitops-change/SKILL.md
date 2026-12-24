---
name: review-gitops-change
metadata:
  author: rhai-demo
  version: 1.2.0
  skill-group: Architecture
description: >
  Use when reviewing Kustomize, Argo CD Applications, Operator configuration or changes to the platform lifecycle, including installation, upgrades and removal.
---

# Review a GitOps or lifecycle change

Review without deploying. Start from the reported [validation](../../../CONTRIBUTING.md#report-and-review) and repeat a check only when you doubt it or its assumptions changed. Read [GitOps rules](../../../gitops/AGENTS.md) and [the lifecycle checklist](../../../CONTRIBUTING.md#platform-lifecycle). Use [review-module-boundaries](../review-module-boundaries/SKILL.md) when ownership or dependencies change.

1. Identify affected profiles, the component owner, the Application source and the actual Git pin. Compare current and proposed behavior. For product changes verify release-specific documentation, lifecycle phase, known issues, compatibility and update path. Flag unknown support and missing recovery evidence before rollout.
2. Check `spec.source.path` against the component’s `manifests/` or selected overlay. Both sit beside `application.yaml` in a numbered GitOps module or in `demos/<scenario>/gitops/`. Run `oc kustomize <source-path>` locally for each affected component and variant. Compare before and after identities by API group, kind, namespace and name across the profile. Check omitted files, duplicate YAML keys, orphaned resources, lost sync options and unexpected deletions. Account for generated names and scoped patches.
3. Trace selectors, routes, ports, service accounts, Secret references, permissions and dependencies. Confirm Operator readiness precedes custom resources. Check where prompts and credentials go, including external providers. Model consumers must use MaaS.
4. For moves, inspect pruning, tracking, finalizers and retained data. Require an owner-approved sequence that preserves resource identity, plus recovery evidence. A sync policy change can activate dormant workloads.
5. Report blockers with paths and consequences. Separate static findings from live evidence. Name the exact post-change checks for reconciliation, actual versions, data continuity and user-visible access. Leave missing evidence pending.
