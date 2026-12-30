# OpenShift Pipelines

Runs the tests and builds of a project as soon as somebody changes its code. The pipelines are files in the repository of the project.

> **Status, 2026-12-29** — Deployed on the reference cluster, and validation passes. In Coolstore, a merge request, pushes and a comment each started a pipeline. The pages in the web console are not checked yet.

## Architecture

[operator/](operator/) installs the Operator. It creates everything else itself, so Git holds no configuration of the product:

- **Pipelines as Code** receives events from GitLab at a public address and starts the pipelines that a repository describes in `.tekton/`.
- **Ready-made tasks** of Red Hat, for example to clone a repository or to build an image, are in the project `openshift-pipelines`.
- **Every project** gets the ServiceAccount `pipeline`, which may change that project and push images to it.

A project connects itself to GitLab. [Coolstore](../../../../../demos/enterprise-development/gitops/coolstore/README.md#from-a-merge-request-to-the-running-application) shows how. A [deployment step](../../../../../deployment/lib/ai-appdev/sonarqube.sh) turns on the pages of the web console, because that list belongs to OpenShift and several Operators share it.

## Dependencies

No other component. A project needs a volume from the default storage class for each run.

## Deploy

[Deploy the stage](../../README.md#deploy) `30-delivery`. It installs `openshift-pipelines-operator-rh.v1.25.0`.

## Verify

```bash
./deployment/deploy.sh validate ai-appdev/delivery
```

The [validation of the stage](../../../../../deployment/README.md#validate) shows only the first. The second needs one more command, and a person checks the third.

- **Installed** — OLM reports the pinned build of the Operator as installed, and the console pages are turned on.
- **Reconciled** — The Operator creates the resource `TektonConfig` itself, so neither Argo CD nor the validation sees it. After an installation it can still be working while the validation passes. It has finished when this shows `True`:

  ```bash
  oc get tektonconfig config -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}'
  ```

- **Accepted** — A pipeline of [Coolstore](../../../../../demos/enterprise-development/gitops/coolstore/README.md#verify) succeeds and appears under **Pipelines** in the web console, in the project `coolstore-build`.

## Operations

- **Old runs** — The Operator removes them once a day and keeps 100 of each pipeline. Coolstore keeps only its last five.
- **No pipeline starts** — In GitLab, **Settings > Webhooks** shows every request and its answer. Then inspect the logs of `pipelines-as-code-controller` in `openshift-pipelines`.
- **Upgrade** — Follow the [lifecycle review](../../../../../CONTRIBUTING.md#platform-lifecycle). The channel holds only fixes of 1.25, and each build needs an approval.

## Recovery and removal

Pipelines are in Git. A lost run is started again. Removing the Operator affects every project with pipelines and needs owner approval.

## Product alignment

**Red Hat OpenShift Pipelines 1.25** · Documentation reviewed 2026-12-28

**Target** — Version 1.25.0 from the channel `pipelines-1.25`, approved by the owner on 2026-12-28. Red Hat’s [life cycle data](https://access.redhat.com/support/policy/updates/openshift_operators) lists 1.25 for OpenShift 5.0 with full support until 2027-04-30.

| Setting | Official section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Installation | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_pipelines/1.25/whats_new-review_the_latest_changes__1_25_) | Defaults of the Operator, no `TektonConfig` in Git | The Operator succeeds, and `TektonConfig` is ready. | Passed on 2026-12-29 |
| Events from GitLab | [Pipelines as Code with GitLab](https://docs.redhat.com/en/documentation/red_hat_openshift_pipelines/1.25/integrate-op_using_pipelines_as_code_with_gitlab) | A webhook and a `Repository` for each project | A merge request starts a pipeline. | Passed on 2026-12-29 |
| Console pages | [Console plugin](https://docs.redhat.com/en/documentation/red_hat_openshift_pipelines/1.25/develop-op_console_statistics) | `pipelines-console-plugin` | The console shows a run and its logs. | Partly passed on 2026-12-30. The console shows the runs, their tasks and the refused change. Their logs were already [lost](#limitations), so look at the log of the next run. |

## Limitations

- The ServiceAccount `pipeline` can read the Secrets of its project. A task that runs code under review must not get its token.
- 1.25 also installs Builds for OpenShift. We do not use it.
- **Logs end with a restart of the cluster.** Runs and their results stay, but on 2026-12-30 no log from before the restart could be read, neither in the console nor with `oc logs`. Keeping logs needs [OpenShift Logging with LokiStack](https://docs.redhat.com/en/documentation/red_hat_openshift_pipelines/1.25/observe-op_results_log_forward), which this demonstration does not need.
- Nobody signs the images. That belongs to a later capability.
