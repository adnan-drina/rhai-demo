# 0024 · Prefer supported native capabilities

**Status** — Accepted by the project owner on 2026-12-24.

**Last amended** — 2026-12-25. The owner approved that every custom mechanism needs a demonstrated gap, that none repeats or imitates an authoritative system, and that temporary ones name their end.

## Context

An experienced OpenShift administrator should understand how this project is deployed and operated without learning a project-specific framework. Every custom format, script or layer must be documented, tested and checked again at each product upgrade. It can also hide or repeat what the products already do.

## Decision

Choose the first of these that meets the requirement.

1. Official Red Hat recommendations and documented patterns
2. Supported native product capabilities
3. Established upstream and community practices
4. Minimal project-specific extensions

This applies to the entire project, including deployment, configuration, testing, governance, agent tooling, lifecycle management and future modules.

**Every custom mechanism closes a demonstrated gap.** Before adding one, name the requirement that the existing capabilities cannot meet, and keep the extension as small as that requirement. Never maintain a second implementation of what an authoritative system already provides, not even to test it. That includes interpreting Kustomize, predicting permissions, imitating a controller or keeping an inventory that the product already has. [ADR 0018](0018-pragmatic-engineering-and-lightweight-governance.md) says how products are validated instead. Record the justification in the guide that already describes the area, and add no separate register.

**Every custom mechanism can end.** A temporary one names the condition for its removal from the start. Reconsider a permanent one in each lifecycle review that concerns it, and retire it once a supported capability meets its requirement.

A Technology Preview is not a supported capability. Depending on one needs explicit [owner approval](0007-architectural-authority.md).

## Consequences

- [Kustomize-first delivery](0008-kustomize-first-gitops.md), [Red Hat alignment](0011-red-hat-product-alignment-and-lifecycle-management.md) and [pragmatic engineering](0018-pragmatic-engineering-and-lightweight-governance.md) remain in force. This decision settles the order of preference between them.
- Safeguards for the cluster, for access, for costs and for data stay, even where they need an extension. Their justification is the risk that they prevent.
- Keep evidence that depends on a release in the guides, so this record stays independent of versions.

[Current decisions and approval process](../../PROJECT.md)
