# 0003 · Route model consumption through MaaS

**Status** — Accepted by the project owner as part of the founding decisions.

> [ADR 0021](0021-enterprise-ai-platform-and-capability-modules.md) updates ownership of model publication.

## Context

Applications, development tools and agents need a consistent way to consume private and approved external models.

## Decision

Route consumer requests through Models-as-a-Service (MaaS). Platform owns the gateway, identity, keys, quotas, rate limits and usage controls. Inference publishes the models. Preserve separate administrator and developer permissions.

## Consequences

A demo cannot introduce a direct endpoint as a fallback. Document which provider processes prompts. Governed external inference still sends content outside the platform.

[Current decisions and approval process](../../PROJECT.md)
