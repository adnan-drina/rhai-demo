# AI Development Platform

Give developers a workspace where they can use an approved coding model, run tests and submit changes for human review. This solution builds on [Enterprise AI Platform](../../platform/README.md) and uses its approved models through MaaS. It needs no other solution.

> **Status** — Accepted by the owner on 2026-12-29, on the first cluster. All four stages passed validation there, and again on a [second, empty cluster](#evidence) on 2026-12-30 at `57f6836`. Sign-ins and the walkthrough still have to be repeated there. On the first, the [walkthrough](../../../demos/enterprise-development/README.md) ran once from the workspace to the running service: `ai-developer` changed Coolstore with Kilo Code, the quality gate refused the change without tests, and `ai-admin` merged it after tests were added.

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

**Time** — 24 minutes for all four stages on an empty cluster, on 2026-12-30 at `57f6836`. Stage 10 took 10 minutes, stage 20 took 1, and stages 30 and 40 took 6 each.

## Evidence

The guides of this solution and of Coolstore keep the results of two clusters apart:

- **First cluster, 2026-12-28 to 2026-12-30** — It no longer exists. Every dated result without a revision comes from it.
- **Second cluster, since 2026-12-30** — Its results name the revision, such as `57f6836`.

A result says what worked then. The command [`status`](../../../deployment/README.md#commands) shows what runs now.

**Walkthrough, 2026-12-29.** The owner completed all eight steps in Chrome, from Kilo Code to approval as `ai-admin`. The [screenshots and measurements](../../../demos/enterprise-development/README.md) come from that session. The first quality check let untested code through. After the [SonarQube correction](components/sonarqube/README.md#product-alignment), the check rejected the untested change. Editor panels failed in an embedded browser.

## What belongs elsewhere

Keep the sample application and its tests with [Coolstore](../../../demos/enterprise-development/gitops/coolstore/README.md). Follow the [GitOps placement rules](../../README.md#place-a-component) for components that only this demo uses.

## Ready when

A developer can open a workspace, use an approved model, run tests and submit a change. MaaS refuses a restricted model to the same developer. Both were shown on 2026-12-29, on the first cluster.

This is a rule for our models and for the settings of the assistant. A workspace can [reach the internet](components/kilo-code/README.md#limitations), so it does not stop a developer who installs another tool.
