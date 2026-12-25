# 0018 · Pragmatic engineering and lightweight governance

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-25. The owner approved that every validation must justify its cost.

## Context

A single maintainer works with several agents. Repeatedly reviewing unchanged files and maintaining duplicate controls takes time away from building and operating the demo.

## Decision

**Governance serves delivery.** Its measure is how quickly and reliably the demo gets built. Choose the simplest approach that meets the agreed requirement. Add a rule, abstraction, tool or automation only for a demonstrated need or material risk. Prefer [supported native capabilities](0024-prefer-supported-native-capabilities.md). Reuse existing controls. Propose simplifying or retiring mechanisms whose cost outweighs their benefit.

> **Keep decisions separate from implementation.**
>
> Architecture decision records establish enduring design choices, their rationale and consequences. Operational procedures, implementation conventions, commands, examples and validation mechanics belong in their respective guides and tooling.
>
> Maintain each decision in one authoritative location. Reference it elsewhere. Prefer amending or consolidating existing decisions before introducing new ones.

[PROJECT.md](../../PROJECT.md#authoritative-sources) names the authoritative source of each subject.

Ask before adding complexity, “Does this improve the demo, make it more reliable to operate or reduce future maintenance?” If the benefit is unclear, reconsider the change.

> **Every validation must justify its cost.** A check should prevent a material failure, verify an agreed requirement or demonstrate a meaningful user outcome. Reuse valid evidence and retire checks that no longer serve their purpose.

Validate in proportion to what a change can affect. Evidence stays valid while its relevant inputs stay the same. A handover, an independent review or a local commit alone is no reason to repeat a check. Independent reviewers build on the existing evidence and look for architectural errors, regression risks and failure scenarios that no test covers. [CONTRIBUTING.md](../../CONTRIBUTING.md#validation-levels) says what each kind of change needs.

The owner reviews all protected files for the founding baseline, each fresh clone and any missing, invalid or untrusted baseline. For subsequent updates with a trusted baseline, the owner reviews every protected addition, modification and removal since the last acceptance. Follow the [review procedure](../../PROJECT.md#changing-a-decision).

## Consequences

The [shared harness](0010-shared-agent-harness.md) continues to check the complete protected set on every commit. Only the scope of repeat human review changes. [Owner authority](0007-architectural-authority.md), security controls, live safeguards and [Red Hat product alignment](0011-red-hat-product-alignment-and-lifecycle-management.md) remain in force. Only the owner accepts a baseline.

[Current decisions and approval process](../../PROJECT.md)
