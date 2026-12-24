# 0018 · Pragmatic engineering and lightweight governance

**Status** — Accepted by the project owner on 2026-12-23 in the request to make simplicity a principle and adopt incremental governance reviews.

**Last amended** — 2026-12-24. The owner approved validation in proportion to risk, the reuse of evidence and the refined principle.

## Context

A single maintainer works with several agents. Repeatedly reviewing unchanged files and maintaining duplicate controls takes time away from building and operating the demo.

## Decision

**Governance serves delivery.** Its measure is how quickly and reliably the demo gets built. Choose the simplest approach that meets the agreed requirement. Add a rule, abstraction, tool or automation only for a demonstrated need or material risk. Reuse existing controls and keep each fact in one place. Propose simplifying or retiring mechanisms whose cost outweighs their benefit.

Ask before adding complexity, “Does this improve the demo, make it more reliable to operate or reduce future maintenance?” If the benefit is unclear, reconsider the change.

Validate in proportion to risk. Use the [level](0010-shared-agent-harness.md) that fits the change while working, and run the final validation once against the finished change. Evidence stays valid while the revision, dependencies and environment that it covers stay the same. Repeat a check when one of them changes, not because another person or agent takes over. Reviewers look for architectural errors, regression risks and failure scenarios that no test covers.

The owner reviews all protected files for the founding baseline, each fresh clone and any missing, invalid or untrusted baseline. For subsequent updates with a trusted baseline, the owner reviews every protected addition, modification and removal since the last acceptance. Follow the [review procedure](../../PROJECT.md#changing-a-decision).

## Consequences

The [shared harness](0010-shared-agent-harness.md) continues to check the complete protected set on every commit. Only the scope of repeat human review changes. [Owner authority](0007-architectural-authority.md), security controls and [Red Hat product alignment](0011-red-hat-product-alignment-and-lifecycle-management.md) remain in force. Only the owner accepts a baseline.

[Current decisions and approval process](../../PROJECT.md)
