# Red Hat Developer Hub

One place where developers find their projects, who owns them and what their pipelines did. Nobody has to know which console holds the answer.

> **Status** — Passed validation on the [second cluster](../../README.md#evidence) on 2026-12-30 at `57f6836`. On the first cluster, `ai-developer` signed in and saw Coolstore, its pipelines with their logs and what Argo CD runs. A start takes four to five minutes, because the portal loads its plugins each time.

## Architecture

[aggregate/](aggregate/) combines two parts. [operator/](operator/) installs the Operator in `rhdh-operator`, the namespace that Red Hat recommends. [instance/](instance/) describes the portal in the project `rhdh`.

- **Projects come from GitLab.** The portal looks every five minutes for public projects with a file `catalog-info.yaml` on `main`. It needs no token for that, and this component knows no project by name.
- **People sign in with the OpenShift login**, through Keycloak. Only the accounts in [people.yaml](instance/people.yaml) are accepted. The portal finds them by their complete address in Keycloak, as GitLab does.
- **Pipelines come from OpenShift.** The portal reads them as the ServiceAccount `developer-hub`, which has no permission by itself. A project that wants to appear grants it the role `view`, as [Coolstore](../../../../../demos/enterprise-development/gitops/coolstore/README.md) does. No token is stored.
- **What runs comes from Argo CD.** The portal uses the account `developer-hub` there, whose role allows only reading the Applications of the AppProject `coolstore`. The Platform owns both.
- **The database** is the one that the Operator creates. The portal reads the catalog again from GitLab, so nothing in it is worth a backup.

[plugins.yaml](instance/plugins.yaml) lists the plugins. The sign-in uses the plugin for OpenID Connect, because the one for Keycloak does not send PKCE. Our clients in Keycloak demand it, so a stolen sign-in code is useless. **Tekton and Argo CD are community plugins** without support from Red Hat, approved by the owner on 2026-12-28.

| Written at run time | Why it cannot be in Git |
| --- | --- |
| Secret `developer-hub` | It holds the addresses of this cluster, a key for sessions, the credentials of the client in Keycloak and the token of the account in Argo CD. |
| The address and icon of the `ConsoleLink` `developer-hub` | The address of the portal differs in every cluster. [console-link.yaml](console-link.yaml) declares the rest. |

The [deployment step](../../../../../deployment/lib/ai-appdev/developer-hub.sh) creates the Secret once and never changes it. It applies the link in every deployment, and leaves a link of the same name alone if somebody else manages it. The link opens the portal from the menu of applications in OpenShift and OpenShift AI.

## Dependencies

[GitLab](../gitlab/README.md), and Keycloak of the [Platform](../../../../platform/README.md). [OpenShift Pipelines](../openshift-pipelines/README.md) for the pipelines. The account `developer-hub` in Argo CD, which the bootstrap of the Platform creates. The cluster downloads plugins from `quay.io` and `ghcr.io` whenever the portal starts.

## Deploy

[Deploy the stage](../../README.md#deploy) `40-portal`.

## Verify

```bash
./deployment/deploy.sh validate ai-appdev/portal
```

The [validation of the stage](../../../../../deployment/README.md#validate) shows the first two. A person checks the third.

- **Installed** — OLM reports the pinned build of the Operator as installed.
- **Reconciled** — The `Backstage` resource reports no problem. This does not show that every plugin loaded.
- **Accepted** — Open the address of the Route `developer-hub`, sign in as `ai-developer` and open **Coolstore inventory** in the catalog. In the menu **Deployment**, **Tekton** lists its pipelines and **Deployment Lifecycle** shows what Argo CD deployed.

## Operations

- **Sign-in fails after a cluster restart** — The portal reads the settings of Keycloak when it starts. If Keycloak was not ready then, restart the portal: `oc rollout restart deployment/backstage-developer-hub -n rhdh`.
- **Replace the addresses or credentials** — Needed if an address or the token in Argo CD is new. Delete the Secret `developer-hub` and the client `developer-hub` in Keycloak, then deploy the stage again.
- **Another plugin** — Add it to [plugins.yaml](instance/plugins.yaml) by digest, from the plugin table of the installed release. A community plugin needs owner approval.
- **Upgrade** — Change the Operator build and compare the digests in [plugins.yaml](instance/plugins.yaml) with the plugin table of the new release.

## Recovery and removal

An interrupted deployment continues with the same command. Without its database, the portal fills the catalog again from GitLab. Removal needs owner approval. It includes the client in Keycloak, the `ConsoleLink` `developer-hub` and the role binding in each project that granted access.

## Product alignment

**Red Hat Developer Hub 2.1** · Documentation reviewed 2026-12-28

**Target** — Operator 2.1.1 from the channel `fast-2.1`, which brings only fixes for 2.1. Red Hat’s [life cycle data](https://access.redhat.com/support/policy/updates/developerhub) lists 2.1 for OpenShift 5.0 with full support until 2027-03-09.

| Setting | Official section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Operator | [Configuration of the Operator](https://docs.redhat.com/en/documentation/red_hat_developer_hub/2.1/configure-con_default_configurations_to_establish_a_deployment_foundation) | Mode for all namespaces | The portal becomes ready. | Passed on 2026-12-29 |
| Sign-in | [Authentication with Keycloak](https://docs.redhat.com/en/documentation/red_hat_developer_hub/2.1/get_started-proc_enable_authentication_with_rhbk) | A deviation: Red Hat describes the plugin for Keycloak. The plugin for OpenID Connect also belongs to the product and sends PKCE. It can find a person only by address: with the rule for user names, which only the plugin for Keycloak has, the portal did not start on 2026-12-29. Red Hat recommends the permanent ID for production, which Git cannot know. | `ai-developer` signs in, and another account is refused. | Passed on 2026-12-29. `ai-developer` and `ai-admin` signed in. The cluster administrator `admin` signed in to Keycloak, and Developer Hub refused with “unable to resolve user identity”. With that, the owner’s condition for keeping this plugin in the demo is met. |
| Address | [Default base URLs](https://docs.redhat.com/en/documentation/red_hat_developer_hub/2.1/configure-con_default_configurations_to_establish_a_deployment_foundation) | Our own Route, because Keycloak needs the address before the Operator can start the portal | The address in the browser stays the same after the sign-in. | Passed on 2026-12-29 |
| Menu link | [Custom links](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-creating_custom_links) | The section **Red Hat Applications**, which Dev Spaces also uses | The menus of OpenShift and OpenShift AI open the portal. | Passed on 2026-12-29. Both menus show the link, and in the OpenShift console it opened the portal. |
| Access to the cluster | [Changes to the Deployment](https://docs.redhat.com/en/documentation/red_hat_developer_hub/2.1/configure-ref_configure_rhdh_deployment_when_using_the_operator) | The pod’s own ServiceAccount. The documentation shows a stored token instead. | The page **Tekton** shows pipelines and their logs. | Passed on 2026-12-29 |
| Argo CD | [Argo CD plugin](https://docs.redhat.com/en/documentation/red_hat_developer_hub/2.1/integrate-con_track_deployment_history_and_rollouts_with_argo_cd) | The recommended pair of community plugins, with a [local user](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/secure-gitops_local_user_configuration_in_argo_cd) that has a token and no login | The portal shows Coolstore, and its token cannot read another Application or start a sync. | Passed. On 2026-12-29 the portal showed Coolstore. The Platform tested the token on 2026-12-28: Argo CD refused another Application with status 403, and its permission check answered no for a sync. Nobody tried to start one. |
| AI assistant off | [Fixed in 2.1](https://docs.redhat.com/en/documentation/red_hat_developer_hub/2.1/whats_new-fixed_issues) | `flavours: []` turns off every default extra | No assistant appears. | Passed on 2026-12-29 |

## Limitations

- **Everybody who can sign in may do everything in the portal**, such as removing an entry from the catalog. The next look at GitLab brings it back. Roles become necessary with templates, which create projects.
- The catalog shows whatever a public project in GitLab says about itself.
- The portal has no templates yet. Creating projects in GitLab from a template is a Technology Preview and comes later.
