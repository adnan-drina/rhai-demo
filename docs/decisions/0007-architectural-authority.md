# 0007 · Reserve architectural decisions for the project owner

**Status** — Accepted by the project owner as part of the founding decisions.

## Context

Multiple agents can implement work concurrently. A local shortcut can quietly change the architecture for every other contributor.

## Decision

The project owner alone approves changes to architecture, scope, module ownership, cross-module dependencies, platform components, technology choices and governance. Agents may propose changes and carry out approved work. For any of these decisions they must obtain explicit, specific approval before editing files or implementing the change.

## Consequences

Routine work within the approved design can proceed independently. Preserve accepted records and add a successor for a changed decision. If approval is missing or concurrent work conflicts, stop the affected work and present the decision to the owner.

[Current decisions and approval process](../../PROJECT.md)
