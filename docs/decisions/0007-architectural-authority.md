# 0007 · Reserve architectural decisions for the project owner

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved delegated authority and management by exception, with three categories of decisions. The same day the owner approved moving the project charter with its index to `docs/README.md`. Git holds the earlier amendments.

## Context

Several contributors can work at the same time. A local shortcut can quietly change the architecture for everyone else. Approving every step, on the other hand, interrupts the owner and slows down work that is already agreed.

## Decision

Contributors hold the authority that their work needs, also when they work through AI assistants. The owner is a person and decides what only the owner can decide.

| Category | Rule |
| --- | --- |
| **Autonomous** | Contributors decide, implement and report routine work within the approved architecture. |
| **Delegated** | The owner approves an objective or an operating window once. This covers the steps to its outcome, including ordinary corrections. |
| **Reserved** | The owner decides explicitly, before anybody edits files or implements the change. |

The [table in the project charter](../README.md#who-decides) says what belongs to each category. It is the only list. A guide, a skill or a check may explain a decision right and never adds one. If a task touches a reserved decision, only the affected part waits. Present the decision with a recommendation.

Adopting a product capability, changing an accepted [capability decision](0015-product-version-management-and-controlled-upgrades.md#capabilities-are-chosen) and every exception for a preview are reserved. Implementing an approved capability is not.

An active architecture decision record (ADR) describes the current approved decision on one subject. Active records live directly in `docs/decisions/`, retired ones in `docs/decisions/retired/`. A number never changes, and a path changes only on retirement. The [index in the project charter](../README.md#current-decisions) is the only index. It lists every active and retired record once, every withdrawn number and the next available one.

- **Amend** the existing ADR when the decision evolves. Update the affected text in place and keep the original acceptance date. Record the latest owner-approved amendment date and a brief description of what the owner approved.
- **Create** a numbered ADR only for a new architectural subject. Use the next available number in the index and advance it. Keep component details, version selections and walkthroughs in their owning documents when they implement an existing decision.
- **Retire** an obsolete or consolidated ADR. Move its file to `docs/decisions/retired/` and its index entry to the retired records. Mark it retired with the date and reason, and link to the current rule if one exists. Remove obsolete instructions. Never reuse a retired or withdrawn number.

## Consequences

The owner can assign an objective, agree on its scope and spending, and return to a completed and validated result. Git preserves earlier wording and rationale. The [harness](0010-shared-agent-harness.md) checks that the index lists every record. Follow the [owner review process](../README.md#changing-a-decision) for every creation, amendment or retirement. Approval of a decision and acceptance of the protected baseline are separate actions. If approval is missing or concurrent work conflicts, stop the affected work and present the decision to the owner.

[Current decisions and approval process](../README.md)
