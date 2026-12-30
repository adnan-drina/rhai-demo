# AI Development Platform

Give developers a workspace where they can use an approved coding model, run tests and submit changes for human review. This solution builds on [Enterprise AI Platform](../../platform/README.md) and uses its approved models through MaaS. It needs no other solution.

> **Status, 2026-12-30** — Not deployed. The environment that ran it from 2026-12-28 to 2026-12-30 no longer exists, and every date in these guides is evidence from there. All four stages passed validation. The [walkthrough](../../../demos/enterprise-development/README.md) ran once from the workspace to the running service: `ai-developer` changed Coolstore with Kilo Code, the quality gate refused the change without tests, and `ai-admin` merged it after tests were added. The owner accepted all four stages on 2026-12-29.

## Stages

| Stage | Adds |
| --- | --- |
| `10-workspaces` | [OpenShift Dev Spaces](components/openshift-dev-spaces/README.md) and [GitLab](components/gitlab/README.md), each by itself |
| `20-coding` | GitLab login in the [workspaces](components/openshift-dev-spaces/README.md#login-at-gitlab) and [Kilo Code](components/kilo-code/README.md) with the approved private model |
| `30-delivery` | [OpenShift Pipelines](components/openshift-pipelines/README.md) and [SonarQube](components/sonarqube/README.md) |
| `40-portal` | [Red Hat Developer Hub](components/developer-hub/README.md) with the projects and their pipelines |

The components of the first stage do not depend on each other. What connects them comes with the second. The sample project Coolstore has [a stage of its own](../../../demos/enterprise-development/gitops/coolstore/README.md) beside the demonstration.

## Deploy

The [complete and validated Platform](../../README.md#solutions) comes first. Review the plan, then deploy. Starting an approved revision also approves the Operator builds that it pins. [Deployment](../../../deployment/README.md#deploy) explains this, the commands and the exit codes.

```bash
./deployment/deploy.sh plan ai-appdev
```

```bash
./deployment/deploy.sh apply ai-appdev
```

One command deploys all four stages in order. Each stage starts only when everything in the one before is ready, so the result is the same as with one command for each stage. To stop earlier, name a stage, as in `ai-appdev/coding`. No step needs a GPU. Then [deploy Coolstore](../../../demos/enterprise-development/gitops/coolstore/README.md#deploy).

**Time on the previous environment** — Stage 10 took 11 minutes, continuing an interrupted run. Stage 20 took 2, stage 30 took 6 and stage 40 took 3. The single command has not run on an empty cluster yet.

## What belongs elsewhere

Keep the sample application, example tests, measurements and presenter instructions in [Enterprise AI Development](../../../demos/enterprise-development/README.md). Deployable resources that only this scenario uses [belong there too](../../../demos/README.md#deployable-examples).

## Ready when

A developer can open a workspace, use an approved model, run tests and submit a change. MaaS refuses a restricted model to the same developer. Both were shown on 2026-12-29.

This is a rule for our models and for the settings of the assistant. A workspace can [reach the internet](components/kilo-code/README.md#limitations), so it does not stop a developer who installs another tool.
