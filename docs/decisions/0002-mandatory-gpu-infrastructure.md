# 0002 · Require GPU infrastructure

**Status** — Accepted by the project owner as part of the founding decisions.

## Context

The project demonstrates private inference and its operating costs. A deployment that relies entirely on an external provider cannot demonstrate that foundation.

## Decision

Include GPU infrastructure and scheduling in Platform for every deployment profile. Platform owns accelerator capacity. Inference owns hardware profiles for model workloads.

## Consequences

An external model does not waive the GPU prerequisite. A deployment must verify GPU readiness before claiming Platform is ready. Documentation and offline checks need no cluster.

[Current decisions and approval process](../../PROJECT.md)
