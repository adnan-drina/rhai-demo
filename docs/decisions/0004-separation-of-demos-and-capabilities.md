# 0004 · Keep demonstrations separate from reusable capabilities

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved clarifying the boundary between reusable capabilities and walkthroughs.

## Context

One enterprise scenario can use services from several areas. Bundling each service with its first demo would force later demos to install unrelated software or duplicate resources.

## Decision

Keep reusable capabilities in their [owning modules](0021-enterprise-ai-platform-and-capability-modules.md). Keep scenario code, fixtures and walkthroughs in [demos](../../demos/README.md) and scenario-specific desired state in [GitOps demos](../../gitops/demos/README.md).

## Consequences

AI Development Platform provides reusable developer tooling. Retrieval can serve both RAG and agents. A reusable module must never require a demo to be installed.

[Current decisions and approval process](../../PROJECT.md)
