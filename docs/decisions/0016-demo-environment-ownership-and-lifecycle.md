# 0016 · Demo environment ownership, reproducibility and lifecycle

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-28. The owner approved recording the expected OpenShift release in the environment definition. On 2026-12-24 the owner approved removing provider installation of Lightspeed from the RHDP prerequisites.

## Context

Our first cluster arrived without the requested Lightspeed installation. Managing it in GitOps lets us reproduce its configuration across rebuilds. We regularly rebuild a short-lived demo on a fresh Red Hat Demo Platform (RHDP) cluster and stop it between sessions. A restart must preserve existing state. A rebuild must succeed without access to the previous cluster.

## Decision

Use [rhdp-aws](../../deployment/environments/rhdp-aws/README.md) as the primary validation environment. Its [definition](../../deployment/environments/rhdp-aws/environment.yaml) describes the expected OpenShift release, inputs and operating patterns. Profiles select capabilities.

- **Consume** the RHDP cluster, base nodes and supplied administrator access. Discover the actual identity provider and installed services before writing.
- **Provision** additional GPU capacity and the demo identities, groups and permissions through Platform. Preserve existing administrative access.
- **Leave OpenShift Lightspeed unchecked** when requesting RHDP. Its absence is expected and never delays GitOps bootstrap or Platform readiness. [AI Ops](0021-enterprise-ai-platform-and-capability-modules.md) owns its lifecycle. If an installation already exists, verify its owner before any AI Ops writes. For an external or ambiguous owner, pause the affected work until ownership is clear and any [handoff and rollback](0012-modular-component-and-deployment-contract.md#ownership) have owner approval.

## Consequences

Deploy from reviewed Git state. Resume by checking the same environment in dependency order and recovering only failed services. Rebuild by verifying a new target, supplying fresh credentials and replaying the selected profiles and fixtures. Keep secrets outside Git. Agree retention before teardown and verify the provider’s handling of added GPU instances.

The [lifecycle checks](../../deployment/environments/rhdp-aws/README.md#lifecycle) define the evidence for each path. This decision authorizes no live provisioning, ownership transfer or teardown.

[Current decisions and approval process](../../PROJECT.md)
