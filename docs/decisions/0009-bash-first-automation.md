# 0009 · Bash-first operational automation

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-24. The owner approved limiting this record to the choice of language and the purpose of automation, central automation behind one command, and the bootstrap as part of it.

## Context

Operators should be able to inspect a deployment, reproduce its checks and diagnose a failure with a small toolset. They should not need to know where each script is.

## Decision

Use automation only for what Argo CD, Kustomize and OLM do not provide, following [ADR 0024](0024-prefer-supported-native-capabilities.md). It never generates or resolves what they already do.

**One command operates the whole demonstration.** [deployment/deploy.sh](../../deployment/README.md) is the only public entry point, and the Platform and every solution use the same commands. It stays a small interface that delegates to shared functions. It takes its targets from the stages in Git and keeps no list of its own. It never becomes a framework with its own configuration format, plugins or dependency resolution.

**Automation for one component is an exception.** It lives with the shared automation, grouped by module, and the component README justifies it. Replacing a removed script with a Job or an Argo CD hook that does the same is no simplification.

**Bootstrap is operational, not a managed component.** It creates the controller that delivers everything in `gitops/`. Its manifests and its guide are therefore in [deployment/bootstrap/](../../deployment/bootstrap/README.md), its commands use the same interface, and its tests are with the other tests. No ApplicationSet may manage it, so a broken Application can never remove what would repair it. It works before any component exists, whatever the state of the Platform.

Write necessary operational automation in Bash with common command-line tools. This covers deployment, validation and lifecycle tasks. Validate read-only and check the target cluster before live work.

Python is appropriate for agent tooling, tests of Python content and workloads that require a Python SDK. Using it to replace routine operational scripting requires explicit owner approval.

## Consequences

Keep persistent state in GitOps. Check prerequisites before writes, make deployment repeatable and report pending results separately from failures. The [deployment guide](../../deployment/README.md#change-the-automation) describes tools, libraries and placement.

[Current decisions and approval process](../../PROJECT.md)
