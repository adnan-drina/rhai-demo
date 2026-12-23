# 0009 · Bash-first operational automation

**Status** — Accepted by the project owner on 2026-12-23 in the request to implement the day-one harness and ADRs 0008–0010.

## Context

Operators should be able to inspect a deployment, reproduce its checks and diagnose a failure with a small toolset.

## Decision

Use Bash for operational automation, including deployment, validation and lifecycle tasks. Use `oc`, `jq`, `curl`, Git and the Ruby standard library for YAML. Keep shared functions in `deployment/scripts/lib.sh`. Validate read-only and check the target cluster before live work.

Python is appropriate for agent tooling, tests of Python content and workloads that require a Python SDK. Using it to replace routine operational scripting requires explicit owner approval.

## Consequences

Keep persistent state in GitOps. Check prerequisites before writes, make deployment repeatable and report pending results separately from failures. See the [script rules](../../deployment/scripts/AGENTS.md).

[Current decisions and approval process](../../PROJECT.md)
