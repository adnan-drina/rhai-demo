# 0007 · Reserve architectural decisions for the project owner

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved living ADRs and the one-time alignment of existing decisions.

## Context

Multiple agents can implement work concurrently. A local shortcut can quietly change the architecture for every other contributor.

## Decision

The project owner alone approves changes to architecture, scope, module ownership, cross-module dependencies, platform components, technology choices and governance. Agents may propose changes and carry out approved work. For any of these decisions they must obtain explicit, specific approval before editing files or implementing the change.

An active architecture decision record (ADR) describes the current approved decision on one subject. Keep its number and path stable.

- **Amend** the existing ADR when the decision evolves. Update the affected text in place and keep the original acceptance date. Record the latest owner-approved amendment date and a brief description of what the owner approved.
- **Create** a numbered ADR only for a new architectural subject. Use the next number after the highest recorded or reserved number in the [project index](../../PROJECT.md#current-decisions). Keep component details, version selections and walkthroughs in their owning documents when they implement an existing decision.
- **Retire** an obsolete or consolidated ADR. Keep its file and number, mark it retired with the date and reason, and link to the current rule if one exists. Remove obsolete instructions. Never reuse a retired number.

## Consequences

Routine work within the approved design can proceed independently. Git preserves earlier wording and rationale. Follow the [owner review process](../../PROJECT.md#changing-a-decision) for every creation, amendment or retirement. Approval of a decision and acceptance of the protected baseline are separate actions. If approval is missing or concurrent work conflicts, stop the affected work and present the decision to the owner.

[Current decisions and approval process](../../PROJECT.md)
