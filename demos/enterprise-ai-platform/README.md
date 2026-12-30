# Enterprise AI Platform

**Audience** — Platform engineers, AI administrators and developers.

**Status** — Demonstrated. The owner [accepted the Foundation without waivers](#fresh-environment) on the second deployment.

## Why this matters

When an order is missing, our service [leaks customer details](../README.md#start-with-the-decision) in the error message. The developers want help fixing it without sending our code or customer data to an outside AI service.

**Can the platform team try a coding model on our own GPU and control who can use it?**

With Red Hat OpenShift AI, the team can trace the model from the registry to the private deployment. An administrator can try that same model in the Playground before developers get access.

## What you'll do

Follow Qwen from the catalog to a private GPU deployment. As the platform administrator, choose a coding benchmark and try Qwen in a Playground.

## Before you begin

**Presenting after publication?** Use the recorded evidence for steps 6 and 7. The private gateway no longer serves Qwen. Keep the approved routing in place and switch to the [developer Playground](../models-as-a-service/README.md#step-6--explore-the-approved-model) for a live request. To show both steps live, [stop after the Foundation](#reproducing-this-walkthrough-on-a-fresh-environment).

| Visit | Starting state | Steps |
| --- | --- | --- |
| **Optional first look** | Stage 03, with Workbenches and AI Pipelines ready | Steps 1–3. Show projects, connections and forms. Qwen arrives in stage 06. |
| **Foundation acceptance** | Stage 06 of the [Foundation profile](../../gitops/platform/ARCHITECTURE.md#deployment-stages) passes its [readiness checks](../../gitops/platform/ARCHITECTURE.md#readiness-gates) at one revision. Steps 4–7 need a running GPU. | 1–7 |

- **Identities** — Use [separate private sessions](../README.md#visuals-and-live-evidence) for `ai-admin` and `ai-developer`. Select dark mode where available.
- **First visit** — Inspect forms and cancel without saving. Do not start a GPU, create a workspace or change access during the tour.
- **Acceptance** — Review the approved checks privately before the demonstration. Follow the [deployment guide](../../deployment/README.md) if anything needs recovery.
- **Data** — Use the [fictional order example](../README.md#start-with-the-decision) and the approved question in step 7. The private model handles requests on the cluster. A traced Playground stores prompts and replies in MLflow. Keep credentials, private URLs and raw traces off screen.
- **Visuals** — The dashboard captures show `ai-admin` in Chrome on 2026-12-25, with stage 06 deployed at `ed28a3b`. Check the developer’s view in a separate session. The [acceptance table](#foundation-acceptance) distinguishes service accounts from people.

### Reproducing this walkthrough on a fresh environment

To show the private access live, deploy only `openshift-ai-foundation` and finish the [acceptance session](#acceptance-session) before stage 07. A [deployment of both profiles in one run](../../deployment/README.md#start-on-a-new-cluster) does not stop there. Its functional tests prove the private access, and the owner accepts both profiles [at the end](../../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness).

Present as `ai-admin`. Use the separate developer session for acceptance. The waivers for the first cluster do not apply here.

**Prepare the Playground for step 7.** Git creates neither the workbench nor the Playground. Get storage approval before you create either. Everyone with edit access to **Private models** shares its [Gen AI Studio](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio) Playground. Its database and tracing are Technology Previews.

<details>
<summary>Set up the private Playground before the audience arrives</summary>

1. In **Private models**, find the endpoint in [step 6](#step-6--find-the-private-endpoint).
2. If the project has a Playground, reuse it. Check whether tracing is on before you show a trace.
3. If the project needs one and you have storage approval, choose **Add to playground**.
4. Keep Qwen as an **Inference** model. Select **Enable tracing**.
5. Choose **Create**. Wait for the chat to load.

</details>

## Step 1 — Find the team’s projects

Where would you work on the order service? Where would you run a model that several teams could use?

1. Sign in as `ai-admin`. On **Home**, point out the signed-in user and the sidebar.
2. Open **Projects**. Find **Demo sandbox**, **Private models** and **Model evaluation**.

**What you should see** — The administrator can open all three projects and **Settings**. The team experiments in **Demo sandbox**. The platform team runs Qwen in **Private models** and tests it in **Model evaluation**.

![Home for ai-admin shows Demo sandbox, Model evaluation and Private models, with Settings in the sidebar.](media/admin-home.jpg)

## Step 2 — Explore Demo sandbox

As `ai-admin`, open **Projects → Demo sandbox → Overview**. Where would you save a notebook? Where would a pipeline save its results?

On the first visit, skip the connection checks. Open forms only to inspect them. Cancel without saving.

| Tab | What to show |
| --- | --- |
| Workbenches | Open **Create workbench**. Show the notebook images, default CPU profile and storage choices. Cancel. |
| Pipelines | Open **Configure pipeline server**. Point out **Demo sandbox pipelines** for artifacts. Cancel. A wrong bucket name requires a new server. |
| Deployments | The sandbox starts without models. Shared inference runs in `private-models`. |
| Cluster storage | Find the workbench volume if one exists. On the reference cluster, `test-wb-storage` used `gp3-csi`. |
| Connections | Compare **Demo sandbox storage** for workbench files, **Demo sandbox models** for model files and **Demo sandbox pipelines** for artifacts. Each uses its own bucket on the [Multicloud Object Gateway](../../gitops/platform/components/openshift-data-foundation/README.md#architecture). Keep credentials hidden. |
| Permissions | Locate `ai-developers` with **Contributor** access. |
| Settings | Look at the option for model bias monitoring. Leave it off, because it installs a service in the project. |

**What you should see** — The recording shows the disk for `test-wb` and a separate connection to object storage. A fresh project has no workbench or disk yet. At stage 06, **Connections** lists three storage connections, each with its own bucket.

<details>
<summary>Explore Demo sandbox and distinguish the workbench volume from object storage · 12 seconds</summary>

![The administrator opens Overview, locates the 20 GiB test-wb-storage volume in Cluster storage and finds the workbench’s S3 connection under Connections.](media/explore-sandbox.gif)

</details>

## Step 3 — Check the project boundary

We found no model in the sandbox. Where does the platform team run Qwen?

1. As `ai-admin`, open **Private models** (`private-models`).
2. Open **Deployments**. At stage 06, show the model name, serving status and hardware profile.

**What you should see** — Before stage 06, the list is empty. At stage 06, **Qwen3.8 27B** shows **Ready**. Stop and report any unexpected access.

![Private models as ai-admin shows Qwen3.8 27B Ready on NVIDIA RTX PRO 6000, with a Kueue warning above the deployment.](media/private-models.jpg)

**Why the Kueue banner is expected** — We leave the [Developer Preview dashboard option](../../gitops/platform/components/openshift-ai/README.md#dashboard-features) off. In a queue-managed project, this triggers the [warning and hardware profile filter](https://github.com/red-hat-data-services/odh-dashboard/blob/a2aeaefe00d7c8a551517acfc2d4f94abea51dd4/packages/hardware-profiles/shared/kueueUtils.ts#L64-L85). GitOps deploys Qwen. Kueue admitted it through the `gpu` local queue to `nvidia-rtxpro6000`.

> **The first visit ends here.** Leave the sandbox as you found it. Continue at stage 06.

## Step 4 — Follow one model through AI hub

If the order service failed, you’d want to know exactly which build was running. Can we do the same for Qwen?

As `ai-admin`, open **AI hub → Models**.

1. In **Catalog**, find the Red Hat Qwen3.8 27B NVFP4 entry. Check the model card, source and license.
2. Point out [**Register model**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-register_and_deploy_catalog_models). Leave it untouched. Git already [registers our models](../../gitops/platform/components/model-registry/README.md).
3. In **Registry**, open `demo-registry`. Compare the version of `qwen3-8-27b` with the [registered artifact](../../gitops/platform/components/model-registry/instance/registered-models.yaml).
4. In **Deployments**, trace the [deployment](../../gitops/platform/models/qwen3-8-27b/README.md#architecture) in `private-models` back to that version.

**What you should see** — The three views identify the same model. The recorded version is `2026-10-08`. The registry showed a dash under **Deployments**. Confirm the artifact digest with the [registry link check](../../gitops/platform/models/qwen3-8-27b/README.md#verify) before claiming an exact match. Stop if you cannot trace the version.

<details>
<summary>Follow Qwen from Catalog to Registry to Deployments · 12 seconds</summary>

![AI hub shows the Qwen3.8-27B-NVFP4 catalog card, qwen3-8-27b in demo-registry and the ready deployment in Private models.](media/qwen-in-ai-hub.gif)

</details>

**Optional catalog view** — If [**Safety and security insights**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-assess_model_safety_and_deployment_readiness) has scores for Qwen, show them. Red Hat has scanned only some models. The scores do not certify a model.

## Step 5 — Choose a coding benchmark for Qwen

We know which model is running. How could we check whether its code works?

1. As `ai-admin`, open **Develop & train → Evaluations** (Technology Preview). Select `model-evaluation` and open **Gallery**.
2. Find **Coding v1** among the [curated collections](../../gitops/platform/components/evalhub/README.md#architecture). Click its title. Leave **Run** and **Customize** untouched. **Software v1** is experimental, so skip it here.
3. Under **Benchmarks**, expand **LiveCodeBench v6 — code generation**. Read how it runs generated code against hidden test cases. Find **Primary scorer metric** and **Benchmark threshold**.

**What you should see** — The metric ends in `pass@1`. It measures how often the first solution passes the tests. The Gallery sets a default threshold of `0.3`. We’ll use our own criterion when we decide whether to share Qwen.

<details>
<summary>Follow Coding v1 from the Gallery to the LiveCodeBench scoring rule · 12 seconds</summary>

![In model-evaluation, ai-admin opens Coding v1, expands LiveCodeBench v6 and finds the pass@1 metric and the configured threshold of 0.3.](media/coding-benchmark.gif)

</details>

**Ask the team** — Would passing these programming problems prove that our service keeps customer details out of error messages? We still need a test for that specific behavior. We’ll review the evidence for [model promotion](../models-as-a-service/README.md#step-3--evaluate-coding-capabilities) in Models-as-a-Service.

## Step 6 — Find the private endpoint

1. As `ai-admin`, open **Gen AI studio → AI asset endpoints**.
2. Select **Private models**. Stay on **Models**.
3. Find the Qwen deployment from step 4. Point out **Try in playground**.

**What you should see** — **Qwen3.8 27B** is **Ready**. The administrator can try it here without deploying another copy or copying credentials into an application.

![In Private models, ai-admin finds Qwen3.8 27B ready under AI asset endpoints with Try in playground available.](media/private-endpoint.jpg)

## Step 7 — Try the model in a Playground

Can we trust Qwen’s answer? Let’s ask a question without giving it a source.

1. As `ai-admin`, choose **Try in playground** on the Qwen row in **Private models**.
2. Select **Qwen3.8 27B**. Start a new chat.
3. Send this question.

   > Who is Adnan Drina?

4. Give the audience a moment to read the reply. Ask, “Which claim would you check first?”
5. Open **Response metrics**. Point out how long Qwen took to reply.

**What you should see** — Qwen replies and the dashboard shows the response time. In the recording, Qwen invented a football career and gave no sources. A live answer can differ.

<details>
<summary>See Qwen’s ungrounded answer and inspect Response metrics · 22 seconds</summary>

![The administrator asks “Who is Adnan Drina?” in the Playground. Qwen hallucinates a football career. The dashboard shows 28.76 seconds to first token and 31.53 seconds overall for this request.](media/qwen-playground.gif)

</details>

**Ask the team** — We can measure how quickly Qwen answered. What would help us check whether it was right?

The Playground uses the signed-in user’s token through the [private gateway](../../gitops/platform/ARCHITECTURE.md#private-model-serving). A reply shows that this user can reach the model. Check factual claims independently. [Try the same question with a trusted document](#ground-the-answer-in-a-document) in the optional scene below.

<details>
<summary>Optional · Try the order-service prompt and trace one request</summary>

1. Start a new chat. Send the fictional request.

   > Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.

2. In another new chat, set the system instruction “Answer with the JSON body only.”
3. Repeat the request. Compare the two answers.
4. Under **Response metrics**, compare the token count, response time and time to first token.
5. If tracing is on, choose **View trace**. Inspect the request, reply and duration of each step privately.
6. Find the same trace in **Observe & monitor → Agent traces**. Keep raw traces off screen.
7. In **Observe & monitor**, compare GPU use during inference with the idle model.

</details>

For the short tour, [wrap up here](#wrap-up). To check a reply against a source, continue with the optional exercise.

### Ground the answer in a document

**Optional, awaiting live verification.** What changes if we give Qwen one trusted file? [Inline RAG](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag) uses the Playground. The file, search index and model stay on the cluster. Run this scene only with Qwen available.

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

**Where this ends** — One file in one Playground, for everyone who may edit the project. Who may see which document, changing sources, citations and measured quality are the subject of [Enterprise RAG](../enterprise-rag/README.md).

**Clean up** — Remove the file under **Uploaded files** and clear the instruction, so that the next session starts without them.

**Presenter note** — Capture both answers in one GIF when you verify this scene.

## Wrap-up

**Ask the team** — Which version of Qwen answered? What showed that the administrator could use it? What would you still need to check before offering it to developers?

After the first visit, discuss only steps 1–3. For the full walkthrough, show the artifact digest and the private request.

In the [second deployment](#fresh-environment), Qwen answered the administrator and the gateway refused the developer with HTTP 403. That tells us who had access. The football career Qwen invented in the Playground recording shows why we still need to check its answers.

Leave the routing unchanged. Close both sessions.

Leave an existing Playground in place. If you created one for this session, get owner approval before choosing **Delete playground**. Deletion removes the server, database and volume for everyone in the project.

**Presenter notes** — Record the revision, roles and observed results outside Git. Mark missing prerequisites as pending and unexpected behavior as failed. Distinguish what the dashboard showed from what you verified with a request.

## Foundation acceptance

This walkthrough explains the result and complements the tests. The [readiness gates](../../gitops/platform/ARCHITECTURE.md#readiness-gates) and [mandatory functional tests](../../gitops/platform/ARCHITECTURE.md#acceptance) decide.

**Reuse valid evidence.** A presentation alone never requires repeating a functional test. Under [ADR 0018](../../docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md), a recorded result stays valid while its relevant inputs stay the same. Note its date and revision when you show it. Run the validation or a test again only when a relevant input changed or evidence is missing:

```bash
./deployment/deploy.sh validate openshift-ai-foundation
```

```bash
./deployment/deploy.sh test openshift-ai-foundation
```

The mandatory tests are `platform-object-storage`, `platform-nvidia-gpu-operator`, `platform-observability`, `platform-mlflow` and `platform-model-qwen3-8-27b`. All five passed on 2026-12-25 at commit `da9a1d8`. Passing them accepts nothing by itself. The owner decides.

| Step | What it confirms | Evidence on 2026-12-25 |
| --- | --- | --- |
| 1–3 | Roles, projects and available tools | **Partly verified** — The [permission checks](../../gitops/platform/cluster-configs/users-and-projects/README.md) pass, the owner signed in as both users, and a first workbench started. **Waived by the owner:** the full visit with both users. |
| 2 | Storage of the sandbox | **Partly verified** — The connection stored, returned and deleted an object from outside a workbench. **Waived by the owner:** the same from a real workbench. |
| 4 | One traceable artifact | **Verified** — The running model, its registry version and Git name the same digest |
| Platform | Storage | **Verified** — `platform-object-storage` passed its functional test |
| Platform | Capacity and tracking | **Verified** — `platform-nvidia-gpu-operator`, `platform-observability` and `platform-mlflow` passed their functional tests |
| Platform | Console pages | **Verified** — The owner opened **Storage → Data Foundation** and the **NVIDIA DCGM Exporter Dashboard** |
| 5 | Evaluation | **Verified** — At `ed28a3b` EvalHub was ready, and the owner saw all three [curated collections](#step-5--choose-a-coding-benchmark-for-qwen) in the gallery. The reviewer opened the LiveCodeBench details as `ai-admin`. No benchmark ran. |
| 6 | Private inference and refused callers | **Partly verified** — All ten [live Qwen checks](media/private-inference-checks.jpg) passed at `ed28a3b` using service accounts. The Playground answered `ai-admin`. **Waived by the owner:** direct requests as `ai-admin` and `ai-developer`. |
| 7, point 5 | A traced Playground produces a trace | **Verified** — The owner turned tracing on and opened a trace with **View trace**. All recorded steps of the request were in MLflow. |
| 7, points 1–3 and the developer check below | An administrator finds the model and gets an answer in a Playground. A developer finds none. | **Verified** — The owner got answers from Qwen in a Playground as `ai-admin`. As `ai-developer`, the owner found neither **Private models** nor a model in **Demo sandbox**. |

**Accepted by the owner on 2026-12-25**, for the reference cluster at `ed28a3b`. The owner waived the three checks marked in the table. They were not run there. The [fresh environment](#fresh-environment) below verified all three. The waivers held for the first cluster only. The acceptance neither publishes the model nor starts Models-as-a-Service.

Point 4 of step 7 belongs to the demonstration, not to the acceptance. On a new environment the Foundation can be accepted when all 17 components pass at one revision with a running GPU and every step in this table is verified. Evaluation needs a ready EvalHub and a visit to the Evaluation Gallery, but no benchmark.

These limits are known and do not stand in the way: [no confirmed Red Hat support for two Operators](../../gitops/platform/components/observability-operators/README.md#support), and a [GPU that Red Hat has not validated for this model](../../gitops/platform/models/qwen3-8-27b/README.md#limitations). The dependencies of the storage Operator also have an [approved exception](../../gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies). [Database restores and a pipeline with the sandbox bucket](../../docs/BACKLOG.md#component-deployment) follow later.

### Fresh environment

A new cluster with OpenShift 5.0.6 was deployed from Git on 2026-12-28. **The owner accepted the Foundation on it the same day at `c0b9a9e`, without waivers.** Two kinds of evidence are kept apart.

**Automated** — All five mandatory tests passed at `0772e99`, with 108 passed checks and none failed or pending. Up to `f80bb57` only guides and media changed. The Qwen test passed again at that commit.

**Independent** — A separate review checked the running environment at `f80bb57` on the same day, signed in as both users:

| Step | Check | Result |
| --- | --- | --- |
| Platform | All 18 Applications | Synced and Healthy |
| 1–3 | What `ai-admin` and `ai-developer` can and cannot open | Passed. Waived before. |
| 2 | Workbench and pipeline forms | Passed |
| 2 | Write, read and delete an object from a real workbench | Passed. Waived before. |
| 4 | Catalog, registry and running model name the same artifact | Passed |
| 5 | All three collections in the Evaluation Gallery | Passed |
| 6 | Direct request to Qwen | HTTP 200 with an answer as `ai-admin`, HTTP 403 as `ai-developer`. Waived before. |
| 7 | Playground answer and its trace in MLflow | Passed |
| Platform | Console page of Data Foundation | Passed |
| Platform | NVIDIA dashboard | Failed with `Bad Request`. Corrected afterwards, see below. |
| Before stage 10 | No access through MaaS, and nothing visible for developers | Passed |
| Before stage 10 | Configuration and hardware equal the approved Qwen | Passed |

So all three checks that were waived on the reference cluster are now verified here.

**NVIDIA dashboard** — The page needs the right to read metrics in all namespaces, and `ai-admin` had it only in one. The owner approved OpenShift’s role `cluster-monitoring-view`. At `c0b9a9e` all eight panels showed data for `ai-admin`. A second, independent check under **All Projects** confirmed all eight. The [cause](../../gitops/platform/components/gpu-operator-certified/README.md#operations) is documented with the component.

**Unplanned restart** — The environment stopped and started again on the same day, with a running GPU. The Model Catalog and OGX needed their two [documented steps](../../deployment/README.md#return-after-a-shutdown). Qwen was ready 8.5 minutes after its new pod was created, and its functional test passed again. The validation passed with Models-as-a-Service turned on, once Qwen was ready.

**Deviation** — The infrastructure and the activation of Models-as-a-Service were deployed before this acceptance, although the Foundation comes first. Nothing has to be rolled back: Qwen still uses its private gateway, and MaaS held no subscription or policy. The publication waited for the acceptance.

**Kept on purpose** — The stopped workbench `test-wb` with its volume of 20 GiB, and the traced Playground with 5 GiB.

### Acceptance session

On the reference cluster, points 1, 2 and 4 are the checks that the owner waived. Use them to close the gaps later, and run the whole session on a new environment. The other evidence above stays valid while its inputs do not change.

**1. Compare both users.** Repeat steps 1–3 in separate sessions. Compare with the [access table](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture). Only `ai-admin` sees **Settings**, the project **Permissions** tab and **Private models**. As `ai-developer`, open **Demo sandbox** and **Model evaluation**. Check the workbench and pipeline forms and cancel. Under **Gen AI studio → AI asset endpoints**, expect no private project and no model in **Demo sandbox**. Stop on unexpected access.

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

**3. Browse the Evaluation Gallery.** Follow [step 5](#step-5--choose-a-coding-benchmark-for-qwen) as `ai-admin`. Confirm that **Coding v1**, **Fairness and Bias v1**, **Safety and Ethical Principles v1** and the experimental **Software v1** appear. Inspect the scoring rule without starting a run.

**4. Ask the model as each user.** Use a terminal on your own trusted computer, never a workbench. Others can edit that project, and the token of an administrator does not belong there. The gateway has only an internal address, so the login of the platform administrator opens a way to it. Keep this running in one terminal:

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

**5. Confirm observability.** On a fresh cluster, check both console pages listed in the acceptance table and the trace from step 7. Reuse evidence from this cluster if already collected for the same deployment.

**6. Finish.** Stop the port-forward and the workbench. Keep no copy of a token, because it stays valid for up to a day by OpenShift’s default. Record the date, the revision and each result in the table. Then the owner decides about the acceptance.

## Explore more

These scenes are optional and no part of the acceptance. Show one only when its service is available.

- **Saved prompt** — In the Playground of step 7, save the system instruction on the **Prompt** tab, change it and save a second version. Find both under **Gen AI studio → Prompts**. MLflow keeps them after the Playground is deleted. This is a Technology Preview.
- **Ask about a file** — Attach a document to a message and ask for a summary. The Playground [reads its text](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) and sends all of it with the question, while **RAG** sends only the passages that match. The [text version](data/about-adnan-drina.txt) of the same document shows the difference. This is a Technology Preview.
- **Images** — The Playground requires the **Vision** tag. Skip this scene for Qwen. Its [image input is untested](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio), so it has no such tag.
- **Choose by capability** — In **AI hub → Models → Catalog**, filter by capability and open the entry of Qwen to see its tool calling settings. Compare them with the arguments of [our deployment](../../gitops/platform/models/qwen3-8-27b/instance/model.yaml). Under **Deployments**, Qwen carries the tag **Tool calling**. These are Technology Previews.
- **Look into the deployment wizard** — As `ai-admin`, start **Deploy model** in **Demo sandbox**. Show the topology choices for llm-d and the YAML that the wizard would create, then cancel. Our models come from Git. These are Technology Previews.
- **MCP servers** — Open **AI hub → MCP servers** for Red Hat’s catalog. With the [MCP servers](../../gitops/platform/components/openshift-mcp-servers/README.md) of Models-as-a-Service, the **MCP** tab of **AI asset endpoints** lists the servers of the selected project. Both users find one in **Demo sandbox**. `ai-admin` also finds it in **MCP servers**, the inventory for administrators. The catalog, the registry and this discovery are Technology Previews. [Models-as-a-Service](../models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) uses the tools.
- **Workbench** — Start a small workbench on a volume and reopen a saved notebook after restarting it.
- **Pipelines** — With a pipeline server and a writable bucket, follow a successful run from its definition to the output artifact.
- **Training jobs** — When Trainer and JobSet are available, inspect an entry with its runtime, resources, status and logs. Leave new GPU work for an approved run.
- **Skills and Data** — Look for an authorized skill version and dataset metadata. These registries are Technology Previews. Data Connect Hub awaits documented setup.
- **Agent traces** — Under **Observe & monitor**, select a project with a GenAI experiment in MLflow. Follow a synthetic request through its spans, timing and feedback. Infrastructure traces in Tempo alone do not appear there.
- **Administrator settings** — Compare workbench images, connection types and storage classes with the developer session. Explain what a hardware profile with dynamic resource allocation (DRA) would require. Its dashboard flag provisions no devices. Check the [preview limits](../../gitops/platform/components/openshift-ai/README.md#dashboard-features) first.

## References

- The Red Hat Blog explains [why teams run models close to their data](https://www.redhat.com/en/blog/how-red-hat-openshift-ai-simplifies-trust-and-compliance) and how they control access.
- Step 4 draws on Red Hat’s approach to [versioning models like application containers](https://www.redhat.com/en/blog/using-containers-bring-software-engineering-rigor-ai-workloads).
- [Platform stages and required tests](../../gitops/platform/ARCHITECTURE.md#acceptance) and the [Qwen deployment](../../gitops/platform/models/qwen3-8-27b/README.md)
- Red Hat OpenShift AI 3.6 [workbenches](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-create_a_workbench), [pipeline servers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configuring_pipeline_servers), [connections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_project_connections) and [agent traces](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_and_inspect_agent_traces_2)
- Red Hat OpenShift AI 3.6 [Playground setup](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground), [model parameters](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_and_evaluate_models_in_the_playground) and [saved prompts](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_playground_prompts)
- Red Hat OpenShift AI 3.6 [distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) and [its authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configure_llminferenceservice_authentication)

## Next demo

Can the developer use Qwen without access to **Private models**? In [Models-as-a-Service](../models-as-a-service/README.md), follow the [approval decision](../models-as-a-service/README.md#step-4--review-the-decision-to-approve-and-publish-qwen). Then try the same deployment as `ai-developer` with a token budget.
