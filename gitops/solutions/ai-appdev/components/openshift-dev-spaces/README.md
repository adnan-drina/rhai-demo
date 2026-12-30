# OpenShift Dev Spaces

Gives every developer a ready workspace in the browser, with an editor, a terminal and the tools of the project. Nothing has to be installed on a laptop.

> **Status, 2026-12-30** — [Not deployed](../../README.md). On the previous environment, the Operator and Dev Spaces 3.32.1 ran on OpenShift 5.0.6, and validation passed, also with the login at GitLab. The first workspace of `ai-developer` started in about four minutes, including the download of the images.

## Architecture

[operator/](operator/) holds the Subscription. [instance/](instance/) holds the project `openshift-devspaces`, one `CheCluster` and the permission that lets Argo CD configure it.

- **The Operator** serves all projects, so it runs in `openshift-operators` with the OperatorGroup that OpenShift provides. It brings the DevWorkspace Operator, whose build the [Subscription](operator/subscription.yaml) lists.
- **Workspaces** run in a project of their own for each developer, which Dev Spaces creates at the first start.
- **Storage** — Each workspace gets a volume for its files and its home directory, so the settings of the assistants survive a restart.
- **Editor extensions** come from the public registry `open-vsx.org`. The registry that Dev Spaces 3.32 can run itself stays off, because it would add a server and a database that starts empty.

### Login at GitLab

From stage `20-coding` on, a developer starts a workspace from a repository in [GitLab](../gitlab/README.md) and can push from it without a password or token. The [overlay](overlays/gitlab/) lets Dev Spaces renew these logins, because GitLab ends each one after two hours.

A [deployment step](../../../../../deployment/lib/ai-appdev/dev-spaces.sh) registers Dev Spaces as an application in GitLab and writes the Secret `gitlab-oauth-config`. Git cannot hold either, because GitLab generates the credentials. The step uses an administrator token of GitLab that it creates for this and revokes at the end. It never changes a Secret that exists.

## Dependencies

No other component in stage `10-workspaces`. The login needs GitLab, which that stage deploys. Every workspace needs a volume from the default storage class.

## Deploy

[Deploy the stage](../../README.md#deploy) `10-workspaces`. It installs `devspacesoperator.v3.32.1`. Stage `20-coding` adds the login.

## Verify

```bash
./deployment/deploy.sh validate ai-appdev/workspaces
```

The [validation of the stage](../../../../../deployment/README.md#validate) shows the first two. A person checks the third.

- **Installed** — OLM reports the pinned build of the Operator as installed.
- **Reconciled** — The `CheCluster` reports no problem.
- **Accepted** — Sign in as `ai-developer`, start an empty workspace and open its terminal. From stage `20-coding` on, a workspace also pushes to GitLab without a password.

## Operations

- **Limits** — Two running workspaces for each developer, 20 GiB for each workspace. A workspace stops after 60 minutes without activity.
- **First start** — A machine downloads the images once, so a start may take up to 15 minutes before it counts as failed.
- **Connect GitLab** — GitLab asks for consent when a developer opens a project from there for the first time. Answer within a few minutes, or the request expires and has to start again. Running workspaces then restart to receive the credentials.
- **Replace the login at GitLab** — Needed if GitLab has a new address. Delete the Secret and the application **OpenShift Dev Spaces** in GitLab, and deploy the stage again.
- **Upgrade** — Follow [ADR 0015](../../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Stop the workspaces first, and update both builds in the Subscription together.

## Recovery and removal

An interrupted deployment continues with the same command. Work that was not pushed to Git exists only on the volume of the workspace, and deleting a workspace deletes it. Removal needs owner approval.

## Product alignment

**OpenShift Dev Spaces 3.32** · Documentation reviewed 2026-12-28

**Target** — Version 3.32 on the channel `stable`, approved by the owner on 2026-12-28. Git pins `devspacesoperator.v3.32.1`, with manual approval of each build. Red Hat’s [life cycle page](https://access.redhat.com/support/policy/updates/openshift_operators) lists 3.32 for OpenShift 5.0 with full support until 2027-02-28. The product documentation still names 4.16 to 4.22.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Installation | [Deploy with GitOps](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/install-proc_deploying_devspaces_using_gitops) | Subscription in `openshift-operators` and one `CheCluster` named `devspaces` | The pinned builds run, and both come in one InstallPlan. | Verified 2026-12-28 |
| Storage | [Workspace storage](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/configure-proc_configuring_storage_sizes) | `per-workspace` with 20Gi and a persistent home, in [checluster.yaml](instance/checluster.yaml) | A setting in the home directory survives a restart. | Passed on 2026-12-29 |
| Extensions | [Disable the managed Open VSX registry](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_disabling_the_managed_open_vsx_registry) | `openVSXURL` names the public registry | An extension installs in a workspace. | Passed on 2026-12-29 with Kilo Code 7.4.8, which the devfile downloads from there and the editor installs. |
| Login at GitLab | [GitLab application](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/integrate-proc_setting_up_the_gitlab_authorized_application) and [its Secret](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/integrate-proc_applying_the_gitlab_authorized_application_secret) | Confidential, with the scopes `api`, `write_repository` and `openid` | `ai-developer` starts a workspace from GitLab and pushes a branch. | Passed on 2026-12-29 |
| Longer sessions | [Refresh tokens](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/integrate-proc_refreshing_oauth_tokens_automatically) | On, in the [overlay](overlays/gitlab/checluster.yaml), with the default period | A push succeeds in a workspace that has run for more than two hours. | Passed on 2026-12-29, after three hours |
| Access | [Restrict access](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/secure-proc_configuring_advanced_authorization) | Everyone who can sign in to OpenShift may use it, which is the default | Decide with the walkthrough whether to limit it to a group. | Open. The walkthrough worked with the default, and the owner has not asked for a limit. |

## Limitations

- Full support for 3.32 ends on 2027-02-28, so an upgrade is due soon after the first deployment.
- Workspaces need internet access for the editor extensions.
- Panels of the editor such as Kilo Code [may not load](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/troubleshoot-con_troubleshooting_webview_loading_error) in an Incognito or Private window, and did not in the browser of the Claude app on 2026-12-29. Use a regular window of Chrome.
