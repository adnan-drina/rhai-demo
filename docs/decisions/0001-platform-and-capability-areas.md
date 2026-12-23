# 0001 · Build on a shared Platform

**Status** — Accepted by the project owner as part of the founding decisions.

> [ADR 0021](0021-enterprise-ai-platform-and-capability-modules.md) updates the module boundaries.

## Context

The three demonstrations need common infrastructure and controls, but each has a different audience.

## Decision

Deploy Platform first. It owns identity, storage, compute, observability and shared services. Compose Inference, Data and Agents from the capabilities each workload needs. Declare cross-module dependencies explicitly.

## Consequences

Platform can stand alone. A RAG deployment can use Inference without installing the agent runtime or the developer portal. A new dependency between areas requires review.

[Current decisions and approval process](../../PROJECT.md)
