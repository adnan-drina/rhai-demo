# 0004 · Keep demonstrations separate from reusable capabilities

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved clarifying the boundary between reusable capabilities and walkthroughs, and keeping everything specific to a scenario in one directory.

## Context

One enterprise scenario can use services from several areas. Bundling each service with its first demo would force later demos to install unrelated software or duplicate resources.

## Decision

Keep reusable capabilities in their [owning modules](0021-enterprise-ai-platform-and-capability-modules.md). Keep everything specific to one scenario together in `demos/<scenario>/`: the walkthrough, source code, fixtures and [deployable examples](../../demos/README.md#deployable-examples).

## Consequences

AI Development Platform provides reusable developer tooling. Retrieval can serve both RAG and agents. A reusable module must never require a demo to be installed. A demo-specific component follows the same [component contract](0012-modular-component-and-deployment-contract.md) as a reusable one.

[Current decisions and approval process](../../PROJECT.md)
