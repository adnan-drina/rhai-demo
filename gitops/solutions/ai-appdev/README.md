# AI Development Platform

Give developers a workspace where they can use an approved coding model, run tests and submit changes for human review. This solution builds on [Enterprise AI Platform](../../platform/README.md) and uses its approved models through MaaS. It needs no other solution.

> **Status, 2026-12-28** — The stages `10-workspaces` and `20-coding` are deployed on the reference cluster and pass validation. Nobody has signed in or used Kilo Code yet. The other stages are written and not deployed.

## Stages

| Stage | Adds | State |
| --- | --- | --- |
| `10-workspaces` | [OpenShift Dev Spaces](components/openshift-dev-spaces/README.md) and [GitLab](components/gitlab/README.md), each by itself | Deployed on 2026-12-28, validation passes |
| `20-coding` | GitLab login in the [workspaces](components/openshift-dev-spaces/README.md#login-at-gitlab) and [Kilo Code](components/kilo-code/README.md) with the approved private model | Deployed on 2026-12-28, validation passes |
| `30-delivery` | [OpenShift Pipelines](components/openshift-pipelines/README.md) and [SonarQube](components/sonarqube/README.md) | Written, not deployed |
| `40-portal` | [Red Hat Developer Hub](components/developer-hub/README.md) with the projects and their pipelines | Written, not deployed |

The components of the first stage do not depend on each other. What connects them comes with the second. The sample project Coolstore has [stages of its own](../../../demos/enterprise-development/gitops/coolstore/README.md) beside the demonstration.

## Deploy

The [complete and validated Platform](../../README.md#solutions) comes first. Review the plan, then deploy, then approve each build when the deployment asks for it. [Deployment](../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan ai-appdev/workspaces
```

```bash
./deployment/deploy.sh apply ai-appdev/workspaces --approve-install-plan devspacesoperator.v3.32.1 --approve-install-plan gitlab-operator-kubernetes.v3.7.0
```

The next stage installs no Operator:

```bash
./deployment/deploy.sh apply ai-appdev/coding
```

Delivery installs OpenShift Pipelines, so it asks for one more approval:

```bash
./deployment/deploy.sh apply ai-appdev/delivery --approve-install-plan openshift-pipelines-operator-rh.v1.25.0
```

The portal has an Operator of its own:

```bash
./deployment/deploy.sh apply ai-appdev/portal --approve-install-plan rhdh-operator.v2.1.1
```

## What belongs elsewhere

Keep the sample application, example tests, measurements and presenter instructions in [Enterprise AI Development](../../../demos/enterprise-development/README.md). Deployable resources that only this scenario uses [belong there too](../../../demos/README.md#deployable-examples).

## Ready when

A developer can open a workspace, use an approved model, run tests and submit a change. The same developer cannot use a restricted model or go around MaaS. Neither is verified yet.
