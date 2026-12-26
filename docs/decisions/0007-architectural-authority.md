# 0007 · Reserve architectural decisions for the project owner

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-26. The owner clarified that adopting a product capability, changing such a decision and using a preview need owner approval. On 2026-12-24 the owner approved living ADRs and a separate directory for retired records.

## Context

Multiple agents can implement work concurrently. A local shortcut can quietly change the architecture for every other contributor.

## Decision

The project owner alone approves changes to architecture, scope, module ownership, cross-module dependencies, platform components, technology choices and governance. Agents may propose changes and carry out approved work. For any of these decisions they must obtain explicit, specific approval before editing files or implementing the change.

This includes adopting a new product capability, changing an accepted [capability decision](0011-red-hat-product-alignment-and-lifecycle-management.md) and every exception for a preview feature. Routine implementation of already approved capabilities remains autonomous within its agreed scope.

An active architecture decision record (ADR) describes the current approved decision on one subject. Active records live directly in `docs/decisions/`, retired ones in `docs/decisions/retired/`. A number never changes, and a path changes only on retirement. The [project index](../../PROJECT.md#current-decisions) is the only index. It lists every active and retired record once, every withdrawn number and the next available one.

- **Amend** the existing ADR when the decision evolves. Update the affected text in place and keep the original acceptance date. Record the latest owner-approved amendment date and a brief description of what the owner approved.
- **Create** a numbered ADR only for a new architectural subject. Use the next available number in the index and advance it. Keep component details, version selections and walkthroughs in their owning documents when they implement an existing decision.
- **Retire** an obsolete or consolidated ADR. Move its file to `docs/decisions/retired/` and its index entry to the retired records. Mark it retired with the date and reason, and link to the current rule if one exists. Remove obsolete instructions. Never reuse a retired or withdrawn number.

## Consequences

Routine work within the approved design can proceed independently. Git preserves earlier wording and rationale. The [harness](0010-shared-agent-harness.md) checks that the index lists every record. Follow the [owner review process](../../PROJECT.md#changing-a-decision) for every creation, amendment or retirement. Approval of a decision and acceptance of the protected baseline are separate actions. If approval is missing or concurrent work conflicts, stop the affected work and present the decision to the owner.

[Current decisions and approval process](../../PROJECT.md)
