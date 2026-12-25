# 0018 · Pragmatic engineering and lightweight governance

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-25. The owner approved limiting every change to the smallest one that a requirement or a demonstrated risk needs, and validating products only through their documentation and real deployments.

## Context

A single maintainer works with several agents. Repeatedly reviewing unchanged files and maintaining duplicate controls takes time away from building and operating the demo.

## Decision

**Governance serves delivery.** Its measure is how quickly and reliably the demo gets built.

**Implement only the smallest change that satisfies an agreed requirement or mitigates a demonstrated material risk.** This applies to code, rules, tools and documents alike. Leave out speculative functions, premature abstractions, unnecessary extension points and compatibility with hypothetical requirements. Recommend unrelated improvements separately. A solution that needs no additional code is a valid engineering outcome.

Prefer [supported native capabilities](0024-prefer-supported-native-capabilities.md) and reuse existing controls. Propose simplifying or retiring mechanisms whose cost outweighs their benefit.

> **Keep decisions separate from implementation.**
>
> Architecture decision records establish enduring design choices, their rationale and consequences. Operational procedures, implementation conventions, commands, examples and validation mechanics belong in their respective guides and tooling.
>
> Maintain each decision in one authoritative location. Reference it elsewhere. Prefer amending or consolidating existing decisions before introducing new ones.

[PROJECT.md](../../PROJECT.md#authoritative-sources) names the authoritative source of each subject.

> **Every validation must justify its cost.** Each check protects a distinct requirement, a material failure scenario or an outcome that a user can observe. Choose the least expensive evidence that is sufficient. Reuse valid evidence and retire checks that are obsolete or repeat another one.

> **Validate Red Hat products using official product documentation and actual product deployments. Do not build or maintain project-specific simulations of product behavior. Keep verification proportional to the needs of a demonstration environment.**

This rules out imitations of a cluster or product, fake clients, synthetic environments with their fixtures, and regression suites built on them. Light checks of syntax, rendering and structure in Git stay. The live readiness checks and functional tests show that the demonstration works, and a complete deployment on a fresh RHDP environment is its final proof. [CONTRIBUTING.md](../../CONTRIBUTING.md#validation) describes the steps.

Evidence stays valid while its relevant inputs stay the same. A handover, an independent review or a local commit alone is no reason to repeat a check.

The owner reviews all protected files for the founding baseline, each new checkout and any missing, invalid or untrusted baseline. For subsequent updates with a trusted baseline, the owner reviews every protected addition, modification and removal since the last acceptance. Follow the [review procedure](../../PROJECT.md#changing-a-decision).

## Consequences

The [shared harness](0010-shared-agent-harness.md) continues to check the complete protected set on every commit. Only the scope of repeat human review changes. [Owner authority](0007-architectural-authority.md), security controls, live safeguards and [Red Hat product alignment](0011-red-hat-product-alignment-and-lifecycle-management.md) remain in force. Only the owner accepts a baseline.

[Current decisions and approval process](../../PROJECT.md)
