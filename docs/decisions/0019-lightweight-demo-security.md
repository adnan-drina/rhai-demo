# 0019 · Lightweight demo security

**Status** — Accepted by the project owner on 2026-12-23 in the request to record the RHDP demo security posture.

## Context

We regularly rebuild [short-lived RHDP environments](0016-demo-environment-ownership-and-lifecycle.md) with self-signed certificates. The demo needs to show governed access and isolated agent execution without maintaining a separate certificate infrastructure.

## Decision

- Use documented product defaults or the simplest supported configuration that meets the demo requirements. Reuse platform certificate services. Avoid custom PKI, certificate rotation tooling and additional hardening unless a product requirement, agreed scenario or material risk justifies them.
- Accept self-signed certificates on RHDP. Verify the server by default using the appropriate trusted certificate or CA. Keep verification enabled for authenticated requests, automation, GitOps, validation and external services.
- Only a one-off, read-only diagnostic against a known RHDP demo endpoint may skip server certificate verification. Send no credentials, cookies or sensitive data. Limit the exception to that request. Never persist it in configuration or scripts.
- Keep real credentials out of Git. Preserve the cluster and user guard, separate administrator and developer permissions, [MaaS authentication, quotas and rate limits](0003-governed-model-access.md), data access controls and agent isolation.

## Consequences

An unverified response can help diagnose connectivity. It cannot establish server identity or count as readiness, security or release evidence. Repeat the check with verification enabled.

This is a demo policy. [Red Hat product requirements](0011-red-hat-product-alignment-and-lifecycle-management.md) still apply. Document any product deviation in the component README and obtain [owner approval](0007-architectural-authority.md) before implementing it.

[Current decisions and approval process](../../PROJECT.md)
