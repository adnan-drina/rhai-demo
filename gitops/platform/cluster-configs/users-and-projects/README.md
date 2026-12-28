# Users and projects

Creates the two demo users, the projects they work in and what each of them may do.

> **Status, 2026-12-25** — Deployed on the reference cluster. All permission checks pass, including the cluster-wide read access, alerts and traces of `ai-admin`. The owner signed in to the dashboard as both users. `ai-admin` saw all three projects and the **Settings** menu. `ai-developer` saw **Demo sandbox** and **Model evaluation** only, without **Settings**. Other pages, and the login of the supplied administrator after the change, are unconfirmed. On a fresh cluster on 2026-12-28 the architect [verified the boundaries of both users](../../../../demos/enterprise-ai-platform/README.md#fresh-environment) independently, including the direct request to the private model.

## Architecture

Argo CD owns the projects, one group, one small role and the role bindings in [instance/](instance/).

| Project | Purpose | `ai-admin` | `ai-developer` |
| --- | --- | --- | --- |
| `demo-sandbox` | Demonstrations, with buckets for files, models and pipelines | Administer | Edit |
| `private-models` | Privately hosted models | Administer | No access |
| `model-evaluation` | Benchmarks and evaluations | Administer, and run evaluations | View |

`ai-admin` is also an OpenShift AI administrator through the group `rhods-admins`, which OpenShift AI creates. That group alone cannot read any monitoring data. Two bindings add the [documented access](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability): `view` in `redhat-ods-monitoring` for dashboards and metrics, and OpenShift’s role `cluster-monitoring-view` for the metrics of all projects. The owner approved it for the whole cluster on 2026-12-28, because the [dashboards of the web console](../../components/gpu-operator-certified/README.md#operations) ask for it there. Developers see the metrics of their own projects without a binding.

Gen AI Studio follows the same permissions. The OGX Operator [adds its rights](../../components/openshift-ai/README.md#gen-ai-studio) to the project roles in the table. `ai-admin` can therefore create a Playground in all three projects and `ai-developer` in `demo-sandbox`, where there is no model to choose until one is published to developers. We add no permission for this.

`ai-admin` is no cluster administrator, but looks after OpenShift AI and what it runs on. The owner approved these rights on 2026-12-25:

| Right | Granted by |
| --- | --- |
| See the whole cluster: Operators, nodes, waiting updates, logs and Applications. No Secret. | OpenShift’s role `cluster-reader` |
| Read alerts | OpenShift’s Role `monitoring-alertmanager-view` |
| Read the traces of OpenShift AI | Our role `ai-administrators-traces` |

Two things stay with the cluster administrator, as Red Hat documents: access to [Argo CD itself](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/plan-gitops_default_cluster_scoped_instance) and the [approval of Operator updates](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_the_openshift_ai_operator).

**Storage of the sandbox** — `demo-sandbox` has buckets on the [shared object storage](../../components/openshift-data-foundation/README.md), each with a ready connection in OpenShift AI:

| Connection | Bucket | For |
| --- | --- | --- |
| **Demo sandbox storage** | `demo-sandbox` | Files of workbenches |
| **Demo sandbox models** | `demo-sandbox-models` | Model files |
| **Demo sandbox pipelines** | `demo-sandbox-pipelines` | Pipeline definitions and artifacts |

The [claims](overlays/sandbox-storage/) are an overlay that stage 06 selects, because storage comes after the projects. The storage generates the credentials, so a [step of its own](../../../../deployment/lib/platform/identity.sh) copies them with the address into the connection. It uses the labels and annotations of the dashboard, which lists a Secret only with them. It never changes an existing connection. If one differs from the present credentials or address of its bucket, validation reports it as pending until a [person reviews it](#operations). Everyone who can edit the project can read the credentials, and each set opens only its own bucket.

**Models through MaaS** — Stage 11 selects a second [overlay](overlays/maas-publication/), which keeps the buckets. It labels `private-models` so that its models can attach a route to the [gateway of MaaS](../../components/redhat-connectivity-link/README.md#architecture). The label grants no person access.

The deployment [creates the users](../../../../deployment/lib/platform/identity.sh) in the Keycloak that RHDP provides. They are not manifests, because Git holds no passwords. It runs Keycloak’s own command line inside its pod, which already holds the administrator credentials, over HTTPS with the certificate of its service. It never changes an existing user, a password, the realm, the OAuth configuration or the RHDP administrator.

## Dependencies

[OpenShift AI Core](../../components/openshift-ai/README.md). Set `RHOAI_ADMIN_PASSWORD` and `RHOAI_DEVELOPER_PASSWORD` in `.env`, as [env.example](../../../../env.example) shows. They are read only when a user is missing. `RHOAI_ADMIN_USER` and `RHOAI_DEVELOPER_USER` must name `ai-admin` and `ai-developer`, because groups and permissions in Git use these names.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan access
```

```bash
./deployment/deploy.sh apply access
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-access
```

Any other binding could give a user more than Git does, so a [step of its own](../../../../deployment/lib/platform/identity.sh) asks OpenShift about the boundaries: what neither user may do, such as approve builds, read Secrets or call the private model as `ai-developer`, and one permission each that shows the group works. What the users can see is part of the [walkthrough](../../../../demos/enterprise-ai-platform/README.md). OpenShift answers for the name and the group of each user and does not sign in. After the first deployment, sign in once as each user, confirm that only `ai-admin` can call the private model directly, and confirm that the RHDP administrator still works.

## Operations

- **Change a password** — Use the Keycloak console. The value in `.env` is not used again.
- **Remove access** — Remove the group membership or the role binding. Active sessions can outlive it.
- **Empty the sandbox** — Delete the demonstration’s resources in `demo-sandbox` and the objects in its buckets. Keep the project, the claims and the connections.
- **Review a connection that differs** — If the connection does not match its bucket, validation reports `PENDING` and a deployment to stage 06 or later ends as pending. Either somebody edited it, or the claim was created again and has new credentials. Find out which, and ask whoever edited it. Nothing overwrites it. To return to the credentials of the bucket, delete the Secret of the connection, such as `demo-sandbox-storage`, and deploy again. Then restart workbenches that use it.

## Recovery and removal

An interrupted deployment continues with the same command. On a rebuilt cluster the users are created again from `.env`. Argo CD never prunes the projects or the bucket claims, because they hold models and results. Deleting a claim deletes every object in its bucket. Removal needs owner approval.

## Product alignment

**OpenShift 5.0 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23

Use separate administrator and developer personas. Route dashboard setting changes through Core. [platform-access ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| [RHDP handoff](../../../../deployment/environments/rhdp-aws/README.md#handoff) | [Identity providers](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-identity_provider_overview_2) | Discover existing authentication. With pre-created users disabled, provide missing demo identities and groups through the approved identity configuration. Preserve the supplied administrator. | On 2026-12-24 the reference cluster had Keycloak with the realm `sso` and no group claims, so groups are managed in OpenShift. Verify administrator continuity and both demo logins. | Pending |
| Groups | [Select admin and user groups](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | Check existing OpenShift groups and explicit membership. Default dashboard access can extend to all authenticated users. | Test administrator, developer and unrelated identities against intended permissions. | Pending |
| External OIDC | [Identity provider configuration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | If external OIDC is selected, compare `groups` values exactly with MaaS subscription groups, including path prefixes. | Test allowed and denied access without recording raw tokens. | Pending |
| Revocation | [Remove user access](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-set_up_user_access_and_identity) | Account for sessions and resources that can outlive a group change. | Check revocation and cleanup without discarding retained user data. | Pending |

## Limitations

- On 2026-12-25 **Demo sandbox storage** stored, returned and deleted an object. Its credentials were refused at the bucket of MLflow. The buckets for models and pipelines came later that day, at commit `5aaf749`. Both are bound and their connections match them, but nothing has stored an object in them yet. The first workbench started with the connection, but was stopped after 90 seconds, before anybody stored an object. On a fresh cluster on 2026-12-28 the architect wrote, read and deleted an object from a real workbench. Workbenches and pipelines [should trust](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configure_certificates_for_components) its certificate, because OpenShift AI 3.6 adds the CA of OpenShift’s services to them.
- `demo-sandbox` has no pipeline server. The first one named a bucket that did not exist, and is gone since 2026-12-25. For a new one, take the address, bucket and credentials of **Demo sandbox pipelines**. Red Hat [does not allow a change of these settings](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configuring_pipeline_servers) later, and deleting a server also deletes its pipelines, versions and runs.
- `cluster-reader` shows logs and ConfigMaps of every project. Keep credentials out of both.
- As `ai-admin`, the dashboards under **Observe** show `Bad Request` until a [project is selected](../../components/gpu-operator-certified/README.md#operations). The cause is our narrow role for cluster metrics. With a project, the page lists only the dashboards made for projects. The wider `cluster-monitoring-view` for the whole cluster should avoid that, but it needs [owner approval](../../../../BACKLOG.md#decisions-required).
- Creating users depends on the bootstrap administrator that RHDP leaves in Keycloak. If RHDP disables it, create both users in the Keycloak console.
- A new OpenShift user appears only after the first sign-in. The groups name them in advance.
