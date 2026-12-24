# 0003 · Route model consumption through MaaS

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved aligning model publication with the Platform model lifecycle.

## Context

Applications, development tools and agents need a consistent way to consume private and approved external models.

## Decision

Route consumer requests through Models-as-a-Service (MaaS). Platform owns the gateway, identity, keys, quotas, rate limits and usage controls. Platform evaluates and publishes models through its [model lifecycle](0021-enterprise-ai-platform-and-capability-modules.md) layer. Require human approval for the intended use before granting consumer access. Preserve separate administrator and developer permissions.

## Consequences

A demo cannot introduce a direct endpoint as a fallback. Document which provider processes prompts. Governed external inference still sends content outside the platform.

[Current decisions and approval process](../../PROJECT.md)
