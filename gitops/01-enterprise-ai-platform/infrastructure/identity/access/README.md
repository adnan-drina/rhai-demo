# Platform access

Creates the two demo users, the projects they work in and what each of them may do.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[Argo CD](application.yaml) owns the projects, one group and the role bindings in [manifests/](manifests/).

| Project | Purpose | `ai-admin` | `ai-developer` |
| --- | --- | --- | --- |
| `demo-sandbox` | Empty start for demonstrations | Administer | Edit |
| `private-models` | Privately hosted models | Administer | No access |
| `model-evaluation` | Benchmarks and evaluations | Administer | View, and run evaluations |

`ai-admin` is also an OpenShift AI administrator through the group `rhods-admins`, which OpenShift AI creates.

[configure.sh](configure.sh) creates the users in the Keycloak that RHDP provides. They are not manifests, because Git holds no passwords. It runs Keycloak’s own command line inside its pod, so the administrator credentials never leave the pod. It never changes an existing user, a password, the realm, the OAuth configuration or the RHDP administrator.

## Dependencies

[OpenShift AI Core](../../openshift-ai/core/README.md). Set `DEMO_AI_ADMIN_PASSWORD` and `DEMO_AI_DEVELOPER_PASSWORD` in `.env`, as [env.example](../../../../../env.example) shows. They are read only when a user is missing.

## Deploy

Review the plan, then deploy. [Deployment](../../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-access --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-access
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-access
```

[validate.sh](validate.sh) asks OpenShift what each user may do in each project and checks that `demo-sandbox` is empty. It does not sign in. After the first deployment, sign in once as each user and confirm that the RHDP administrator still works.

## Operations

- **Change a password** — Use the Keycloak console. The value in `.env` is not used again.
- **Remove access** — Remove the group membership or the role binding. Active sessions can outlive it.
- **Empty the sandbox** — Delete the demonstration’s resources in `demo-sandbox`, not the project.

## Recovery and removal

An interrupted deployment continues with the same command. On a rebuilt cluster the users are created again from `.env`. Argo CD never prunes the projects, because they hold models and results. Removal needs owner approval.

## Product alignment

**OpenShift 5.0 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

Use separate administrator and developer personas. Route dashboard setting changes through Core. [platform-access ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| [RHDP handoff](../../../../../deployment/environments/rhdp-aws/README.md#handoff) | [Identity providers](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-identity_provider_overview_2) | Discover existing authentication. With pre-created users disabled, provide missing demo identities and groups through the approved identity configuration. Preserve the supplied administrator. | On 2026-12-24 the reference cluster had Keycloak with the realm `sso` and no group claims, so groups are managed in OpenShift. Verify administrator continuity and both demo logins. | Pending |
| Groups | [Select admin and user groups](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | Check existing OpenShift groups and explicit membership. Default dashboard access can extend to all authenticated users. | Test administrator, developer and unrelated identities against intended permissions. | Pending |
| External OIDC | [Identity provider configuration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | If external OIDC is selected, compare `groups` values exactly with MaaS subscription groups, including path prefixes. | Test allowed and denied access without recording raw tokens. | Pending |
| Revocation | [Remove user access](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | Account for sessions and resources that can outlive a group change. | Check revocation and cleanup without discarding retained user data. | Pending |

## Limitations

- Creating users depends on the bootstrap administrator that RHDP leaves in Keycloak. If RHDP disables it, create both users in the Keycloak console.
- A new OpenShift user appears only after the first sign-in. The groups name them in advance.
