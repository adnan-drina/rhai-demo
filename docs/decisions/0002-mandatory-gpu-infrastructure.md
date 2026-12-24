# 0002 · Require GPU infrastructure

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved clarifying which Platform layers provide GPU capacity and hardware profiles.

## Context

The project demonstrates private inference and its operating costs. A deployment that relies entirely on an external provider cannot demonstrate that foundation.

## Decision

Include GPU infrastructure and scheduling in every complete deployment. Within [Enterprise AI Platform](0021-enterprise-ai-platform-and-capability-modules.md), `platform-core` provides accelerator capacity and scheduling. `platform-inference` prepares model hardware profiles.

## Consequences

An external model does not waive the GPU prerequisite. A deployment must verify GPU readiness before claiming Platform is ready. Documentation and offline checks need no cluster.

[Current decisions and approval process](../../PROJECT.md)
