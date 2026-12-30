# 0018 · Pragmatic engineering and lightweight governance

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved keeping the project independent of its contributors’ working arrangements, stronger independent engineering judgment, and Clean Code principles for a declarative platform. Git holds the earlier amendments.

## Context

Time for maintenance is limited. Repeatedly reviewing unchanged files and maintaining duplicate controls takes time away from building and operating the demo.

## Decision

**Governance serves delivery.** Its measure is how quickly and reliably the demo gets built.

> **Keep the project independent of its contributors’ working arrangements.**
>
> Define responsibilities, ownership and decision rights independently of individual people, AI assistants, session names and personal workflows. Contributors may organize their work as they choose, provided they follow the project’s engineering, security and governance requirements.

Components and automation therefore belong to architectural modules. Evidence names what was observed, when, at which revision and with which identity.

**Contributors exercise independent engineering judgment and complete the assigned outcome.** They make routine choices themselves and ask only for what the [charter reserves](../README.md#who-decides), for material risks outside the approved boundaries and for genuine blockers. When several approaches meet the requirements, choose the simplest supported one, consistent with [ADR 0024](0024-prefer-supported-native-capabilities.md) and the [Clean Code principles](../../CONTRIBUTING.md#clean-code-principles). Consolidate related questions, recommend an answer and continue independent work meanwhile.

**Implement only the smallest change that satisfies an agreed requirement or mitigates a demonstrated material risk.** This applies to code, rules, tools and documents alike. Leave out speculative functions, premature abstractions, custom frameworks, unnecessary extension points and automation for hypothetical future requirements. This matters most for generated code, because it can grow faster than people review it. Recommend unrelated improvements separately. A solution that needs no additional code is a valid engineering outcome.

**Write infrastructure, configuration, automation and documentation for the people who will read, operate and maintain them.** Prefer clear names, focused responsibilities, explicit dependencies and minimal duplication. Favor declarative configuration and [supported native capabilities](0024-prefer-supported-native-capabilities.md), and keep automation to what [ADR 0009](0009-bash-first-automation.md) allows. Remove obsolete mechanisms as requirements and products evolve.

Apply these principles pragmatically. Avoid speculative abstractions, arbitrary complexity limits and cosmetic refactoring that adds little value. [CONTRIBUTING.md](../../CONTRIBUTING.md#clean-code-principles) describes them in practice.

**Review the architecture at meaningful milestones**: a new solution, a major upgrade, a release, a fresh deployment or a significant architectural change. The reviewer did not do the work under review. A review recommends. It is no approval gate, and routine implementation needs none.

Reuse existing controls. Propose simplifying or retiring mechanisms whose cost outweighs their benefit.

> **Keep decisions separate from implementation.**
>
> Architecture decision records establish enduring design choices, their rationale and consequences. Operational procedures, implementation conventions, commands, examples and validation mechanics belong in their respective guides and tooling.
>
> Maintain each decision in one authoritative location. Reference it elsewhere. Prefer amending or consolidating existing decisions before introducing new ones.

[docs/README.md](../README.md#authoritative-sources) names the authoritative source of each subject.

> **Every validation must justify its cost.** Each check protects a distinct requirement, a material failure scenario or an outcome that a user can observe. Choose the least expensive evidence that is sufficient.
>
> Every operational check should have a clear purpose and a natural point of execution. Reuse its result while the relevant inputs remain unchanged. Prefer native product status and observable user outcomes. Remove checks that duplicate another control or no longer influence a meaningful decision.

> **Validate Red Hat products using official product documentation and actual product deployments. Do not build or maintain project-specific simulations of product behavior. Keep verification proportional to the needs of a demonstration environment.**

This rules out imitations of a cluster or product, fake clients, synthetic environments with their fixtures, and regression suites built on them. Light checks of syntax, rendering and structure in Git stay. The live readiness checks and functional tests show that the demonstration works, and a complete deployment on a fresh RHDP environment is its final proof. [CONTRIBUTING.md](../../CONTRIBUTING.md#validation) describes the steps.

A handover, an independent review or a local commit alone changes no input, so it is no reason to repeat a check.

The owner reviews all protected files for the founding baseline, each new clone and any missing, invalid or untrusted baseline. For subsequent updates with a trusted baseline, the owner reviews every protected addition, modification and removal since the last acceptance. Follow the [review procedure](../README.md#changing-a-decision).

## Consequences

The [shared harness](0010-shared-agent-harness.md) continues to check the complete protected set on every commit. Only the scope of repeat human review changes. [Owner authority](0007-architectural-authority.md), security controls, live safeguards and [Red Hat product alignment](0015-product-version-management-and-controlled-upgrades.md) remain in force. Only the owner accepts a baseline.

[Current decisions and approval process](../README.md)
