# Models-as-a-Service

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../README.md#review-status)

MaaS owns governed access and policy. Core configures activation. After core and inference readiness, Platform restricts candidates to evaluators and [requires approval](../../model-lifecycle/README.md) before granting consumer access. [platform-maas ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

[ADR 0014](../../../../docs/decisions/0014-platform-operator-and-readiness-order.md) requires post-Core checks of Kuadrant and gateway health before MaaS configuration. Verify policies after creation. Test model access only after restricted publication.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Gateway prerequisites | [Deployment checks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Wait for Core, access, observability and PostgreSQL. Recheck Connectivity Link before configuring access. | Require one ready Kuadrant instance, a programmed MaaS gateway and Authorino TLS. | Pending |
| Platform authentication | [LLMInferenceService authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configure_llminferenceservice_authentication) | Keep platform authentication enabled for the shared serving path. Verify actual enforcement even when defaults enable it. | Check identity and API access before publication. Test valid, missing and invalid credentials after publication. | Pending |
| Gateway selection | [Models-as-a-Service deployments](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-gateway_discovery_for_llmd) | Distinguish `maas-default-gateway` from the default llm-d gateway `openshift-ai-inference`. Check the published route and namespace permissions. | Verify the governed gateway is used and access cannot bypass policy. | Pending |
| Enforcement | [MaaS known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Check the expected gateway policies at Platform readiness and model policies on restricted publication. Missing or unenforced policies block access. | Verify `Enforced=True`, denied unauthenticated access and effective rate limits before allowing consumers. | Pending |
| Token limits | [MaaS metering limitations](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | In 3.6, `/v1/messages` and `/v1/responses` can bypass subscription token counting. Do not infer token enforcement from successful authentication. | Test counters and refusal at quota independently for each route before use. | Pending |
| Endpoint coverage | [MaaS support and known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Review metering by route. Embedding model governance is Technology Preview in 3.6. Verify support for each Enterprise RAG endpoint separately. | Prove usage and throttling per route. Hold unverified routes for review and keep the MaaS boundary. | Pending |
