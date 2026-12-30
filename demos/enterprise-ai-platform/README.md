# Enterprise AI Platform

**Audience** — Platform engineers, AI administrators and developers.

## Why this matters

One team has a language model running on a GPU. Now three more teams want to use it. The platform team needs to keep GPU costs under control and protect each team’s data.

**Can teams share one model and keep sensitive prompts inside the organization’s environment?**

Red Hat OpenShift AI brings model serving, storage and access control together on a multi-tenant Kubernetes platform. Teams work in separate projects. The platform team secures **private models** by controlling who can manage a deployment and who can send it requests.

For this demo, Qwen processes prompts on a GPU in our OpenShift cluster. That’s **data locality** in practice. Choosing where inference runs, which model to deploy and who gets access are three decisions that contribute to **AI sovereignty**.

## What you'll do

Explore **Demo sandbox**, then follow Qwen, an open-weight large language model, from the catalog through the registry to **Private models**. Try the deployed model in the Playground.

## Before you begin

- Open [separate private sessions](../README.md#visuals-and-live-evidence) for `ai-admin` and `ai-developer`. Start as `ai-admin` in dark mode.
- Check that [Qwen is ready](../../gitops/platform/models/qwen3-8-27b/README.md#verify). If the GPU is paused, use the recordings.
- Use only approved prompts. Never enter customer data. Keep credentials, private addresses and raw traces off screen. When tracing is on, MLflow stores prompts and replies on the cluster.

## Step 1 — Find the team’s projects

Where would you try a new idea? Where would you run a model that several teams could use?

1. On **Home**, point out the signed-in user (`ai-admin`) and the sidebar.
2. Open **Projects**. Find **Demo sandbox**, **Private models** and **Model evaluation**.

**What you should see** — The administrator can open all three projects and **Settings**. The team experiments in **Demo sandbox**. The platform team hosts models in **Private models** and evaluates them in **Model evaluation**.

![Home for ai-admin shows Demo sandbox, Model evaluation and Private models, with Settings in the sidebar.](media/admin-home.jpg)

## Step 2 — Explore Demo sandbox

As `ai-admin`, open **Projects → Demo sandbox → Overview**. Where would you save a notebook? Where would a pipeline save its results?

1. Open **Cluster storage**. Look for a workbench volume. If nobody has created a workbench, the list may be empty.
2. Open **Connections**. Find **Demo sandbox storage** for workbench files, **Demo sandbox models** for model files and **Demo sandbox pipelines** for pipeline artifacts. Keep credentials hidden.
3. Open **Deployments**. Look for Qwen. Does the team run its own copy?

**What you should see** — The recording shows the disk for `test-wb` and a separate connection to object storage. A fresh project has no workbench or disk yet. Each of the [three connections](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture) uses a separate bucket. The team has no Qwen deployment here.

<details>
<summary>Explore Demo sandbox and distinguish the workbench volume from object storage · 12 seconds</summary>

![The administrator opens Overview, locates the 20 GiB test-wb-storage volume in Cluster storage and finds the workbench’s S3 connection under Connections.](media/explore-sandbox.gif)

</details>

<details>
<summary>Optional · Where would the team start a workbench or a pipeline?</summary>

In **Workbenches**, open **Create workbench**. Show the notebook images, CPU profile and storage choices. Cancel without saving.

In **Pipelines**, show the existing server or open **Configure pipeline server**. Point out **Demo sandbox pipelines** and cancel without saving.

In **Permissions**, find the **Contributor** role for `ai-developers`. Open **Settings** to show where administrators manage the project. Leave the settings unchanged.

</details>

## Step 3 — Follow one model through AI hub

The team wants to use Qwen. Which version did the platform team choose?

As `ai-admin`, open **AI hub → Models**.

1. In **Catalog**, find **Qwen3.8-27B-NVFP4** from Red Hat. Open the model card and review its source and license.
2. Point out [**Register model**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-register_and_deploy_catalog_models). The platform team has already [registered this model](../../gitops/platform/components/model-registry/README.md), so leave the entry unchanged.
3. In **Registry**, open `demo-registry`. Find `qwen3-8-27b` and its registered version.
4. In **Deployments**, find Qwen. Which project hosts it?

**What you should see** — The catalog describes the available model. The registry records the version the team chose, `2026-10-08`. The deployment runs in **Private models**.

<details>
<summary>Follow Qwen from Catalog to Registry to Deployments · 12 seconds</summary>

![AI hub shows the Qwen3.8-27B-NVFP4 catalog card, qwen3-8-27b in demo-registry and the ready deployment in Private models.](media/qwen-in-ai-hub.gif)

</details>

<details>
<summary>How can you confirm the exact model version?</summary>

The registry showed a dash under **Deployments** in the recording. Compare the [registered artifact](../../gitops/platform/components/model-registry/instance/registered-models.yaml) with the [deployment’s artifact digest](../../gitops/platform/models/qwen3-8-27b/README.md#verify) before claiming an exact match. A matching name alone is insufficient.

</details>

## Step 4 — Check the project boundary

Can developers use a model without being able to change its deployment?

1. As `ai-admin`, open **Projects → Private models → Deployments**.
2. Find **Qwen3.8 27B**. Show its status and GPU profile.
3. Switch to `ai-developer`. Open **Projects** and compare the list with the administrator’s view. Stop if the developer can open **Private models**.

**What you should see** — The administrator sees Qwen running on the GPU. The developer can open **Demo sandbox**, but **Private models** is absent. Project permissions control who can manage the deployment. The next step shows how the developer can still use the model after publication.

![Private models as ai-admin shows Qwen3.8 27B Ready on NVIDIA RTX PRO 6000, with a Kueue warning above the deployment.](media/private-models.jpg)

<details>
<summary>Why does the dashboard say Kueue is disabled?</summary>

The [Developer Preview dashboard option](../../gitops/platform/components/openshift-ai/README.md#dashboard-features) is off. Kueue still controls workload admission. In the recorded deployment, it admitted Qwen through the `gpu` queue.

</details>

## Step 5 — Find the model endpoint

An endpoint lets an application or a Playground send a request to the running model. Which endpoint can this user see?

Select the user and project below. Then open **Gen AI studio → AI asset endpoints**.

| When | User and project | What to show |
| --- | --- | --- |
| Qwen is published through Models-as-a-Service (MaaS) | Stay as `ai-developer` in **Demo sandbox** | Find Qwen among the models available through MaaS. |
| Qwen is still private to the platform team | Switch back to `ai-admin` in **Private models** | Find Qwen on the **Models** tab, as shown below. |

**What you should see** — Qwen is available through the selected endpoint. The screenshot shows the administrator’s view before publication. After publication, the developer uses the same deployment through a subscription.

![In Private models, ai-admin finds Qwen3.8 27B ready under AI asset endpoints with Try in playground available.](media/private-endpoint.jpg)

## Step 6 — Try the model in a Playground

Can we trust an answer just because we control where the model runs?

1. Find Qwen and choose **Try in playground** if a Playground already exists.
2. If you need a [shared Playground](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio), get storage approval for its 5 GiB volume first. Everyone who can edit the project shares it. Its database and tracing are Technology Previews.
   - Choose **Create playground** in **Demo sandbox** or **Add to playground** in **Private models**.
   - Select only Qwen for **Inference**. For the optional [trace exercise](#trace-a-playground-request), select **Enable tracing**.
   - Choose **Create** and wait for the chat to open.
3. In **Settings → Model**, select **Qwen3.8 27B**. If you are using MaaS, select **Developers** as the subscription. [Check the developer settings](../models-as-a-service/README.md#step-6--explore-the-approved-model) if needed.
4. Start a new chat without a document. Ask the following question.

   > Who is Adnan Drina?

5. Give the audience a moment to read the reply. Ask, “Which claim would you check first?”
6. Open **Response metrics**. Point out how long Qwen took to reply.

**What you should see** — Qwen replies and the dashboard shows the response time. In the recording, `ai-admin` used the private Playground before publication. Qwen invented a football career and gave no sources. A live answer can differ.

<details>
<summary>See Qwen’s ungrounded answer and inspect Response metrics · 22 seconds</summary>

![The administrator asks “Who is Adnan Drina?” in the Playground. Qwen hallucinates a football career. The dashboard shows 28.76 seconds to first token and 31.53 seconds overall for this request.](media/qwen-playground.gif)

</details>

**Ask the team** — We can measure how quickly Qwen answered. What would help us check whether it was right?

A reply confirms access for the signed-in user. [Wrap up](#wrap-up) here. If you are showing the private Playground before publication, you can also explore the two questions below.

### Trace a Playground request

<details>
<summary>Where did the prompt and reply go? (Technology Preview)</summary>

Check that tracing is on in the private Playground. Inspect the trace privately. Keep raw prompts and replies off the shared screen.

1. As `ai-admin`, start a new chat. Send this synthetic prompt.

   > Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.

2. Open **View trace**. Check the request, reply and duration of each step.
3. In **Observe & monitor → Agent traces**, find the same request in the project’s MLflow experiment.

**What to check** — Match the trace to the request in MLflow. The timing in **Response metrics** alone cannot confirm that MLflow received a trace.

</details>

### Ground the answer in a document

<details>
<summary>Optional · Compare the reply with a trusted source (awaiting live verification)</summary>

What changes if we give Qwen one trusted file? [Inline RAG](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag) uses the Playground. The file, search index and model stay on the cluster. Use the private Playground before publication, with Qwen running. Everyone who can edit the project shares this file.

1. Show the [prepared PDF](data/about-adnan-drina.pdf). Its owner supplied this one-page CV for the demo. Use personal documents only with the person’s approval.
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

**What to check** — Does Qwen cite the role at Red Hat and the University of Sarajevo? Does it say the file omits the joining date? Call out any invented detail or answer without a search. Retrieval gives the model evidence. The model can still ignore it.

**Clean up** — Remove the file under **Uploaded files** and clear the instruction before the next session. [Enterprise RAG](../enterprise-rag/README.md) explores how to limit access to different sources.

</details>

## Wrap-up

**How many deployments of Qwen did the teams need?** One. The platform team chose a version, registered it and deployed it in **Private models**. The project that uses Qwen does not need its own GPU deployment.

Before publication, the [private gateway](#fresh-environment) accepted the administrator’s request and refused the developer’s. After publication, the developer can use Qwen through MaaS while the platform team retains control of the deployment.

We saw where Qwen ran and who could use it. Those are two parts of AI sovereignty. A full assessment would also examine who controls the infrastructure and where the data is retained.

And the football career in the recording? Even a private model can give a confident answer that’s wrong.

Close the sessions you opened. Leave shared Playgrounds and routing in place. Deleting a Playground removes its database and volume for everyone in the project and requires owner approval.

## Foundation acceptance

Keep these checks outside the presentation. [Continue to the next demo](#next-demo) if you are presenting. Review the [readiness gates](../../gitops/platform/ARCHITECTURE.md#readiness-gates) and [five mandatory tests](../../gitops/platform/ARCHITECTURE.md#acceptance). The owner decides whether to accept the profile.

### Acceptance session

<details>
<summary>Check the deployment and both users before acceptance</summary>

Reuse [valid evidence](../../docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md) for the same environment and unchanged inputs. For a readiness check, use `./deployment/deploy.sh validate openshift-ai-foundation`. If a functional test needs to run again, `./deployment/deploy.sh test openshift-ai-foundation` also checks readiness.

**Check [which gateway serves Qwen](../../deployment/README.md#what-happens-on-the-way) first.** Automated tests use service accounts. They cannot establish what a person saw or did.

- **Before publication**, use the private Playground and perform the direct checks in item 4.
- **After publication**, follow the [MaaS acceptance checks](../models-as-a-service/README.md#profile-acceptance) for current access. If this environment has no evidence for a private check, mark it pending for owner review. Never restore the old route for a presentation.

**1. Compare both users.** Use separate private sessions for the projects in steps 1, 2 and 4. Check the [access table](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture). Only `ai-admin` sees **Settings**, the project **Permissions** tab and **Private models**. Check that `ai-developers` has **Contributor** access in **Demo sandbox**. As `ai-developer`, open **Demo sandbox** and **Model evaluation**. Inspect the workbench and pipeline forms and cancel. Before publication, expect no Qwen endpoint in **Demo sandbox**. Stop on unexpected access.

**2. Store an object from a workbench.** As `ai-admin`, open **Demo sandbox → Workbenches**. Reuse `test-wb` if it has **Demo sandbox storage** attached. If absent, with storage approval, [create a workbench](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-create_a_workbench) named `test-wb`, choose code-server and a small CPU profile, create a workspace volume and attach the existing **Demo sandbox storage** connection. Start it, open code-server and choose **Terminal → New Terminal**. No pipeline server is required. Run this there. It checks the certificate, uses an object name of its own and removes that object even if a step fails:

```bash
pip install --quiet boto3 && python3 - <<'EOF'
import os, uuid, boto3
s3 = boto3.client("s3", endpoint_url=os.environ["AWS_S3_ENDPOINT"])
item = {"Bucket": os.environ["AWS_S3_BUCKET"], "Key": f"acceptance-{uuid.uuid4()}.txt"}
print("Object:", item["Key"])
try:
    s3.put_object(**item, Body=b"synthetic test data")
    print("Read back:", s3.get_object(**item)["Body"].read().decode())
finally:
    s3.delete_object(**item)
    print("Removed")
EOF
```

*Expect* `Read back: synthetic test data`, then `Removed`. If the terminal closes before that, delete the object with the printed name.

**3. Check the Evaluation Gallery.** As `ai-admin`, open **Develop & train → Evaluations** (Technology Preview). Select `model-evaluation` and open **Gallery**. Confirm that the [configured collections](../../gitops/platform/components/evalhub/README.md#architecture) appear. Open a collection and inspect its scoring rule without starting a run.

**4. Ask the model as each user (private gateway only).** Skip this procedure after MaaS publication. Use a terminal on your own trusted computer, never a workbench. Others can edit that project, and the token of an administrator does not belong there. The gateway has only an internal address, so the login of the platform administrator opens a way to it. Follow the [deployment guide](../../deployment/README.md) and verify the target cluster first. Keep this running in one terminal:

```bash
oc port-forward -n openshift-ingress service/openshift-ai-inference-openshift-ai-inference 8443:443
```

In a second terminal, fetch the certificate authority of OpenShift, so that `curl` can check the gateway:

```bash
oc get configmap openshift-service-ca.crt -n default -o jsonpath='{.data.service-ca\.crt}' > /tmp/service-ca.crt
```

Now do the rest once as `ai-admin` and once as `ai-developer`. In a private browser window, sign in to the OpenShift console as that user, choose **Copy login command** and copy only the token. Do not run the login command, because it would replace the login of this terminal. Run this line alone, then paste the token, which stays invisible:

```bash
printf 'Token: '; read -rs TOKEN; echo
```

```bash
printf 'Authorization: Bearer %s' "$TOKEN" | curl --silent --header @- --write-out '\nStatus: %{http_code}\n' \
  --cacert /tmp/service-ca.crt --resolve openshift-ai-inference-openshift-ai-inference.openshift-ingress.svc:8443:127.0.0.1 \
  --header 'Content-Type: application/json' \
  --data '{"model": "qwen3-8-27b", "max_tokens": 1000, "messages": [{"role": "user", "content": "Suggest a safe HTTP response for a missing order, in one sentence."}]}' \
  https://openshift-ai-inference-openshift-ai-inference.openshift-ingress.svc:8443/private-models/qwen3-8-27b/v1/chat/completions
```

```bash
unset TOKEN
```

| User | Expect | It fails if |
| --- | --- | --- |
| `ai-admin` | `Status: 200`, and a sentence from Qwen in `content` | The status is 200 without an answer |
| `ai-developer` | `Status: 403` | The model answers. Then [pause the GPU](../../deployment/README.md#pause-and-resume-the-gpu) and stop. |

`401` shows only that the token is not valid. It says nothing about permission, so copy a new token and repeat.

**5. Confirm observability.** As `ai-admin`, open **Storage → Data Foundation** and the **NVIDIA DCGM Exporter Dashboard** in the OpenShift console. With the GPU running, confirm that all eight panels show data. Follow [Trace a Playground request](#trace-a-playground-request) for the private trace before publication. Record any trace through MaaS separately.

**6. Finish.** Stop the port-forward and any workbench you started. Keep no copy of either token. Record the date, revision, roles and results. Mark missing evidence as pending and unexpected behavior as failed. Ask the owner to review outstanding checks.

</details>

### Fresh environment

**2026-12-30 · Replacement cluster.** The [unattended deployment](../../deployment/README.md#what-happens-on-the-way) at `57f6836` passed its automated checks. [Owner acceptance remains open](../../docs/BACKLOG.md#current-priorities). The results below apply to earlier clusters only.

<details>
<summary>2026-12-28 · Owner accepted the Foundation at <code>c0b9a9e</code> without waivers</summary>

All five mandatory tests passed at `0772e99` (108 checks). At `f80bb57`, all 18 Applications were synced and healthy. The Qwen test passed again. A separate review used both demo accounts.

| Evidence | Observed result |
| --- | --- |
| Projects and access | Both users saw the expected projects and permissions. The workbench and pipeline forms opened. |
| Storage | A workbench wrote, read and deleted an object. The Data Foundation page opened. |
| Model identity | Catalog, registry and deployment identified the same artifact. |
| Evaluation | The Gallery showed the three curated collections available at the time. No run was required. |
| Private access | `ai-admin` received HTTP 200 with an answer. The gateway returned HTTP 403 to `ai-developer`. |
| Playground | Qwen answered and MLflow showed the request trace. |
| GPU monitoring | The NVIDIA dashboard first returned `Bad Request`. After the [permissions correction](../../gitops/platform/components/gpu-operator-certified/README.md#operations) at `c0b9a9e`, all eight panels showed data, including under **All Projects**. |

The team verified all three checks waived on the first cluster. The MaaS infrastructure and controllers were already present, but Qwen still used the private gateway. Publication followed acceptance. After an unplanned restart, the team [recovered the catalog and OGX](../../deployment/README.md#return-after-a-shutdown). Qwen was ready after 8.5 minutes and passed its test again.

</details>

<details>
<summary>2026-12-25 · Owner accepted the reference cluster at <code>ed28a3b</code> with three waivers</summary>

All five mandatory tests passed at `da9a1d8`. The dashboard captures show `ai-admin` at `ed28a3b`. The team confirmed the model digest, the Gallery, both console dashboards, a Playground reply and its MLflow trace. The [private inference checks](media/private-inference-checks.jpg) used service accounts.

The owner waived the full two-user walkthrough, storage access from a workbench and direct requests as both users on this cluster only.

</details>

See the [Platform guide](../../gitops/platform/README.md#acceptance-and-known-limitations) for support limitations and the [backlog](../../docs/BACKLOG.md#component-deployment) for open checks.

## References

- Red Hat’s [What is sovereign AI?](https://www.redhat.com/en/topics/ai/sovereign-ai) explains how control of data, technology and operations contributes to sovereignty.
- The Red Hat Blog explains [why teams run models close to their data](https://www.redhat.com/en/blog/how-red-hat-openshift-ai-simplifies-trust-and-compliance) and how they control access.
- Step 3 draws on Red Hat’s approach to [versioning models like application containers](https://www.redhat.com/en/blog/using-containers-bring-software-engineering-rigor-ai-workloads).
- [Platform stages and required tests](../../gitops/platform/ARCHITECTURE.md#acceptance) and the [Qwen deployment](../../gitops/platform/models/qwen3-8-27b/README.md)
- Red Hat OpenShift AI 3.6 [workbenches](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-create_a_workbench), [pipeline servers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configuring_pipeline_servers), [connections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_project_connections) and [agent traces](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_and_inspect_agent_traces_2)
- Red Hat OpenShift AI 3.6 [Playground setup](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground), [model parameters](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_and_evaluate_models_in_the_playground) and [document grounding](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag)
- Red Hat OpenShift AI 3.6 [distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) and [its authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configure_llminferenceservice_authentication)

## Next demo

Qwen answers a prompt. Which version would you choose for a team of developers? In [Model evaluation and selection](../model-evaluation/README.md), compare response speed and coding results.
