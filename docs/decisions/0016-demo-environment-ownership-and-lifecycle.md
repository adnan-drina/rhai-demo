# 0016 · Demo environment ownership, reproducibility and lifecycle

**Status** — Accepted by the project owner on 2026-12-23 in the request to define the RHDP AWS environment and its Platform dependencies.

> [ADR 0021](0021-enterprise-ai-platform-and-capability-modules.md) updates the provider of the approved Lightspeed model.

## Context

We regularly rebuild a short-lived demo on a fresh Red Hat Demo Platform (RHDP) cluster and stop it between sessions. A restart must preserve existing state. A rebuild must succeed without access to the previous cluster.

## Decision

Use [rhdp-aws](../../deployment/environments/rhdp-aws/README.md) as the primary validation environment. Its [definition](../../deployment/environments/rhdp-aws/environment.yaml) describes expected inputs and operating patterns. Profiles select capabilities. [versions.yaml](../../versions.yaml) holds product targets.

- **Consume** the RHDP cluster, base nodes and supplied administrator access. Discover the actual identity provider and installed services before writing.
- **Provision** additional GPU capacity and the demo identities, groups and permissions through Platform. Preserve existing administrative access.
- **Adopt** OpenShift Lightspeed configuration and operations only after verifying the existing installation and a single owner. Connect it through [MaaS](0003-governed-model-access.md) after Inference publishes and verifies a suitable model. Keep the [15-component readiness gate](../../gitops/01-enterprise-ai-platform/ARCHITECTURE.md#readiness-gates) independent of Lightspeed.

## Consequences

Deploy from reviewed Git state. Resume by checking the same environment in dependency order and recovering only failed services. Rebuild by verifying a new target, supplying fresh credentials and replaying the selected profiles and fixtures. Keep secrets outside Git. Agree retention before teardown and verify the provider’s handling of added GPU instances.

The [lifecycle checks](../../deployment/environments/rhdp-aws/README.md#lifecycle) define the evidence for each path. This decision authorizes no live provisioning, ownership transfer or teardown.

[Current decisions and approval process](../../PROJECT.md)
