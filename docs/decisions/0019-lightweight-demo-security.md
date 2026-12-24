# 0019 · Lightweight demo security

**Status** — Accepted by the project owner on 2026-12-23 in the request to record the RHDP demo security posture.

**Last amended** — 2026-12-24. The owner approved consolidating the RHDP API certificate exception into the demo security policy.

## Context

We regularly rebuild [short-lived RHDP environments](0016-demo-environment-ownership-and-lifecycle.md) with self-signed certificates. The demo needs to show governed access and isolated agent execution without maintaining a separate certificate infrastructure.

## Decision

- Use documented product defaults or the simplest supported configuration that meets the demo requirements. Reuse platform certificate services. Avoid custom PKI, certificate rotation tooling and additional hardening unless a product requirement, agreed scenario or material risk justifies them.
- Accept self-signed certificates on RHDP. Verify connections by default using the appropriate trusted certificate or CA. Keep verification enabled for GitOps repository access, external services and other environments.
- For the configured [RHDP demo API](../../deployment/environments/rhdp-aws/README.md#demo-api-access), accept the current `oc` login with or without certificate verification for authenticated preflight, deployment, routine operations and validation. Require HTTPS and the exact server and user checks in the [shared guard](../../deployment/scripts/lib.sh). Leave the login unchanged. Require no additional opt-in. Report skipped verification as information without changing the exit code or invalidating functional demo results.
- For other known RHDP demo endpoints, only a one-off read-only diagnostic may skip verification. Send no credentials, cookies or sensitive data. Limit the exception to that request and never persist it in configuration or scripts.
- Keep real credentials out of Git. Preserve the cluster and user guard, separate administrator and developer permissions, [MaaS authentication, quotas and rate limits](0003-governed-model-access.md), data access controls and agent isolation.

## Consequences

When [kubeconfig](https://kubernetes.io/docs/reference/config-api/kubeconfig.v1/) disables verification, an impersonator could intercept credentials. The owner accepts this risk for the demo API. Matching the URL and username cannot authenticate the server. Use a trusted API CA to test certificate trust. A one-off unverified diagnostic on another demo endpoint cannot establish readiness, security or release evidence. Repeat that check with verification enabled.

This is a demo policy. [Red Hat product requirements](0011-red-hat-product-alignment-and-lifecycle-management.md) still apply. Document any product deviation in the component README and obtain [owner approval](0007-architectural-authority.md) before implementing it.

[Current decisions and approval process](../../PROJECT.md)
