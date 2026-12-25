# 0002 · Require GPU infrastructure

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved the two Platform profiles and the distinction between deployed, ready and validated.

## Context

The project demonstrates private inference and its operating costs. A deployment that relies entirely on an external provider cannot demonstrate that foundation.

## Decision

Include GPU infrastructure and scheduling in every complete deployment. Within [Enterprise AI Platform](0021-enterprise-ai-platform-and-capability-modules.md), the `openshift-ai-foundation` profile provides accelerator capacity, scheduling and hardware profiles. GPU workers start at zero replicas, and the owner approves the cost of each activation.

## Consequences

An external model does not waive the GPU prerequisite. While GPU workers are paused, infrastructure and independent services can be [deployed](0012-modular-component-and-deployment-contract.md#dependencies-and-readiness). Paused capacity never proves that a GPU works, that a model answers or that the profile is ready. Foundation is ready only with a running GPU and a successful request to the private model, and `models-as-a-service` starts only after that. Documentation and offline checks need no cluster.

[Current decisions and approval process](../../PROJECT.md)
