# Coolstore

The sample project of [Enterprise AI Development](../../README.md): a small Quarkus service that tells a shop what is in stock. Developers change it with the assistant and submit the change for review.

> **Status, 2026-12-30** — [Not deployed](../../../../gitops/solutions/ai-appdev/README.md). On the previous environment, all three stages passed validation. One change went from a workspace through a refused and a successful check to the running service, and a revert brought the starting version back.

## Architecture

| Stage | Adds | Needs |
| --- | --- | --- |
| `10-project` | The team and the source code in GitLab, and the project `coolstore-dev` in OpenShift | Stage `20-coding` of the [AI Development Platform](../../../../gitops/solutions/ai-appdev/README.md#stages) |
| `20-delivery` | A check of every merge request, an image of every merged change, and a second repository from which Argo CD runs it | Stage `30-delivery` of the same solution, and the AppProject `coolstore` of the Platform |
| `30-portal` | The project, its pipelines and what runs in Developer Hub | Stage `40-portal` of the same solution |

[instance/](instance/) holds the OpenShift project, which `ai-developers` can look at and not change. [overlays/delivery/](overlays/delivery/) adds the project `coolstore-build`, in which the pipelines run. [overlays/portal/](overlays/portal/) lets [Developer Hub](../../../../gitops/solutions/ai-appdev/components/developer-hub/README.md) read them. The project describes itself for the portal in [catalog-info.yaml](../../repositories/coolstore-inventory-service/catalog-info.yaml).

**The team** — `ai-developer` develops, and `ai-admin` reviews and merges. Only a Maintainer can change the branch `main`, so a developer needs a merge request and a Maintainer has to merge it.

**The source code** starts as one commit: the [public example](https://github.com/adnan-drina/coolstore-inventory-service) at a fixed commit, with [our files](../../repositories/coolstore-inventory-service/) on top. They bring the current workspace image and one reviewed build of Kilo Code. They also empty the list of recommended extensions in `.vscode/`. The example names Kilo Code there without a version, and Dev Spaces [installs what that list names](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/develop-proc_automating_installation_of_vscode_extensions). The project is public inside GitLab, because the example is public anyway. That way workspaces and pipelines can read it without a credential.

A [deployment step](../../../../deployment/lib/ai-appdev/coolstore.sh) creates the accounts, the group and the repository. They live inside GitLab, so Argo CD cannot create them. It uses an administrator token of GitLab that it creates for this and revokes at the end. **A repository that has content is never changed**, because from then on it belongs to its team.

### From a merge request to the running application

| Event in GitLab | [Pipeline](../../repositories/coolstore-inventory-service/.tekton/) | Result |
| --- | --- | --- |
| Merge request to `main` | Runs the tests and sends the change to SonarQube | GitLab shows the result and allows the merge only if both pass |
| Merge | Repeats the check, builds the image and pushes it to the registry of OpenShift | The digest of the image is a commit in the project [coolstore-gitops](../../repositories/coolstore-gitops/) |
| That commit | None. Argo CD looks at the project every few minutes. | The new image runs in `coolstore-dev` |

- **The definition of the pipelines comes from `main`**, so a merge request cannot change the check that it has to pass.
- **The code under test gets no access to the cluster.** It sees one token, which can only send results of this project to SonarQube.
- **Three Secrets in `coolstore-build`** hold the tokens. Each belongs to a project and not to a person. The one for `coolstore-gitops` can push there and do nothing else.
- **The deployment step** creates these tokens, the project in SonarQube, and the webhook in GitLab, and makes a successful pipeline mandatory for every merge. It ends with a first pipeline, so SonarQube knows the code that later changes are compared with.
- **[The `Repository`](pipelines-repository.yaml)** tells OpenShift Pipelines about this project. The step adds the public address of GitLab and applies it. Argo CD cannot, because the address differs in every cluster and OpenShift Pipelines refuses a `Repository` without one.

### What Argo CD may do here

Whoever can push to `coolstore-gitops` changes the cluster: a Maintainer and the token of the pipeline. The owner approved this on 2026-12-28 within these limits.

- **The AppProject `coolstore`** allows this one repository as source, `coolstore-dev` as destination, and only Services, Deployments and Routes. The Platform owns it.
- **[A Role in `coolstore-dev`](overlays/delivery/argocd-access.yaml)** lets Argo CD create and change Deployments and Routes there, and delete nothing.
- **The [Application](../argocd/coolstore.yaml)** never prunes. The deployment step applies it, because an ApplicationSet deploys only from the repository of this demo. That is an exception to [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md#composition-and-profiles), which the owner approved on 2026-12-28 for this one Application.

Argo CD reads GitLab through its Service inside the cluster, without encryption and without a credential. Git therefore names no address of a cluster.

## Dependencies

[GitLab](../../../../gitops/solutions/ai-appdev/components/gitlab/README.md), [Dev Spaces with its login](../../../../gitops/solutions/ai-appdev/components/openshift-dev-spaces/README.md#login-at-gitlab) and [Kilo Code](../../../../gitops/solutions/ai-appdev/components/kilo-code/README.md). Delivery also needs [OpenShift Pipelines](../../../../gitops/solutions/ai-appdev/components/openshift-pipelines/README.md) and [SonarQube](../../../../gitops/solutions/ai-appdev/components/sonarqube/README.md). The machine that deploys needs access to GitHub.

## Deploy

After the last stage of the solution:

```bash
./deployment/deploy.sh apply enterprise-development
```

One command deploys all three stages, starts the first pipeline and waits for its result. With a smaller part of the solution, name the stage that fits it, as in `enterprise-development/project`. [Deployment](../../../../deployment/README.md#deploy) explains the command and its exit codes.

**Time on the previous environment** — 10 minutes in three commands, 6 of them for the stage with the first pipeline.

## Verify

```bash
./deployment/deploy.sh validate enterprise-development
```

No product is installed here. The [validation](../../../../deployment/README.md#validate) shows that the OpenShift projects and permissions are in place. From stage `20-delivery` on it also reads the result of the real pipeline, and starts none itself:

- **The pipeline of `main` succeeded for the commit that is on `main` now.** It waits for the quality gate before it builds, so this covers the tests, the gate and the image. A failed run fails the validation, and a missing or unfinished one is pending.
- **Argo CD runs what `coolstore-gitops` describes.**

The first analysis has nothing to compare with. It shows that the quality gate answers, not that it refuses. The [walkthrough](../../README.md#step-5--submit-the-change) shows a refusal, and a person who reviews and merges.

**Accepted** — Sign in to GitLab as `ai-developer`, copy the address of the project **coolstore-inventory-service** and start a workspace from it in Dev Spaces. Run the task **1. Run the tests**. With delivery, push a branch and open a merge request. It shows the pipeline after a few seconds, and its log shows whether the quality gate passed.

## Operations

- **Go back to an earlier version** — Revert the last commit in `coolstore-gitops`. Argo CD then runs the image before it.
- **The first pipeline is missing or failed** — The deployment starts it once, and the validation says which of the two it is. Look at the run with `oc get pipelinerun -n coolstore-build`, correct the cause and repeat it in GitLab as `ai-admin`: open **Settings > Webhooks** of the project and choose **Test > Push events**.
- **Repeat a check** — Comment `/test` in the merge request. It also repeats a check that succeeded.
- **Start again for the next session** — [Revert the change](#start-again-for-the-next-session).
- **Tokens of GitLab end after 360 days** — The token for SonarQube has no end. To replace those of GitLab, delete the Secrets `gitlab-webhook` and `coolstore-gitops` and the webhook in GitLab, then deploy the stage again.
- **Another starting point** — Change the commit in the deployment step and the files in [repositories/](../../repositories/) together.

### Start again for the next session

A normal revert takes back the change of the last session. Projects, accounts, credentials, earlier merge requests and the history of SonarQube stay.

1. In GitLab, as `ai-developer`, open the merged merge request of the last session, which came from the branch `inventory-stats`. Choose **Revert**, keep **Start a new merge request** and create it. GitLab [takes back this one merge](https://docs.gitlab.com/user/project/merge_requests/revert_changes/), so other changes that were merged since then stay.
2. When its pipeline has passed, `ai-admin` merges it. Argo CD then runs the version without the change, about five minutes later.
3. Start the next session in a new workspace. The old one still has the branches of the last session.

The quality gate allows this, because a revert adds no lines that need a test. It still refuses a change without tests afterwards, because SonarQube compares with the first analysis of this version. A complete second session with Kilo Code has not run yet. Raising the version in `pom.xml` would move that baseline.

**If a revert is not enough** — Create everything again. This removes every change and merge request, so it needs the approval of the owner. Delete the project in GitLab as an administrator and deploy the stage again. With delivery, delete both projects in GitLab and the project in SonarQube, and in `coolstore-build` the three Secrets and the `Repository`.

## Recovery and removal

An interrupted deployment continues with the same command, and an empty repository is filled again. Removal needs owner approval. Delete the Application `coolstore`, the group in GitLab and the projects `coolstore-dev` and `coolstore-build` in OpenShift.

## Product alignment

**Red Hat build of Quarkus 3.27, OpenJDK 21** · Reviewed 2026-12-28

The versions come with the example. No product is installed here.

| Setting | Official section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Workspace | [Devfile](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_configuring_default_extensions) | The developer image of Dev Spaces 3.32.1, by digest | The tests pass in a new workspace. | Passed on 2026-12-29 |
| Accounts | [Accounts through the API](https://docs.gitlab.com/api/users/) | Created before the first sign-in, linked by address | `ai-developer` signs in and is a Developer of the group. | Passed on 2026-12-29 |
| Review | [Protected branches](https://docs.gitlab.com/user/project/repository/branches/protected/) | Only Maintainers push to `main`, which is the default | A direct push of `ai-developer` is refused. | Verified by the architect on 2026-12-29 |
| Pipelines from GitLab | [Pipelines as Code with GitLab](https://docs.redhat.com/en/documentation/red_hat_openshift_pipelines/1.25/integrate-op_using_pipelines_as_code_with_gitlab) | Webhook for pushes, comments and merge requests. A project token with `api` instead of a person’s. | A merge request shows its pipeline. | Passed on 2026-12-29 |
| Trusted definition | [Change source branch](https://docs.redhat.com/en/documentation/red_hat_openshift_pipelines/1.25/integrate-op_changing_source_branch_in_repository_crd) | `pipelinerun_provenance: default_branch` | A merge request that edits `.tekton/` runs the old definition. | Verified by the architect on 2026-12-29 |
| Tasks | [Tasks of Red Hat](https://docs.redhat.com/en/documentation/red_hat_openshift_pipelines/1.25/develop-op_resolver_cluster_tasks_ref) | `git-clone`, `buildah` and `git-cli`. Only the test with SonarQube is our own. | The first pipeline succeeds, although its tasks run as different users on one volume. | Passed on 2026-12-29 |
| Deployment from GitLab | [Argo CD projects](https://argo-cd.readthedocs.io/en/stable/user-guide/projects/) | One source, one destination and three kinds | A merged change runs, and a resource of another kind is refused. | Passed on 2026-12-29. The merged change runs with the digest that its pipeline wrote. The architect verified the limits of the AppProject. |
| Restart by revert | [Revert a merge](https://git-scm.com/docs/git-revert) | A normal merge request, no reset of any project | Its content equals the starting commit, the quality gate passes, and after the merge the starting version runs. | Passed on 2026-12-29 with `git revert`. The button **Revert** has not run live yet. Four minutes after the merge, `/api/inventory/stats` answered 404 and the inventory still had its three items. |
| Quality gate after the restart | [New code](https://docs.sonarsource.com/sonarqube-community-build/user-guide/about-new-code) | SonarQube still compares with the first analysis | The untested change of the first session is refused again. | Passed on 2026-12-30. The same commit in a new merge request failed with 12 new lines and none of them tested. |
| Result of `main` | None at Red Hat. The source of Pipelines as Code sets [the commit](https://github.com/tektoncd/pipelines-as-code/blob/v0.50.5/pkg/kubeinteraction/labels.go) and [the name](https://github.com/tektoncd/pipelines-as-code/blob/v0.50.5/pkg/resolve/resolve.go). | The validation finds a run by its labels `sha` and `original-prname`. Without them it stays pending. | The first deployment names the commit and passes. | Not verified live |
| One build of Kilo Code | [Recommended extensions](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/develop-proc_automating_installation_of_vscode_extensions) | An empty list in `.vscode/extensions.json` | A new workspace shows Kilo Code 7.4.8. | Not verified live with the empty list |
| Mandatory check | [Merge only after success](https://docs.gitlab.com/user/project/merge_requests/auto_merge/) | GitLab counts the external result as a pipeline | A failed quality gate blocks the merge. | Passed on 2026-12-29 |

## Limitations

- **Approval is optional.** GitLab makes sure that only a Maintainer merges, after a successful pipeline. The free edition cannot demand an approval by a second person, so a Maintainer could merge a change of their own. That somebody else reviews it is a rule of the team.
- **One merge request at a time.** SonarQube Community Build knows only one branch, so each check replaces the result of the one before.
- Every pipeline downloads its libraries again, which takes a few minutes. That avoids a shared volume between runs.
- Everyone who can reach GitLab can read the code. Keep it synthetic.
