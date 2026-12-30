# Enterprise AI Platform

**Who this is for** — Enterprise architects, platform engineers, AI administrators and application developers.

## Why this matters

Your support team wants to use AI to diagnose application errors. A single line in a log can reveal a customer’s name or account number. Your privacy policy requires that this information stay in an approved environment.

Before you approve the workflow, your security team asks two questions. **Where does the model process the prompt? What gets stored after it replies?**

Red Hat OpenShift AI lets you [run private models close to your data](https://www.redhat.com/en/blog/how-red-hat-openshift-ai-simplifies-trust-and-compliance). On a multi-tenant Kubernetes platform, you control which model runs, where it runs and who can change the deployment.

## What you'll do

Explore **Demo sandbox**, then follow Qwen, an open-weight language model, from the catalog through the registry to its deployment. Try a sample prompt in the Playground. If tracing is enabled, inspect what the platform records.

## How it works

The model runs on your cluster. If you enable tracing, the trace stays there too. You can check the model version and see what the trace contains.

| Component | What it does for you |
| --- | --- |
| OpenShift AI Model Catalog and [Model Registry](../../gitops/platform/components/model-registry/README.md) | The catalog helps you find a model. The registry identifies the version your team deployed. |
| [Gen AI Studio](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio) | Its Playground sends your prompt to the model endpoint you select. |
| [KServe, llm-d and vLLM](../../gitops/platform/models/qwen3-8-27b/README.md) | KServe manages the deployment. The llm-d scheduler sends your request to vLLM, which runs Qwen on the cluster. |
| [MLflow](../../gitops/platform/components/mlflow/README.md) | With tracing on, MLflow stores your prompt and the reply so you can review the exchange. |

## Before you begin

- **Reading along?** Each step includes a screenshot or recording. You can follow the whole walkthrough without a cluster.
- **Trying it yourself?** Sign in to the OpenShift AI dashboard as `ai-admin`. For a live reply, Qwen must be running.
- Use only the prompts and sample file in this guide. Keep credentials and customer data out of the chat. When tracing is on, MLflow stores prompts and replies on the cluster.

## Step 1 — Get to know the OpenShift AI dashboard

Start on **Home**. The menu on the left takes you to your projects, models and settings.

1. Check that you’re signed in as `ai-admin`. This is your **user account** for the first part of the walkthrough.
2. Open **Projects**. A **project** is a workspace where a team can keep its workbenches, pipelines and models together.

Several teams can share one OpenShift cluster. This is called **multi-tenancy**. Your **role** in each project determines what you can see and change. Access to one project does not automatically give you access to another.

**What you should see** — As `ai-admin`, you can open **Settings** and all three demo projects. Your team works in **Demo sandbox**. The platform team compares models in **Model evaluation** and runs Qwen in **Private models**.

![Home for ai-admin shows Demo sandbox, Model evaluation and Private models, with Settings in the sidebar.](media/admin-home.jpg)

## Step 2 — Explore Demo sandbox

As `ai-admin`, open **Projects → Demo sandbox → Overview**. A project brings your team’s work together, from the first notebook to a running model.

**Overview** shows what your team has already set up and what you can create next. In a new project, some tabs may be empty.

| Project tab | What you can do |
| --- | --- |
| **Workbenches** | Open a development environment to write code and run notebooks. |
| **Pipelines** | Automate a sequence of tasks, such as preparing data and training a model. |
| **Deployments** | See which models run in this project and check their status. |
| **Cluster storage** | Find the disk that keeps your files when you stop a workbench. |
| **Connections** | Connect a workbench or pipeline to stored data and models. |
| **Roles** and **Permissions** | See what each role allows and who has it. |
| **Settings** | Review settings that apply to this project. |

Open **Cluster storage**, then **Connections**. Where would you save a notebook? Where would a pipeline store its results? Leave credentials hidden.

**What you should see** — The recording shows a disk for the `test-wb` workbench. **Demo sandbox** also has [three storage connections](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture) for files, models and pipeline results.

![The administrator opens Overview, locates the 20 GiB test-wb-storage volume in Cluster storage and finds the workbench’s S3 connection under Connections.](media/explore-sandbox.gif)

Now open **Deployments**. Qwen runs in another project. Where can you find it?

## Step 3 — Discover Qwen and check its version

Leave **Demo sandbox** and open **AI hub → Models**. Which version of Qwen did your team choose?

**Catalog** — The [Model Catalog](https://www.redhat.com/en/blog/what-metal-agents-navigating-architecture-enterprise-ai) helps you compare available models. Open Red Hat’s model card for **Qwen3.8-27B-NVFP4**. Check what the model can do, who provides it and which license applies.

Qwen is a family of open-weight language models. You can [run a coding assistant locally](https://developers.redhat.com/articles/2026/09/09/use-local-and-open-source-code-assistant) and keep source code on your own infrastructure. This compressed version fits on one GPU in our cluster.

**Registry** — The [Model Registry](../../gitops/platform/components/model-registry/README.md) records each version and where its files are stored. This helps you find the version your team tested even after a newer one appears.

Open `demo-registry` and find `qwen3-8-27b`.

**What you should see** — The registered version is `2026-10-08`. The recording ends with its deployment in **Private models**.

![AI hub shows the Qwen3.8-27B-NVFP4 catalog card, qwen3-8-27b in demo-registry and the ready deployment in Private models.](media/qwen-in-ai-hub.gif)

## Step 4 — Explore the running model

Open **Projects → Private models → Deployments** as `ai-admin`. Find **Qwen3.8 27B**. Your project role determines whether you can manage this deployment.

| Deployment detail | What it tells you |
| --- | --- |
| **Status** | Is Qwen ready to answer requests? |
| **Deployment resource** | How does OpenShift AI serve the model? |
| **Hardware profile** | Which resources does Qwen need? |
| **Inference endpoints** | How can applications reach Qwen? |

**How does Qwen answer a prompt?** [vLLM](https://www.redhat.com/en/topics/ai/what-is-vllm) runs Qwen on the GPU and generates the reply. [llm-d](https://developers.redhat.com/articles/2026/04/21/kserve-llm-d-optimized-gen-ai-inference) routes requests to a model server and can spread the work across several servers.

**How does Qwen get a GPU?** The [hardware profile](../../gitops/platform/cluster-configs/hardware-profiles/README.md) specifies one NVIDIA GPU. [Kueue](../../gitops/platform/cluster-configs/gpu-quotas/README.md) checks the project’s quota. OpenShift places Qwen on a worker node with a matching GPU.

**What you should see** — Qwen is **Ready** and uses **Distributed inference with llm-d** and the **NVIDIA RTX PRO 6000** hardware profile.

![Private models as ai-admin shows Qwen3.8 27B Ready on NVIDIA RTX PRO 6000, with a Kueue warning above the deployment.](media/private-models.jpg)

The warning in the screenshot refers to the [Kueue dashboard option](../../gitops/platform/components/openshift-ai/README.md#dashboard-features). Kueue still admitted Qwen through the `gpu` queue.

**Is this the registered version?** The recording shows a dash under **Deployments** in the registry. The [platform team confirmed](../../gitops/platform/README.md#foundation-results) that the running model matches version `2026-10-08`. You can compare the `sha256` fingerprints in the [registry entry](../../gitops/platform/components/model-registry/instance/registered-models.yaml) and the [deployment](../../gitops/platform/models/qwen3-8-27b/instance/model.yaml).

## Step 5 — Find the model endpoint

In Gen AI Studio, the **AI asset endpoints** page lists the models available to your project. The Playground sends your prompt to the address of the model you select. Which project hosts that model?

Choose the account and project that match your environment.

- **Private deployment** — Stay signed in as `ai-admin`. Open **Gen AI studio → AI asset endpoints**, select **Private models** and open the **Models** tab.
- **After publication through Models-as-a-Service (MaaS)** — Sign in as `ai-developer` in a separate browser profile. Open **Gen AI studio → AI asset endpoints**, select **Demo sandbox** and find [Qwen under MaaS](../models-as-a-service/README.md#step-6--explore-the-approved-model).

Use only the Qwen deployment you found in step 4. If you’re unsure where an endpoint sends data, stop before entering a prompt.

**What you should see** — The screenshot shows the administrator’s private endpoint. In both cases, Qwen processes prompts on a GPU in your OpenShift cluster. That’s **data locality** in practice.

![In Private models, ai-admin finds Qwen3.8 27B ready under AI asset endpoints with Try in playground available.](media/private-endpoint.jpg)

## Step 6 — Try the model in a Playground

The [Playground in Gen AI Studio](https://www.redhat.com/en/blog/ai-agents-are-reshaping-enterprise-applications-red-hat-ai-evolving-them) lets you try prompts, add documents and explore how a model uses tools before you build an application.

Stay in the project you used in step 5. Everyone who can edit the project shares one Playground. If it already exists, select **Try in playground** for Qwen and [start a chat](#start-a-chat-with-qwen).

### Create a Playground

Get approval for the 5 GiB storage volume before you start. The Playground database and tracing are Technology Previews.

1. In **AI asset endpoints**, choose **Add to playground** for Qwen in **Private models**. In **Demo sandbox**, choose **Create playground** instead.
2. Select only **Qwen3.8 27B** for **Inference**.
3. In **Private models**, select **Enable tracing** if you want to [inspect a request](#trace-a-playground-request) later. MLflow will store your prompts and replies.
4. Choose **Create** and wait for the chat to open.

**What happens behind the scenes?** OpenShift AI starts a [Playground server](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio) in your project and creates a PostgreSQL database for document search. The server sends your prompts to the existing Qwen deployment. It needs no additional GPU.

### Start a chat with Qwen

1. In **Settings → Model**, select **Qwen3.8 27B**. If you use MaaS, select the **Developers** subscription.
2. Start a new chat without a document. Ask Qwen this question.

   > Who is Adnan Drina?

3. Read the reply. Which claim would you check first?
4. Open **Response metrics**. How long did you wait for the first token? How long did the full answer take?

**What you should see** — In the recording, Qwen takes about 32 seconds to reply. It invents a football career and gives no sources. Your answer may differ. Running the model privately gives you control over where it processes the question. You still need to check the answer.

![The administrator asks “Who is Adnan Drina?” in the Playground. Qwen hallucinates a football career. The dashboard shows 28.76 seconds to first token and 31.53 seconds overall for this request.](media/qwen-playground.gif)

If you’re using **Private models** as `ai-admin` before publication, try the optional exercises below. Otherwise, [review what you’ve learned](#what-youve-learned).

### Trace a Playground request

If tracing was on when you asked “Who is Adnan Drina?”, you can follow that request from the chat to the project’s records.

1. Next to Qwen’s reply, select **View trace**. In the side panel, compare the recorded prompt and reply with your chat. How long did each step take?
2. Open **Observe & monitor → Agent traces** in **Private models**. Find the same request in the `Gen AI studio Playground` experiment. Use the time and prompt to identify it.

**How does the trace get there?** [OpenTelemetry](https://developers.redhat.com/articles/2026/04/06/distributed-tracing-agentic-workflows-opentelemetry) records the steps in your request. The [Playground’s collector](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio) sends those records to [MLflow](../../gitops/platform/components/mlflow/README.md), where you can review the exchange later.

**What you should see** — The trace includes your question, Qwen’s reply and the time each step took. Keep it private. Anyone who can read the trace can also read the exchange.

### Ground the answer in a document

Can you get a more reliable answer by giving Qwen one trusted file? With [retrieval-augmented generation (RAG)](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag), the Playground finds relevant passages in the file and sends them to Qwen with your question.

The file, search index and model stay on the cluster. Everyone who can edit the project shares the file.

1. Read the [prepared PDF](data/about-adnan-drina.pdf). Its owner supplied this one-page CV for the demo. Use personal documents only with the person’s approval.
2. Start a new chat. Open **RAG** in the settings. Red Hat’s guide calls it **Knowledge**.
3. Choose **Upload files**. Upload the PDF with the suggested settings. Wait for **Source uploaded**.
4. On **Prompt**, set this instruction.

   > Always search the uploaded documents before you answer. Use only what they say. If they do not answer the question, say so.

5. Ask the same question again.

   > Who is Adnan Drina?

6. Ask for one fact in the CV and one detail it omits.

   > Where did Adnan Drina study?

   > When did Adnan Drina join Red Hat?

7. Open the search results under each answer. Compare the passages with the PDF.

**What to look for** — Does Qwen cite the role at Red Hat and the University of Sarajevo? Does it say the file omits the joining date? Check each claim against the passages. Even with a source, Qwen can invent details.

**Clean up** — Remove only the file you added under **Uploaded files**. Restore the previous prompt settings. [Enterprise RAG](../enterprise-rag/README.md) explores how to limit access to different sources.

**When you finish** — Sign out of each account you used. Leave the shared Playground in place. Deleting it requires approval and removes its database and volume for everyone in the project.

## What you've learned

You followed Qwen from the catalog to a private deployment on OpenShift AI. Your organization controls which model version runs, where it runs and who can manage it. That control supports **AI sovereignty**.

Qwen processes your prompts on the cluster. With tracing enabled, MLflow also stores your prompts and replies there. Before using sensitive data, check who can read the traces and how long they’re kept.

Even a private model can get facts wrong. Qwen invented a football career in the recording. Check important claims against a trusted source.

## Explore further

- Red Hat’s [What is sovereign AI?](https://www.redhat.com/en/topics/ai/sovereign-ai) explains how control of data, technology and operations contributes to sovereignty.
- Learn how to [package and version models as containers](https://www.redhat.com/en/blog/using-containers-bring-software-engineering-rigor-ai-workloads).
- In the OpenShift AI 3.6 documentation, explore [catalog models](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-register_and_deploy_catalog_models), [Playground setup](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground) and [agent traces](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_and_inspect_agent_traces_2).

## Next demo

Which version of Qwen would you choose for your developers? Compare response speed and coding results in [Model evaluation and selection](../model-evaluation/README.md).
