# 0024 · Prefer supported native capabilities

**Status** — Accepted by the project owner on 2026-12-24.

## Context

An experienced OpenShift administrator should understand how this project is deployed and operated without learning a project-specific framework. Every custom format, script or layer must be documented, tested and checked again at each product upgrade. It can also hide or repeat what the products already do.

## Decision

Choose the first of these that meets the requirement.

1. Official Red Hat recommendations and documented patterns
2. Supported native product capabilities
3. Established upstream and community practices
4. Minimal project-specific extensions

This applies to the entire project, including deployment, configuration, validation, lifecycle management and future modules.

**Before adding custom automation, a configuration format, orchestration or an abstraction, name the requirement that the existing supported capabilities cannot meet.** Keep the extension as small as that requirement. Record its justification in the guide that already describes the area, and add no separate register.

A Technology Preview is not a supported capability. Depending on one needs explicit [owner approval](0007-architectural-authority.md).

## Consequences

- [Kustomize-first delivery](0008-kustomize-first-gitops.md), [Red Hat alignment](0011-red-hat-product-alignment-and-lifecycle-management.md) and [pragmatic engineering](0018-pragmatic-engineering-and-lightweight-governance.md) remain in force. This decision settles the order of preference between them.
- Reconsider each extension during product upgrades. Retire it once a supported capability covers its requirement.
- Safeguards for the cluster, for access, for costs and for data stay, even where they need an extension. Their justification is the risk that they prevent.
- Keep evidence that depends on a release in the guides, so this record stays independent of versions.

[Current decisions and approval process](../../PROJECT.md)
