# 0001 · Build on a shared Platform

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved aligning shared services and optional consumers with the module design.

## Context

The demonstrations share infrastructure and controls. Each must also work independently for its own audience.

## Decision

Deploy Enterprise AI Platform first. It owns identity, storage, compute, observability and shared AI services. Select only the [consumer modules](0021-enterprise-ai-platform-and-capability-modules.md) needed by the workload. Declare cross-module dependencies explicitly.

## Consequences

Platform can stand alone. Enterprise RAG can use an approved model without the developer portal, agent runtime or AI Ops. New cross-module dependencies require [owner approval](0007-architectural-authority.md).

[Current decisions and approval process](../../PROJECT.md)
