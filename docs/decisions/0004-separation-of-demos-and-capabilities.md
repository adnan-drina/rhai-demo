# 0004 · Keep demonstrations separate from reusable capabilities

**Status** — Accepted by the project owner as part of the founding decisions.

## Context

One enterprise scenario can use services from several areas. Bundling each service with its first demo would force later demos to install unrelated software or duplicate resources.

## Decision

Keep reusable capabilities in their owning modules. Keep scenario code, fixtures and walkthroughs in demos. Enterprise AI Development illustrates Inference, Enterprise RAG illustrates Data, and Collaborative AI Agents illustrates Agents.

## Consequences

The development platform is specific to its demo. Retrieval can serve both RAG and agents. A shared module must never require a demo to be installed.

[Current decisions and approval process](../../PROJECT.md)
