# 0009 · Bash-first operational automation

**Status** — Accepted by the project owner on 2026-12-23 in the request to implement the day-one harness and ADRs 0008–0010.

**Last amended** — 2026-12-24. The owner approved the placement of shared libraries and scripts.

## Context

Operators should be able to inspect a deployment, reproduce its checks and diagnose a failure with a small toolset.

## Decision

Use Bash for operational automation, including deployment, validation and lifecycle tasks. Use `oc`, `jq`, `curl`, Git and the Ruby standard library for YAML. Validate read-only and check the target cluster before live work.

Place each script with what it serves.

| Location | Content |
| --- | --- |
| `deployment/scripts/` | Entry points, shared checks and reusable libraries: `lib.sh` for the cluster guard, `operations.sh` for reporting, cluster reads and Operator checks, `components.sh` for components |
| `gitops/bootstrap/` | Bootstrap scripts and what only they share |
| Beside `component.yaml` | The checks and configuration of one component |

A function that a second owner needs moves to a shared library. Sourcing a library never changes the cluster.

Python is appropriate for agent tooling, tests of Python content and workloads that require a Python SDK. Using it to replace routine operational scripting requires explicit owner approval.

## Consequences

Keep persistent state in GitOps. Check prerequisites before writes, make deployment repeatable and report pending results separately from failures. See the [script rules](../../deployment/scripts/AGENTS.md).

[Current decisions and approval process](../../PROJECT.md)
