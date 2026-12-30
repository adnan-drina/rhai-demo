# GitLab

Keeps the source code of the AI Development Platform and shows every change as a merge request, which a person reviews.

> **Status** — Passed validation on the [second cluster](../../README.md#evidence) on 2026-12-30 at `57f6836`. On the first cluster, `ai-developer` signed in through **OpenShift login**, and a change of Coolstore went through its merge request to `main`.

## Architecture

[operator/](operator/) installs the certified GitLab Operator. [instance/](instance/) holds one `GitLab` resource and what GitLab needs from outside. Everything runs in `gitlab-system`.

- **Repositories** are on a volume of 20 GiB that the Operator creates.
- **Metadata** is in a PostgreSQL 18 instance, and **sessions and jobs** are in a Valkey 8 instance. Both belong to GitLab alone. Only pods of this project can reach them.
- **Uploads** go to the bucket `gitlab-uploads` in our [object storage](../../../../platform/components/openshift-data-foundation/README.md).
- **Sign-in** uses the Keycloak that also signs users in to OpenShift. An account appears at the first sign-in, or a project prepares it and GitLab finds it by the address of the person. Nobody can register otherwise. GitLab reserves usernames that start with `ai-`, so it makes them from the full name in Keycloak: `ai-developer` is **AIdeveloper** there.
- **Left out** — GitLab’s own pipelines, container registry, package registry, large file storage and Kubernetes agent. OpenShift Pipelines builds the applications, and no walkthrough needs the others.

A [deployment step](../../../../../deployment/lib/ai-appdev/gitlab.sh) adds what Git cannot hold. It never changes a Secret that exists.

| Written at run time | Why it cannot be in Git |
| --- | --- |
| Secret `gitlab-database` | Holds a generated password |
| Secret `gitlab-object-storage` | Holds the keys that the bucket claim generated, in the format that GitLab reads |
| Secret `gitlab-oidc` and the Keycloak client `gitlab` | Hold a client secret. The Platform’s function creates the client. |
| `global.hosts.gitlab.name` in the `GitLab` resource | OpenShift assigns the address of the Route, and Git stays independent of the cluster. The owner approved this exception on 2026-12-28. |
| The address and icon of the `ConsoleLink` `gitlab` | The address of GitLab differs in every cluster. [console-link.yaml](console-link.yaml) declares the rest. The link opens GitLab from the menu of applications in OpenShift and OpenShift AI. The step leaves a link of the same name alone if somebody else manages it. |

## Dependencies

[Object storage](../../../../platform/components/openshift-data-foundation/README.md), the [demo users](../../../../platform/cluster-configs/users-and-projects/README.md) with their Keycloak, and cert-manager, which the Operator needs for its webhook. The Platform provides all three.

## Deploy

[Deploy the stage](../../README.md#deploy) `10-workspaces`. It installs `gitlab-operator-kubernetes.v3.7.0`. The first start prepares the database and can take longer than the deployment waits. In that case run the same command again.

On the first cluster, GitLab was available about six minutes after its database could start the migration.

## Verify

```bash
./deployment/deploy.sh validate ai-appdev/workspaces
```

The [validation of the stage](../../../../../deployment/README.md#validate) shows the first two. A person checks the third.

- **Installed** — OLM reports the pinned build of the Operator as installed.
- **Reconciled** — The database, the cache, the bucket and the Route are healthy, and the `GitLab` resource reports no problem.
- **Accepted** — Open the address, choose **OpenShift login** and sign in as `ai-developer`:

```bash
oc get route gitlab -n gitlab-system
```

## Operations

- **Administrator** — The Operator generates the password of `root` once, in the Secret `gitlab-gitlab-initial-root-password`. Use this account only for administration.
- **Setup of projects** — The steps of this solution use a temporary token of `root`, named `rhai-demo`. They revoke it at the end, which we checked after the first use on 2026-12-28, and also after a failure and after Ctrl+C. If GitLab does not answer or the computer stops, the token ends within a day.
- **Git access** — Over HTTPS only. A Route carries no SSH.
- **Replace a credential** — Needed if the bucket or the address is new. Delete its Secret and deploy the stage again. For the sign-in, also delete the client `gitlab` in Keycloak. A change of the sign-in settings alone keeps the client. GitLab does not notice a new Secret by itself, so restart the Deployment `gitlab-webservice-default` afterwards.
- **After a restart of the environment** — Wait about ten minutes. The worker `gitlab-sidekiq` can start more slowly than its health check allows, and OpenShift then starts it again. On 2026-12-29 it was ready at the third start without any action.
- **The first migration failed** — The Operator does not repeat a failed Job, so GitLab stays at **Preparing**. Find the cause in the log of the Job’s pod and correct it. Then delete only the failed Job, and the Operator creates it again:

  ```bash
  oc get jobs -n gitlab-system -l app=migrations
  ```

- **Upgrade** — Follow [ADR 0015](../../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Upgrade one minor release at a time, the Operator first and then `spec.chart.version`. Check the versions of PostgreSQL and Valkey that the new release needs.
- **Backup** — None is configured. Take volume snapshots of the database and the repositories before an upgrade.

## Recovery and removal

An interrupted deployment continues with the same command. If the Secret `gitlab-database` is lost, the deployment stops and a person decides how to restore it. The Secret `gitlab-rails-secret` encrypts data in the database, so keep a copy of it with every snapshot. A restore is untested.

Argo CD never prunes GitLab, its database, its cache or its bucket. Deleting the bucket claim deletes every upload. Removal needs owner approval. It includes the `ConsoleLink` `gitlab`.

## Product alignment

**GitLab 19.7, Operator 3.7** · Documentation reviewed 2026-12-28

**Target** — Operator 3.7 on the channel `stable` of the certified catalog, approved by the owner on 2026-12-28. Git pins `gitlab-operator-kubernetes.v3.7.0` and chart 10.7.0, which is GitLab 19.7.0 in the Community Edition. GitLab supports this product, not Red Hat.

| Setting | Official section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Platform | [Supported versions](https://docs.gitlab.com/operator/installation/) | Operator 3.7.0 is the first that supports OpenShift 5.0 | The pinned build runs. | Verified 2026-12-28 on 5.0.6 |
| Installation | [Operator installation](https://docs.gitlab.com/operator/installation/) | Through OLM, with cert-manager for the webhook | See GITLAB-1. | Deviation GITLAB-1 |
| Address | [OpenShift Routes](https://docs.gitlab.com/operator/openshift_ingress/) | GitLab documents Routes that OpenShift derives from an Ingress. Our [Route](instance/route.yaml) points to the same Service and needs no domain in Git. | GitLab opens at the address, and Argo CD leaves the address in the `GitLab` resource alone. | Verified 2026-12-28. The Application stays Synced. |
| Database | [Requirements](https://docs.gitlab.com/install/requirements/) | PostgreSQL 17 or 18 with `amcheck`, `btree_gist` and `pg_trgm`. The [Red Hat image](instance/database.yaml) creates them. The first migration needs [more locks](instance/database-options.yaml) than the image allows. | GitLab’s migrations succeed. | Verified 2026-12-28, after the first try ended with `out of shared memory`. With more locks from the start, the first try succeeded on 2026-12-30 at `57f6836`. |
| Database size | [Required settings](https://docs.gitlab.com/administration/postgresql/tune/) | GitLab asks for 400 connections and 2 GB of shared buffers. The image sets 100 and 512 MB, which we keep for one replica and a few users. | GitLab does not run out of connections during the walkthrough. | Passed on 2026-12-29. The log shows no refused connection, and 48 of 100 were open afterwards. |
| Cache | [Requirements](https://docs.gitlab.com/install/requirements/) | Valkey 7.2 or later. We run Red Hat’s image of Valkey 8. | Sign-in and background jobs work. | Passed on 2026-12-29 |
| Object storage | [Consolidated form](https://docs.gitlab.com/administration/object_storage/) | One connection for all types, which GitLab recommends. Only uploads are on. | An uploaded image appears again after a restart. | Passed on 2026-12-30. After the restart of the cluster, GitLab showed an avatar that its own setup had stored in the bucket. |
| Menu link | [Custom links](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-creating_custom_links) | A section of its own, **Developer Tools**, because GitLab is not a Red Hat product | The menus of OpenShift and OpenShift AI open GitLab. | Passed on 2026-12-29. Both menus show the link, and in the OpenShift console it opened GitLab. |
| Sign-in | [OpenID Connect](https://docs.gitlab.com/administration/auth/oidc/) | Discovery, `sub` as identifier and PKCE. A [prepared account](https://docs.gitlab.com/integration/omniauth/) is linked by its address, which only Keycloak’s administrators set. | `ai-developer` signs in and gets an account. | Passed on 2026-12-29. The account is **AIdeveloper**. |

**Deviation GITLAB-1, approved by the owner on 2026-12-28** — GitLab calls the [installation through OLM](https://docs.gitlab.com/operator/installation/) experimental and does not support problems of instances installed this way.

- **Why we use it** — It keeps one way to install Operators, with a pinned build and an approval. The alternative is a large generated manifest that we would have to maintain.
- **Affected** — Only this solution. The Platform does not use GitLab.
- **Risk** — No vendor support, and an upgrade can fail. The volumes of the database and the repositories remain.
- **Way back** — Install the same Operator release from GitLab’s manifest. The `GitLab` resource and its data stay the same. This is untested.
- **Reconsider** when GitLab supports OLM, when an upgrade fails, or when somebody wants to use this outside a demonstration.

## Limitations

- One replica of each part. GitLab is unavailable while one of them restarts.
- Connections to the database and the cache are not encrypted, and the cache has no password. A network policy admits only pods of this project, which is the [demo posture](../../../../../docs/decisions/0019-lightweight-demo-security.md).
- Everyone who can sign in to OpenShift gets an account.
- No backup is configured.
