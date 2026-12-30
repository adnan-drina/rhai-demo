# 0016 · Demo environment ownership, reproducibility and lifecycle

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved operating windows, and rules for sharing the live environment that need no dedicated coordinator. Git holds the earlier amendments.

## Context

Our first cluster arrived without the requested Lightspeed installation. Managing it in GitOps lets us reproduce its configuration across rebuilds. We regularly rebuild a short-lived demo on a fresh Red Hat Demo Platform (RHDP) cluster and stop it between sessions. A restart must preserve existing state. A rebuild must succeed without access to the previous cluster.

## Decision

Use [rhdp-aws](../../deployment/environments/rhdp-aws/README.md) as the primary validation environment. Its [definition](../../deployment/environments/rhdp-aws/environment.yaml) describes the expected OpenShift release, inputs and operating patterns. Profiles select capabilities.

- **Consume** the RHDP cluster, base nodes and supplied administrator access. Discover the actual identity provider and installed services before writing.
- **Provision** additional GPU capacity and the demo identities, groups and permissions through Platform. Preserve existing administrative access.
- **Leave OpenShift Lightspeed unchecked** when requesting RHDP. Its absence is expected and never delays GitOps bootstrap or Platform readiness. [AI Ops](0021-enterprise-ai-platform-and-capability-modules.md) owns its lifecycle. If an installation already exists, verify its owner before any AI Ops writes. For an external or ambiguous owner, pause the affected work until ownership is clear and any [handoff and rollback](0012-modular-component-and-deployment-contract.md#ownership) have owner approval.

### Shared environment

Several people can work on the same live environment. Whoever runs an operation on it is the environment operator for that time.

- **Coordinate.** Deployments, restarts, evaluations and demonstrations can disturb each other. Before an operation starts, check that none of them is running. Agree on the moment with everyone it affects, as described for [parallel work](../../CONTRIBUTING.md#work-in-parallel).
- **Watch cost and dates.** GPU workers cost money while they run, and RHDP ends an environment on a fixed date.
- **Keep the evidence.** Preserve the important operational evidence before an environment is retired.
- **Correct defects in Git.** If operation shows a defect, the module that owns the component corrects it permanently in Git.

These rules add no approval. [Decision rights](../README.md#who-decides) and security controls apply to everyone.

### Operating window

The owner can authorize the operation of the environment once for a period of time. The owner’s message is the authorization. It names:

1. **Time** — when the window begins and ends
2. **Capacity** — how many GPU workers may run
3. **Spending** — the most that it may cost
4. **Purpose** — what the environment is needed for

Within these limits the environment operator decides alone, as often as needed:

- start and stop the environment
- activate and remove GPU workers, and choose the zone
- start and stop models
- run authorized deployments and their corrections
- carry out routine recovery, which follows a documented procedure and keeps the data
- validate the operation and coordinate it with others

**The limits end it.** Before the time or the spending runs out, the environment operator stops what costs money. If the work needs longer, ask the owner first. More capacity, more spending and destructive recovery also need the owner. An assignment can include GPU use within its own limits, coordinated in the same way.

Watch the limits with what RHDP, AWS and the [existing commands](../../deployment/README.md#pause-and-resume-the-gpu) show. The project adds no schedule, spending control or record of authorizations.

## Consequences

Deploy from reviewed Git state. Resume by checking the same environment in dependency order and recovering only failed services. Rebuild by verifying a new target, supplying fresh credentials and replaying the selected profiles and fixtures. Keep secrets outside Git. Agree retention before teardown and verify the provider’s handling of added GPU instances.

The [lifecycle checks](../../deployment/environments/rhdp-aws/README.md#lifecycle) define the evidence for each path. This decision authorizes no GPU, spending, ownership transfer or teardown by itself.

[Current decisions and approval process](../README.md)
