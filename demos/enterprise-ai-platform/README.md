# Enterprise AI Platform

**Audience** — Platform engineers, AI administrators and developers.

**Status** — Walkthrough for the profile [`openshift-ai-foundation`](../../gitops/platform/ARCHITECTURE.md#deployment-stages). All steps are deployed, and the tests behind them pass. The joint visit with both users is outstanding. Steps 4–6 need a running GPU. See [what is verified](#foundation-acceptance).

## Why this matters

Our order service leaks customer details in an error message. Before offering a coding model to the team, can we prove which model is running and who can call it?

## What you'll do

Compare two users’ views of the same workspace. Follow Qwen from the catalog to a private GPU deployment and verify the access boundary before anyone publishes it.

## Before you begin

| Visit | Starting state | Steps |
| --- | --- | --- |
| **First dashboard visit** | Core, Workbenches and AI Pipelines are ready, from stage 04 on | 1–3. It accepts nothing beyond them. |
| **Foundation acceptance** | Stage 08 passes its [readiness checks](../../gitops/platform/ARCHITECTURE.md#readiness-gates) at one revision, with a running GPU | 1–6 |

- **Identities** — Open separate browser sessions for `ai-admin` and `ai-developer`.
- **First visit** — Inspect forms and cancel without saving. Do not start a GPU, create a workspace or change access during the tour.
- **Acceptance** — Show the results of the approved tests, without private details. Follow the [deployment guide](../../deployment/README.md) if anything needs recovery.
- **Data** — Use only the [fictional order example](../README.md#start-with-the-decision). Requests stay on the cluster. Keep credentials, private URLs and raw logs off screen.

## Step 1 — Compare the two home pages

1. Sign in as `ai-admin` and start at **Home**. Point out the signed-in user and the sidebar.
2. Open **Projects** and locate **Demo sandbox**, **Private models** and **Model evaluation**.
3. Switch to `ai-developer`. Compare the project list and the administrative actions.

**What you should see** — Both users reach the dashboard. The developer can open the sandbox and the evaluation project. Only the administrator finds **Private models** and the **Settings** menu. Compare with the [project access table](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture).

## Step 2 — Explore Demo sandbox

As the developer, select **Projects → Demo sandbox → Overview**. Confirm the identifier `demo-sandbox`. Visit each tab available to your role.

| Tab | What to show |
| --- | --- |
| Workbenches | Open **Create workbench**. Inspect the notebook images, the default CPU profile and the storage choices, then cancel. |
| Pipelines | Open **Configure pipeline server** and identify the required artifact storage. Cancel. |
| Deployments | The sandbox starts empty. Shared inference runs in `private-models`. |
| Cluster storage | Show where a persistent claim would appear. The default `gp3-csi` class supplies volumes. |
| Connections | Inspect the available types without entering credentials. Explain how a pipeline would use an S3 bucket from the [Multicloud Object Gateway](../../gitops/platform/components/openshift-data-foundation/README.md#architecture). |
| Permissions | The developer has no such tab, because it needs the right to manage access. Switch to the administrator and locate `ai-developers` with **Contributor** access. |
| Settings | Look at the option for model bias monitoring. Leave it off, because it installs a service in the project. |

**What you should see** — Both creation forms are available. An empty project is expected. A missing action needs investigation, so record it separately from an empty list. Opening a form proves neither workload execution nor storage access.

## Step 3 — Check the project boundary

1. As the administrator, open **Private models** (`private-models`) and check **Deployments**.
2. Try the same project in the developer session, without sharing a session.
3. As the developer, open **Model evaluation** (`model-evaluation`).

**What you should see** — The developer can participate in evaluation without seeing private project content. Expect an empty deployment list before stage 08. Stop on any unexpected access and report it.

> **The first visit ends here.** Compare observations, close both sessions and leave the sandbox empty. Repeat the same role checks at the acceptance, once Foundation is deployed.

## Step 4 — Follow one model through AI hub

As `ai-admin`, open **AI hub → Models**. Follow one artifact without registering or deploying a second copy.

1. **Catalog** — Find the Red Hat Qwen3.8 27B NVFP4 entry. Check the model card, source and license.
2. **Registry** — Open `demo-registry` and locate `qwen3-8-27b`. Compare its version and digest with the [registered artifact](../../gitops/platform/components/model-registry/instance/registered-models.yaml).
3. **Deployments** — Follow the [deployment](../../gitops/platform/models/qwen3-8-27b/README.md#architecture) in `private-models` back to its registry version. Use the deployment evidence for identifiers that the page omits.

**What you should see** — The running model matches the selected artifact and its registry version. Stop if the version cannot be traced.

## Step 5 — Show what supports inference

1. **Capacity** — In **Settings**, inspect the serving runtimes and compare the CPU and GPU hardware profiles. Under **Observe & monitor**, show the running workload and its GPU use during the approved test.
2. **Storage** — Show the result of the storage test: write, read back and the refusal of a request without credentials.
3. **Tracking** — Show the result of the MLflow test, which stored and returned a metric and an artifact. Both tests remove what they created, so expect no run of theirs under **Experiments**.
4. **Evaluation** — In `model-evaluation`, open **Evaluations → Evaluation gallery**. Identify a benchmark from an enabled [EvalHub collection](../../gitops/platform/components/evalhub/README.md#architecture) and explain what it measures.

**What you should see** — Evidence connects real capacity, working storage and experiment tracking to this deployment. A gallery listing shows that evaluation is possible. This model is qualified later, in [Models-as-a-Service](../models-as-a-service/README.md#step-3--explain-the-promotion-decision).

## Step 6 — Prove private inference works

Show the results for the same model on the [internal gateway](../../gitops/platform/ARCHITECTURE.md#private-model-serving).

1. **Answers** — Show the success of the administrator. Then show the automated check: its answer with token usage, the streamed answer, the tool call and the approved GPU worker.
2. **Refusals** — Show a missing token, an invalid token and the developer.
3. Distinguish actual users from the service accounts of the tests.

**What you should see** — The administrator and the authorized check can call Qwen. The developer cannot. If an identity was never tested, record it as pending. If a forbidden request succeeds, [pause the GPU](../../deployment/README.md#pause-and-resume-the-gpu) and stop before Models-as-a-Service.

## Foundation acceptance

This walkthrough explains the result and complements the tests. The [readiness gates](../../gitops/platform/ARCHITECTURE.md#readiness-gates) and [mandatory functional tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages) decide.

**Reuse valid evidence.** A presentation alone never requires repeating a functional test. Under [ADR 0018](../../docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md), a recorded result stays valid while its relevant inputs stay the same. Note its date and revision when you show it. Run the validation or a test again only when a relevant input changed or evidence is missing:

```bash
./deployment/deploy.sh validate openshift-ai-foundation
```

```bash
./deployment/deploy.sh test openshift-ai-foundation
```

| Step | What it confirms | Evidence on 2026-12-25 |
| --- | --- | --- |
| 1–3 | Roles, projects and available tools | **Partly verified** — The [permission checks](../../gitops/platform/cluster-configs/users-and-projects/README.md) pass, the owner signed in as both users, and Workbenches and AI Pipelines are ready. The joint visit is outstanding. |
| 4 | One traceable artifact | **Verified** — The running model, its registry version and Git name the same digest |
| 5 | Storage | **Verified** — `platform-object-storage` passed its functional test |
| 5 | Capacity and tracking | **Verified** — `platform-nvidia-gpu-operator`, `platform-observability` and `platform-mlflow` passed their functional tests |
| 5 | Evaluation | **Ready** — EvalHub runs and offers its collections. No benchmark has run. |
| 6 | Private inference and refused callers | **Partly verified** — `platform-model-qwen3-8-27b` passed its functional test. It uses service accounts, so the requests of the two actual users [need their own evidence](../../BACKLOG.md#component-deployment). |

Foundation is accepted when all 17 components pass at one revision with a running GPU. The same acceptance on a [fresh environment](../../BACKLOG.md#rhdp-validation) will show that it can be reproduced.

## Explore more

These scenes are optional and no part of the acceptance. Show one only when its service is available.

- **Workbench** — Start a small workbench on a volume and reopen a saved notebook after restarting it.
- **Pipelines** — With a pipeline server and a writable bucket, follow a successful run from its definition to the output artifact.
- **Training jobs** — When Trainer and JobSet are available, inspect an entry with its runtime, resources, status and logs. Leave new GPU work for an approved run.
- **Skills and Data** — Look for an authorized skill version and dataset metadata. These registries are Technology Previews. Data Connect Hub awaits documented setup.
- **Agent traces** — Under **Observe & monitor**, select a project with a GenAI experiment in MLflow. Follow a synthetic request through its spans, timing and feedback. Infrastructure traces in Tempo alone do not appear there.
- **Administrator settings** — Compare workbench images, connection types and storage classes with the developer session. Explain what a hardware profile with dynamic resource allocation (DRA) would require. Its dashboard flag provisions no devices. Check the [preview limits](../../gitops/platform/components/openshift-ai/README.md#dashboard-features) first.

## Wrap-up

Return to the question. Ask the audience to identify the model digest, the workload and the evidence that protects it. After the first visit, report only steps 1–3.

Record the revision, roles and observed results outside Git. Keep gaps in the evidence apart from dashboard observations. Mark an unavailable prerequisite as pending and unexpected behavior as failed. Close both sessions. Leave the model private.

## References

- [Platform stages and required tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages) and the [Qwen deployment](../../gitops/platform/models/qwen3-8-27b/README.md)
- Red Hat OpenShift AI 3.6 [workbenches](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-create_a_workbench), [pipeline servers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configuring_pipeline_servers), [connections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_project_connections) and [agent traces](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_and_inspect_agent_traces_2)
- Red Hat OpenShift AI 3.6 [distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) and [its authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configure_llminferenceservice_authentication)

## Next demo

[Models-as-a-Service](../models-as-a-service/README.md) follows the same deployment through qualification and controlled developer access.
