# 0009 · Bash-first operational automation

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-25. The owner approved a stronger rule against a deployment framework, that only explicit results decide what automation does, and that documents never do.

## Context

Operators should be able to inspect a deployment, reproduce its checks and diagnose a failure with a small toolset. They should not need to know where each script is.

## Decision

Use automation only for what Argo CD, Kustomize and OLM do not provide, following [ADR 0024](0024-prefer-supported-native-capabilities.md). It coordinates the necessary actions that only this project needs, and verifies their outcome through authoritative, structured interfaces. It never generates or resolves what the products already do. Their controllers remain responsible for reconciliation and runtime behavior.

**Only explicit results decide.** Never infer what a program does from the format of its source, the presentation of a document or messages written for people. Missing or inconclusive evidence never counts as success. Documents inform people. Automation never reads their tables, headings or diagrams to decide what to deploy or whether it is complete. The stages and manifests in Git say that.

**One command operates the whole demonstration.** [deployment/deploy.sh](../../deployment/README.md) is the only public entry point, and the Platform and every solution use the same commands. It stays a small interface that delegates to shared functions. It takes its targets from the stages in Git and keeps no list of its own. It never becomes a deployment framework, and has no configuration format, plugins or dependency resolution of its own.

**Automation for one component is an exception.** It lives with the shared automation, grouped by module, and the component README justifies it. Replacing a removed script with a Job or an Argo CD hook that does the same is no simplification.

**Bootstrap is operational, not a managed component.** It creates the controller that delivers everything in `gitops/`. Its manifests and its guide are therefore in [deployment/bootstrap/](../../deployment/bootstrap/README.md), and its commands use the same interface. No ApplicationSet may manage it, so a broken Application can never remove what would repair it. It works before any component exists, whatever the state of the Platform.

Write necessary operational automation in Bash with common command-line tools. This covers deployment, validation and lifecycle tasks. Validate read-only and check the target cluster before live work.

Python is appropriate for agent tooling and workloads that require a Python SDK. Using it to replace routine operational scripting requires explicit owner approval.

## Consequences

Keep persistent state in GitOps. Check prerequisites before writes, make deployment repeatable and report pending results separately from failures. The [deployment guide](../../deployment/README.md#change-the-automation) describes tools, libraries and placement.

[Current decisions and approval process](../../PROJECT.md)
