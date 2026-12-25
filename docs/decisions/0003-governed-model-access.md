# 0003 · Route model consumption through MaaS

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved restricted access to a private model before MaaS exists, and naming the evaluation boundary in ADR 0021.

## Context

Applications, development tools and agents need a consistent way to consume private and approved external models.

## Decision

Route consumer requests through Models-as-a-Service (MaaS). Platform owns the gateway, identity, keys, quotas, rate limits and usage controls. Platform qualifies and publishes models. [ADR 0021](0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) separates that from the advanced evaluation of Enterprise Data. Every evaluation reaches a candidate through restricted MaaS access. Require human approval for the intended use before granting consumer access. Preserve separate administrator and developer permissions.

Before MaaS is active, only administrators and automated functional checks may call a private model. They authenticate at a gateway that is reachable only inside the cluster. This narrow exception serves administration and functional testing, never qualification. It ends when the model moves to the MaaS gateway.

## Consequences

A demo cannot introduce a direct endpoint as a fallback. Document which provider processes prompts. Governed external inference still sends content outside the platform.

[Current decisions and approval process](../../PROJECT.md)
