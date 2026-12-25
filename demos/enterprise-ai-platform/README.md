# Enterprise AI Platform

**Audience** — Platform engineers, AI administrators and application developers.

**Status** — Steps 1–3 are ready for the first joint walkthrough. The full tour needs the remaining [Platform capabilities](../../gitops/platform/README.md#review-status).

## Why this matters

A developer needs a project and access to a model. The team that serves the model needs to control who can use it and see what each request costs. Can both teams do their work without sharing administrator access?

## What you'll do

Start on the Red Hat OpenShift AI dashboard with two users and one empty project. Compare their permissions. Later, follow Qwen from the catalog through deployment to a governed prompt, then find the evidence behind the response.

## Before you begin

- **First login, from stage 03 on** — Core must be ready with Workbenches and AI Pipelines. Use separate browser sessions for `ai-admin` and `ai-developer`. Complete steps 1–3 together. Inspect forms and cancel without saving. Leave the sandbox empty.
- **Full tour** — Repeat once the [project tools and AI hub settings](../../gitops/platform/components/openshift-ai/README.md#dashboard-features), model and services are available. Confirm each prerequisite before using it. Use existing results where possible.
- **Data and access** — Use [synthetic order data](../README.md#start-with-the-decision) only. Send prompts through Models-as-a-Service (MaaS) to an approved on-cluster model. Keep credentials, raw traces and private addresses off screen. Do not invoke external tools.

## Step 1 — Start at Home

1. Open Red Hat OpenShift AI and sign in as `ai-admin`. Start on **Home**. Point out the signed-in user and sidebar.
2. Open **Projects**. Find **Demo sandbox**, **Private models** and **Model evaluation**.
3. In the second session, sign in as `ai-developer`. Compare **Home**, **Projects** and the available administration options.

**What you should see** — Both users reach the dashboard. The administrator sees all three demo projects. The developer can work in the sandbox and participate in evaluation. Compare with the [project access table](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture).

## Step 2 — Explore Demo sandbox

As the developer, select **Projects → Demo sandbox → Overview**. Confirm that the project identifier is `demo-sandbox`. Explain how the team shares workbenches, pipelines, deployments and storage in a project. Visit the tabs in order. For **Permissions**, change to the administrator’s session.

| Tab | During the first visit | After the Platform is delivered |
| --- | --- | --- |
| Workbenches | Open **Create workbench**. Inspect the Jupyter images, the default CPU profile and the storage choices. Cancel. | For an approved test, start a small workbench and reopen a saved notebook after restarting it. |
| Pipelines | Look for **Configure pipeline server**. Leave it unconfigured. | Select the writable `pipelines` connection, verify server readiness and find the artifact from a successful example run. |
| Deployments | Check for an empty list. | Qwen belongs in **Private models**. Expect no model in the sandbox or evaluation project. |
| Cluster storage | Look for existing claims and inspect the storage options. | Inspect the example claim `aiworkbench-storage`, its size and attachment. The default `gp3-csi` class supplies a persistent volume. |
| Connections | Inspect available types without entering credentials. | Check `my-storage` for data, `pipelines` for artifacts and `models` for a permitted S3 location or model URI, if provisioned. Verify reachability without displaying keys. |
| Permissions | The developer has no such tab, because it needs the right to manage access. As the administrator, find `ai-developers` with **Contributor** rights. | Confirm the developer cannot grant themselves administrative access. |
| Settings | Look at the option for model bias monitoring. Leave it off, because it installs a service in the project. | Verify that changes would affect the intended project. Leave Git-managed settings alone. |

**What you should see** — The developer can open both setup forms. No workspace, pipeline server, connection or volume is pre-created. Record a missing action separately from an empty list. The storage and connection names are examples.

**Why it matters** — The workbench saves files on a volume. [OpenShift Data Foundation](../../gitops/platform/components/openshift-data-foundation/README.md#architecture) provides S3 buckets through standalone Multicloud Object Gateway. A pipeline server needs a writable bucket before it can store artifacts.

## Step 3 — Check the project boundary

1. As the administrator, open **Private models** (`private-models`) and inspect **Deployments**. At first login there is no model yet.
2. Try the same project link in the developer session without sharing a session token. Verify that no private project content is accessible.
3. Open **Model evaluation** (`model-evaluation`) and compare the roles. Return to **Demo sandbox**.

**What you should see** — The developer can open the evaluation project. Private model administration remains restricted. If the developer sees private project contents, stop and report the access issue.

> **First walkthrough ends here.** Compare observations together and close both sessions. Keep storage, GPU capacity and later stages unchanged. Resume below only for the full tour.

## Step 4 — Follow Qwen through AI hub

As `ai-admin`, open **AI hub → Models**. Follow a single artifact without registering or deploying a second copy.

1. **Catalog** — Find the Red Hat Qwen3.8 27B NVFP4 entry. Inspect the model card, source and license.
2. **Registry** — After stage 06, open `demo-registry` and select `qwen3-8-27b`. Compare the version and artifact digest with the [registered image](../../gitops/platform/components/model-registry/instance/registered-models.yaml).
3. **Deployments** — After stage 08, select `private-models`. Check [Qwen's deployment](../../gitops/platform/models/qwen3-8-27b/README.md#architecture) for readiness and the link to the registered version.
4. After stage 07, inspect **Skills** and **Data** when available. Look for an authorized skill version and dataset metadata. These registries are Technology Previews. Data Connect Hub awaits documented setup.

**What you should see** — The catalog, registry and deployment identify the same artifact. A running model can still be restricted to evaluators. Show the [promotion decision](../README.md#offer-a-model) before demonstrating developer access.

## Step 5 — Try the approved model in Gen AI Studio

Continue only with OGX available, a published model and a subscription that grants the developer access. Start with an empty sandbox playground. The request consumes subscription quota.

1. As `ai-developer`, configure the project playground when authorized. Under **Gen AI Studio → AI asset endpoints**, choose **Try in playground** for Qwen. Check the model and subscription.
2. Ask the following question and keep the first answer for comparison.

   > What should our orders API return for a missing order? Cite the applicable policy if you have it.

3. Attach the synthetic [revision 2 policy](../enterprise-rag/README.md) as a knowledge source. Repeat the same question. Inspect the retrieved passage.
4. Review the prompt, parameters and generated application code. If an approved MCP server is available, show its **Registered** source without calling a tool. Leave Developer Preview agent saving and deployment off.

**What you should see** — The developer uses MaaS without receiving a private deployment URL. With the policy attached, look for HTTP 404, exactly `{"code":"ORDER_NOT_FOUND"}` and the supporting passage. A correct guess alone does not demonstrate retrieval.

## Step 6 — Compare runs in Develop & train

1. Open **Pipelines** and follow a successful run from its definition to the output artifact.
2. When Trainer and JobSet are available, inspect a **Training jobs** entry, its runtime, resources, status and logs. Leave new GPU work for an approved run.
3. Open **Experiments** and compare two MLflow runs by parameter, metric and artifact.
4. In `model-evaluation`, open **Evaluations → Evaluation gallery**. Browse Red Hat’s curated benchmarks. Inspect an enabled [EvalHub collection](../../gitops/platform/components/evalhub/instance/evalhub.yaml) such as `instruction-following-v1`. Find a capability score and a GuideLLM performance result for the same model revision.

**What you should see** — Run details connect the configuration to the measured outcome. A gallery entry describes a benchmark. Only a completed evaluation provides a result.

## Step 7 — Trace a request in Observe & monitor

1. Pick a project and time window with known activity. Inspect workload health, CPU, memory, GPU use, latency and request volume where available. Check attributed MaaS usage against the subscription.
2. Under **Agent traces**, select the project receiving MLflow traces and a GenAI experiment. Follow a synthetic request through its spans, timing, session and evaluation feedback when recorded.
3. Repeat in the developer session to check project boundaries.

**What you should see** — Activity matches the selected workload and time window. If the experiment is empty, check where the workload logged its trace. Infrastructure traces in Tempo alone do not populate MLflow agent traces.

## Step 8 — Review Settings as the administrator

1. Compare user access, environment setup, workbench images, connection types and storage classes with the developer session.
2. Inspect model serving resources. Look for **Runtime library** and review the runtimes and installation options without installing a duplicate.
3. Compare the CPU profile and queued GPU profile. Explain what a profile using dynamic resource allocation (DRA) would require. The dashboard flag provisions no devices.
4. With MaaS running, inspect **MaaS governance**. Distinguish inference scheduling priority from the priority used to select a default subscription. Leave Feature Store disabled.

**What you should see** — The administrator can inspect organizational settings. Record unavailable features separately from restricted permissions. Check [preview limits and prerequisites](../../gitops/platform/components/openshift-ai/README.md#dashboard-features) before claiming a feature works.

## Wrap-up

Can the developer use an approved model without administering its deployment? Ask the audience to identify the project permission, model revision, subscription and trace that support the answer.

Record the deployed revision, role, project and each observed result outside Git. Mark unavailable prerequisites pending and unexpected behavior failed. At first login, report only steps 1–3. Close the sessions and account for temporary artifacts before any approved cleanup.

## References

- Red Hat OpenShift AI 3.6 guides for [workbenches](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-create_a_workbench), [pipeline servers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configuring_pipeline_servers) and [connections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_project_connections).
- [Playground setup](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground), [RAG and tool requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_requirements_and_assets) and [testing a MaaS subscription](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground).
- [Inspect MLflow agent traces](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_and_inspect_agent_traces_2) and the [Platform lifecycle](../../gitops/platform/models/README.md#model-lifecycle).

## Next demo

Follow the same order-service change into [Enterprise AI Development](../enterprise-development/README.md) or choose a [standalone walkthrough](../README.md).
