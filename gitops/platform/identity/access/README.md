# Platform access

## Product alignment

**OpenShift 5.0 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

Use separate administrator and developer personas. Route dashboard setting changes through Core. [platform-access ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| [RHDP handoff](../../../../environments/rhdp-aws/README.md#handoff) | [Identity providers](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-identity_provider_overview_2) | Discover existing authentication. With pre-created users disabled, provide missing demo identities and groups through the approved identity configuration. Preserve the supplied administrator. | Verify administrator continuity and separate demo logins on fresh deploy and rebuild. | Pending |
| Groups | [Select admin and user groups](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | Check existing OpenShift groups and explicit membership. Default dashboard access can extend to all authenticated users. | Test administrator, developer and unrelated identities against intended permissions. | Pending |
| External OIDC | [Identity provider configuration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | If external OIDC is selected, compare `groups` values exactly with MaaS subscription groups, including path prefixes. | Test allowed and denied access without recording raw tokens. | Pending |
| Revocation | [Remove user access](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | Account for sessions and resources that can outlive a group change. | Check revocation and cleanup without discarding retained user data. | Pending |
