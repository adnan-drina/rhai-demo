# Enterprise AI Platform

**Who this is for** — Enterprise architects, platform engineers, AI administrators and application developers.

## Why this matters

Your support team wants to use AI to diagnose application errors. A single line in a log can reveal a customer’s name or account number. Your privacy policy requires that this information stay in an approved environment.

Before you approve the workflow, your security team asks two questions. **Where does the model process the prompt? What gets stored after it replies?**

Red Hat OpenShift AI lets you [run private models close to your data](https://www.redhat.com/en/blog/how-red-hat-openshift-ai-simplifies-trust-and-compliance). On a multi-tenant Kubernetes platform, you control which model runs, where it runs and who can change the deployment.

## What you'll do

Explore **Demo sandbox**, then follow Qwen, an open-weight language model, from the catalog through the registry to its deployment. Compare project permissions and try a sample prompt in the Playground. If tracing is enabled, inspect what the platform records.

## Before you begin

- **Reading along?** Each step includes a screenshot or recording. You can follow the whole walkthrough without a cluster.
- **Trying it yourself?** Sign in to the OpenShift AI dashboard as `ai-admin`. You’ll use `ai-developer` in a separate browser profile in step 4. For a live reply, Qwen must be running.
- Use only the prompts and sample file in this guide. Keep credentials and customer data out of the chat. When tracing is on, MLflow stores prompts and replies on the cluster.

## Step 1 — Find the team’s projects

Your first task is to find where the team works and where the model runs. Are they in the same project?

1. On **Home**, check that you’re signed in as `ai-admin`.
2. Open **Projects**. Find **Demo sandbox**, **Model evaluation** and **Private models**.

**What you should see** — As the administrator, you can open all three projects and **Settings**. Your team works in **Demo sandbox**. The platform team compares models in **Model evaluation** and runs Qwen in **Private models**.

![Home for ai-admin shows Demo sandbox, Model evaluation and Private models, with Settings in the sidebar.](media/admin-home.jpg)

## Step 2 — Explore Demo sandbox

Open **Projects → Demo sandbox → Overview** as `ai-admin`. Where would you save a notebook? Where would a pipeline store its results?

1. Open **Cluster storage**. Look for a workbench volume. If nobody has created a workbench yet, the list may be empty.
2. Open **Connections**. Find **Demo sandbox storage**, **Demo sandbox models** and **Demo sandbox pipelines**. Leave the credentials hidden.
3. Open **Deployments**. Can you find Qwen here?

**What you should see** — The recording shows a disk for the `test-wb` workbench. The [three connections](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture) give you separate storage buckets for workbench files, models and pipeline results. The **Deployments** tab has no Qwen model. To find the running model, go to AI hub.

![The administrator opens Overview, locates the 20 GiB test-wb-storage volume in Cluster storage and finds the workbench’s S3 connection under Connections.](media/explore-sandbox.gif)

**Explore further** — In **Workbenches**, open **Create workbench**. Review the storage choices and cancel. If the project has no pipeline server, try **Pipelines → Configure pipeline server** and cancel without saving. In **Permissions**, find the **Contributor** role for `ai-developers`.

## Step 3 — Follow one model through AI hub

Which version of Qwen will process your prompt?

As `ai-admin`, open **AI hub → Models**.

1. In **Catalog**, open the model card for **Qwen3.8-27B-NVFP4** from Red Hat. Check its source and license.
2. In **Registry**, open `demo-registry`. Find `qwen3-8-27b`. Which version did the platform team register?
3. In **Deployments**, find Qwen. Which project hosts it?

**What you should see** — The catalog tells you what’s available. The registry records the version your organization chose, `2026-10-08`. The deployment runs in **Private models**.

![AI hub shows the Qwen3.8-27B-NVFP4 catalog card, qwen3-8-27b in demo-registry and the ready deployment in Private models.](media/qwen-in-ai-hub.gif)

**How can you confirm the exact version?** The registry shows a dash under **Deployments** in the recording. Compare the digest of the [registered artifact](../../gitops/platform/components/model-registry/instance/registered-models.yaml) with the [digest used by the deployment](../../gitops/platform/models/qwen3-8-27b/README.md#verify). A matching digest identifies the same model artifact.

## Step 4 — Check the project boundary

A developer needs to edit a workbench in **Demo sandbox**. Does that also give them control of the model in **Private models**?

1. As `ai-admin`, open **Projects → Private models → Deployments**.
2. Find **Qwen3.8 27B**. Check its status and GPU profile.
3. In a separate browser profile, sign in as `ai-developer`. Open **Projects** and compare the two lists.

**What you should see** — The administrator sees Qwen running on a GPU in **Private models**. As the developer, you can edit **Demo sandbox** and view **Model evaluation**. **Private models** is absent. If you can open it as a developer, stop and ask your administrator to check your access.

![Private models as ai-admin shows Qwen3.8 27B Ready on NVIDIA RTX PRO 6000, with a Kueue warning above the deployment.](media/private-models.jpg)

The Kueue warning refers to the [dashboard option](../../gitops/platform/components/openshift-ai/README.md#dashboard-features). Kueue still admitted Qwen through the `gpu` queue.

## Step 5 — Find the model endpoint

Before you type a prompt, check its destination. An endpoint is the address the Playground uses to send your prompt to a model.

Open **Gen AI studio → AI asset endpoints**. Find **Qwen3.8 27B** in the project that matches your environment.

- **Private deployment** — Return to `ai-admin`. Select **Private models** and open the **Models** tab.
- **After publication through Models-as-a-Service (MaaS)** — Stay signed in as `ai-developer`. Select **Demo sandbox** and find [Qwen under MaaS](../models-as-a-service/README.md#step-6--explore-the-approved-model).

Use only the Qwen deployment you found in step 3. If you’re unsure where an endpoint sends data, stop before entering a prompt.

**What you should see** — The screenshot shows the administrator’s private endpoint. In both cases, Qwen processes prompts on a GPU in your OpenShift cluster. That’s **data locality** in practice.

![In Private models, ai-admin finds Qwen3.8 27B ready under AI asset endpoints with Try in playground available.](media/private-endpoint.jpg)

## Step 6 — Try the model in a Playground

Start with a question that needs no customer data. Once you get an answer, what record of the exchange might remain?

Stay in the account and project you used in step 5. Everyone who can edit this project shares its [Playground](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio). The Playground database and tracing are Technology Previews.

1. If a Playground exists, select **Try in playground** for Qwen.
2. If you need a new Playground, get approval for its 5 GiB volume first.
   - Choose **Create playground** in **Demo sandbox** or **Add to playground** in **Private models**.
   - Select only Qwen for **Inference**. For the optional [trace exercise](#trace-a-playground-request) in **Private models**, select **Enable tracing**.
   - Choose **Create** and wait for the chat to open.
3. In **Settings → Model**, select **Qwen3.8 27B**. If you use MaaS, select the **Developers** subscription.
4. Start a new chat without a document. Ask Qwen this question.

   > Who is Adnan Drina?

5. Read the reply. Which claim would you check first?
6. Open **Response metrics**. How long did you wait for the first token? How long did the full answer take?

**What you should see** — In the recording, Qwen takes about 32 seconds to reply. It invents a football career and gives no sources. Your answer may differ. Running the model privately gives you control over where it processes the question. You still need to check the answer.

![The administrator asks “Who is Adnan Drina?” in the Playground. Qwen hallucinates a football career. The dashboard shows 28.76 seconds to first token and 31.53 seconds overall for this request.](media/qwen-playground.gif)

If you’re using **Private models** as `ai-admin` before publication, try the optional exercises below. Otherwise, [review what you’ve learned](#what-youve-learned).

### Trace a Playground request

Return to the support engineer’s question. What would a trace contain if someone pasted a real error log? Use the synthetic example below with tracing enabled. Keep the trace private.

1. As `ai-admin`, start a new chat. Send this synthetic prompt.

   > Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.

2. Open **View trace**. Check the request, reply and duration of each step.
3. In **Observe & monitor → Agent traces**, find the same request in the project’s MLflow experiment.

**What you should see** — The trace in MLflow includes your prompt, Qwen’s reply and timing information. Any customer details you pasted into the prompt could also appear in the trace.

### Ground the answer in a document

Can you get a more reliable answer by giving Qwen one trusted file? [Inline RAG](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag) uses the Playground. The file, search index and model stay on the cluster. Everyone who can edit the project shares the file.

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

## What you've learned

**Where did the prompt go?** The private Qwen deployment processed it on a GPU in your OpenShift cluster. With tracing enabled, MLflow also stored the prompt and reply on the cluster.

**Would you paste the original log into the Playground?** Keep customer data out of this demo. In your own environment, check who can read traces and how long your organization keeps them before approving that use.

Choosing where inference runs and who controls the deployment contributes to **AI sovereignty**. A full assessment also covers who operates the infrastructure and controls the stored data.

If you signed in, sign out of both accounts. Leave the shared Playground in place. Deleting it requires approval and removes its database and volume for everyone in the project.

## Explore further

- Red Hat’s [What is sovereign AI?](https://www.redhat.com/en/topics/ai/sovereign-ai) explains how control of data, technology and operations contributes to sovereignty.
- Learn how to [package and version models as containers](https://www.redhat.com/en/blog/using-containers-bring-software-engineering-rigor-ai-workloads).
- In the OpenShift AI 3.6 documentation, explore [catalog models](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-register_and_deploy_catalog_models), [Playground setup](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground) and [agent traces](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_and_inspect_agent_traces_2).

## Next demo

Which version of Qwen would you choose for your developers? Compare response speed and coding results in [Model evaluation and selection](../model-evaluation/README.md).
