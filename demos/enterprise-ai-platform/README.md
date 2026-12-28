# Enterprise AI Platform

**Audience** — Platform engineers, AI administrators and developers.

**Status** — Walkthrough for the profile [`openshift-ai-foundation`](../../gitops/platform/ARCHITECTURE.md#deployment-stages). All steps are deployed, and the five mandatory tests pass. The owner [accepted the Foundation](#foundation-acceptance) on 2026-12-25 and waived three checks. Steps 4–7 need a running GPU. See [what is verified](#foundation-acceptance).

## Why this matters

Our order service leaks customer details in an error message. Before offering a coding model to the team, can we prove which model is running and who can call it?

## What you'll do

Compare two users’ views of the same workspace. Follow Qwen from the catalog to a private GPU deployment and verify the access boundary. Then try the model in a Playground, before anyone publishes it.

## Before you begin

| Visit | Starting state | Steps |
| --- | --- | --- |
| **First dashboard visit** | Core, Workbenches and AI Pipelines are ready, from stage 04 on | 1–3. It accepts nothing beyond them. |
| **Foundation acceptance** | Stage 08 passes its [readiness checks](../../gitops/platform/ARCHITECTURE.md#readiness-gates) at one revision, with a running GPU | 1–7 |

- **Identities** — Open separate browser sessions for `ai-admin` and `ai-developer`.
- **First visit** — Inspect forms and cancel without saving. Do not start a GPU, create a workspace or change access during the tour.
- **Acceptance** — Show the results of the approved tests, without private details. Follow the [deployment guide](../../deployment/README.md) if anything needs recovery.
- **Data** — Use the [fictional order example](../README.md#start-with-the-decision) and the approved question in step 7. The private model handles requests on the cluster. A traced Playground stores prompts and replies in MLflow. Keep credentials, private URLs and raw traces off screen.
- **Visuals** — The dashboard captures show `ai-admin` in Chrome on 2026-12-25, with stage 08 deployed at `ed28a3b`. Check the developer’s view in a separate session. Step 6 identifies the accounts used by the live test.

## Step 1 — Compare the two home pages

1. Sign in as `ai-admin` and start at **Home**. Point out the signed-in user and the sidebar.
2. Open **Projects** and locate **Demo sandbox**, **Private models** and **Model evaluation**.
3. Switch to `ai-developer`. Compare **Home** with the administrator view below. Check which project card and sidebar menu disappear.

**What you should see** — Both users reach the dashboard. The developer can open the sandbox and the evaluation project. Only the administrator finds **Private models** and the **Settings** menu. Compare with the [project access table](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture).

![Home for ai-admin shows Demo sandbox, Model evaluation and Private models, with Settings in the sidebar.](media/admin-home.jpg)

## Step 2 — Explore Demo sandbox

As the developer, select **Projects → Demo sandbox → Overview**. Confirm the identifier `demo-sandbox`. Visit each tab available to your role.

| Tab | What to show |
| --- | --- |
| Workbenches | Open **Create workbench**. Inspect the notebook images, the default CPU profile and the storage choices, then cancel. |
| Pipelines | Open **Configure pipeline server** and identify the required artifact storage. **Demo sandbox pipelines** is the connection for it. Cancel. A wrong bucket name cannot be corrected later, only by creating the server again. |
| Deployments | The sandbox starts without models. Shared inference runs in `private-models`. |
| Cluster storage | Locate the workbench volume if one exists. On the reference cluster, `test-wb-storage` uses `gp3-csi`. |
| Connections | Compare **Demo sandbox storage** for workbench files, **Demo sandbox models** for model files and **Demo sandbox pipelines** for pipeline artifacts. Each points to its own bucket on the [Multicloud Object Gateway](../../gitops/platform/components/openshift-data-foundation/README.md#architecture). Leave the credentials hidden. OpenShift AI can [verify a connection](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) itself: check **Demo sandbox storage** as the developer. We have not tried this yet. |
| Permissions | The developer has no such tab, because it needs the right to manage access. Switch to the administrator and locate `ai-developers` with **Contributor** access. |
| Settings | Look at the option for model bias monitoring. Leave it off, because it installs a service in the project. |

**What you should see** — Both creation forms are available. The reference project has a stopped workbench, `test-wb`, and no pipeline server. The administrator’s **Connections** tab lists three connections, all marked **Unverified**. The **Connected resources** column links `test-wb` to **Demo sandbox storage**. Check read and write access separately in the [acceptance session](#acceptance-session).

<details>
<summary>Explore Demo sandbox and distinguish the workbench volume from object storage · 12 seconds</summary>

![The administrator opens Overview, locates the 20 GiB test-wb-storage volume in Cluster storage and finds the workbench’s S3 connection under Connections.](media/explore-sandbox.gif)

</details>

## Step 3 — Check the project boundary

1. As the administrator, open **Private models** (`private-models`) and check **Deployments**.
2. Try the same project in the developer session. Check that the developer cannot open the Qwen deployment shown below, even by following the project link.
3. As the developer, open **Model evaluation** (`model-evaluation`).

**What you should see** — The developer can open the evaluation project without seeing private project content. Only administrators [run evaluations](../../gitops/platform/components/evalhub/README.md#architecture). Expect an empty deployment list before stage 08. At stage 08 the administrator sees **Qwen3.8 27B** marked **Ready**. Stop on any unexpected access and report it.

![Private models as ai-admin shows Qwen3.8 27B Ready on NVIDIA RTX PRO 6000, with a Kueue warning above the deployment.](media/private-models.jpg)

**Why the Kueue banner is expected** — We leave the [Developer Preview dashboard option](../../gitops/platform/components/openshift-ai/README.md#dashboard-features) off. In a queue-managed project, this triggers the [warning and hardware profile filter](https://github.com/red-hat-data-services/odh-dashboard/blob/a2aeaefe00d7c8a551517acfc2d4f94abea51dd4/packages/hardware-profiles/shared/kueueUtils.ts#L64-L85). GitOps deploys Qwen. Kueue admitted it through the `gpu` local queue to `nvidia-rtxpro6000`.

> **The first visit ends here.** Compare observations, close both sessions and leave the sandbox as you found it. Repeat the same role checks at the acceptance, once Foundation is deployed.

## Step 4 — Follow one model through AI hub

As `ai-admin`, open **AI hub → Models**. Follow one artifact without registering or deploying a second copy.

1. **Catalog** — Find the Red Hat Qwen3.8 27B NVFP4 entry. Check the model card, source and license. Open [**Safety and security insights**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.5/html/working_with_the_model_catalog/about-safety-and-security-insights_working-model-catalog) and show the scores that Red Hat measured in advance. They certify nothing, and Red Hat has not scanned every model. Skip the tab if it is empty for Qwen. Then point at [**Register model**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-register_and_deploy_catalog_models), the way from here into a registry. Do not submit it, because Git [registers our models](../../gitops/platform/components/model-registry/README.md) in the same way on every cluster.
2. **Registry** — Open `demo-registry` and locate `qwen3-8-27b`. Compare its version with the [registered artifact](../../gitops/platform/components/model-registry/instance/registered-models.yaml). The captured version is `2026-10-08`.
3. **Deployments** — Follow the [deployment](../../gitops/platform/models/qwen3-8-27b/README.md#architecture) in `private-models` back to its registry version. Use the deployment evidence for identifiers that the page omits.

**What you should see** — The NVFP4 catalog entry, registered version and ready deployment identify the same model. The registry list showed a dash under **Deployments** during this visit. Use the [registry link check](../../gitops/platform/models/qwen3-8-27b/README.md#verify) and compare the artifact digest before claiming an exact match. Stop if the version cannot be traced.

<details>
<summary>Follow Qwen from Catalog to Registry to Deployments · 12 seconds</summary>

![AI hub shows the Qwen3.8-27B-NVFP4 catalog card, qwen3-8-27b in demo-registry and the ready deployment in Private models.](media/qwen-in-ai-hub.gif)

</details>

## Step 5 — Show what supports inference

1. **Capacity** — Open **Settings → Environment setup → Hardware profiles**. Compare the default CPU profile with **NVIDIA RTX PRO 6000**. Under **Observe & monitor**, show the running workload and its GPU use during the approved test.
2. **Storage** — Revisit **Demo sandbox → Connections**. Separately show the storage test results for a write, a read and a refused request without credentials. That test used its own temporary bucket.
3. **Tracking** — Open **Develop & train → Experiments** in **Model evaluation**. Show the MLflow test result for a stored metric and artifact. The test removes its experiment, so an empty list is expected after cleanup.
4. **Evaluation** — Open **Develop & train → Evaluations**, select `model-evaluation` and stay on **Gallery**. Open the [curated collection](../../gitops/platform/components/evalhub/README.md#architecture) **Coding v1**. Under **Benchmarks**, expand **LiveCodeBench v6 — code generation**. Show how generated code is checked against hidden test cases. Leave **Run** and **Customize** untouched.

**What you should see** — Alongside the capacity, storage and tracking results, the Gallery offers **Safety and Ethical Principles v1**, **Fairness and Bias v1** and **Coding v1**. LiveCodeBench lists the `pass@1` metric with a configured threshold of `0.3`. No benchmark ran during this visit. We run it in [Models-as-a-Service](../models-as-a-service/README.md#step-3--evaluate-coding-capabilities).

<details>
<summary>Review capacity, storage and tracking, then inspect the benchmark · 18 seconds</summary>

![The administrator compares hardware profiles, locates the S3 connections, opens Experiments and inspects the LiveCodeBench metric in the Coding v1 collection.](media/inference-services.gif)

</details>

## Step 6 — Prove private inference works

Show the results for the same model on the [internal gateway](../../gitops/platform/ARCHITECTURE.md#private-model-serving).

1. **Service accounts** — Read the sanitized results below. The gateway refused requests with no token, an invalid token or the unauthorized `default` service account. Qwen answered `model-checks`, streamed its response and called a tool.
2. **People** — Use the [acceptance session](#acceptance-session) to send a direct request as each user. Expect an answer and HTTP 200 for `ai-admin` and HTTP 403 for `ai-developer`. A 401 means the token needs attention.

**What you should see** — The administrator and the authorized check can call Qwen. The developer cannot. If an identity was never tested, record it as pending. If a forbidden request succeeds, [pause the GPU](../../deployment/README.md#pause-and-resume-the-gpu) and stop before Models-as-a-Service.

![Formatted live test output shows all ten checks passing, including three refusals, a Qwen reply, streaming, a tool call and GPU placement. The callers are service accounts.](media/private-inference-checks.jpg)

## Step 7 — Try the model in a Playground

Use Qwen as the team that provides it. A Playground is a chat page of [Gen AI Studio](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio) with its own server and database. Git delivers none. Check for an existing Playground before creating one.

1. **Find the model** — As `ai-admin`, open **Gen AI studio → AI asset endpoints** and select **Private models**. Locate Qwen3.8 27B on the **Models** tab.
2. **Open the Playground** — Choose **Try in playground** if offered. If a Playground already exists, use it. If you need to create one, choose **Add to playground**, keep Qwen as an **Inference** model and turn on **Enable tracing**. Click **Create** and wait for the chat to load. Explain that everyone who may edit this project shares it.
3. **Ask** — Select Qwen, start a new chat and send this question:

   > Who is Adnan Drina?

   **This is a hallucination example.** Qwen invented a football career and gave no sources. The GIF preserves the full reply from this run. Ask which claims the audience could verify. [Ground the answer in a document](#ground-the-answer-in-a-document) asks the same question again with trusted information.

4. **Change one thing** — For a repeatable comparison, start a new chat with the fictional example below. Then repeat it in a fresh chat with the system instruction “Answer with the JSON body only.” Compare the responses.

   > Our orders API returns a stack trace with customer details when an order is missing. Suggest a safe HTTP response and explain it in three sentences.
5. **Follow one request** — Under an answer, open **Response metrics** and read the response time, the tokens and the time to the first token. Choose **View trace**. A panel shows the request, the answer and the duration of each step, as MLflow stored them. Find the same trace under **Observe & monitor → Agent traces**. Then find the GPU use under **Observe & monitor** and compare it with the idle model.
6. **Switch to `ai-developer`** — Open **Gen AI studio → AI asset endpoints**. **Private models** is not in the project list, and **Demo sandbox** shows no model. The page suggests deploying one. Explain that developers here get their model through MaaS instead.

**What you should see** — The administrator finds Qwen and gets an answer from the deployment of step 4. The developer reaches Gen AI Studio and finds no model there. The Playground sends each request with the token of the signed-in user through the gateway of step 6, so it opens no second way in. Stop if the developer finds the private model.

<details>
<summary>See Qwen’s ungrounded answer and inspect Response metrics · 22 seconds</summary>

![The administrator asks “Who is Adnan Drina?” in the Playground. Qwen hallucinates a football career. The dashboard shows 28.76 seconds to first token and 31.53 seconds overall for this request.](media/qwen-playground.gif)

</details>

**Say this too** — A completed request demonstrates inference. Check factual claims independently. Qualification and approval follow in [Models-as-a-Service](../models-as-a-service/README.md#step-4--review-the-decision-to-approve-and-publish-qwen). The Playground database and tracing are Technology Previews.

**Clean up** — Leave an existing Playground in place. If you created one for this session, get owner approval before choosing **Delete playground**. This removes its server, database and volume for everyone in the project.

### Ground the answer in a document

Same model, same question, one trusted file. [Inline RAG](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag) comes with every Playground and needs no setup. The file, its search index and the model stay on the cluster. This scene needs a running Qwen and has not been shown yet.

1. Open the [prepared PDF](data/about-adnan-drina.pdf), a CV of one page that the audience can read first. Its owner provided it for this demonstration. Use no document about a person without their approval.
2. In the Playground of step 7, start a new chat. In the settings open **RAG**, which the guide of Red Hat calls **Knowledge**. Choose **Upload files** and upload the PDF with the suggested settings. Wait for **Source uploaded**.
3. On the tab **Prompt**, set this instruction:

   > Always search the uploaded documents before you answer. Use only what they say. If they do not answer the question, say so.

4. Ask again:

   > Who is Adnan Drina?

5. Ask for a single fact, and then for something that the CV leaves out:

   > Where did Adnan Drina study?

   > When did Adnan Drina join Red Hat?

6. Under each answer, open the search results and compare them with the PDF.

**What you should see** — The football career is gone. The first answer names the role at Red Hat, the second the University of Sarajevo, and each statement is in the file. For the last question Qwen says that the documents do not tell. If it invents a date, or answers without a search, say so: retrieval supplies evidence and does not force a model to use it.

| | Without the document | With the document |
| --- | --- | --- |
| Source | What the model remembers | A file that somebody approved |
| Who is Adnan Drina? | An invented career | The role at Red Hat and the fields of work |
| A question without an answer | Often another invention | “The documents do not say” |

**Where this ends** — One file in one Playground, for everyone who may edit the project. Who may see which document, changing sources, citations and measured quality are the subject of [Enterprise RAG](../enterprise-rag/README.md).

**Clean up** — Remove the file under **Uploaded files** and clear the instruction, so that the next session starts without them.

**Still to capture** — One GIF with both answers, after the first live run.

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
| 5 | Storage | **Verified** — `platform-object-storage` passed its functional test |
| 5 | Capacity and tracking | **Verified** — `platform-nvidia-gpu-operator`, `platform-observability` and `platform-mlflow` passed their functional tests |
| 5 | Console pages | **Verified** — The owner opened **Storage → Data Foundation** and the **NVIDIA DCGM Exporter Dashboard** |
| 5 | Evaluation | **Verified** — At `ed28a3b` EvalHub was ready, and the owner saw all three [curated collections](#step-5--show-what-supports-inference) in the gallery. The reviewer opened the LiveCodeBench details as `ai-admin`. No benchmark ran. |
| 6 | Private inference and refused callers | **Partly verified** — All ten [live Qwen checks](#step-6--prove-private-inference-works) passed at `ed28a3b` using service accounts. The Playground answered `ai-admin`. **Waived by the owner:** direct requests as `ai-admin` and `ai-developer`. |
| 7, point 5 | A traced Playground produces a trace | **Verified** — The owner turned tracing on and opened a trace with **View trace**. All recorded steps of the request were in MLflow. |
| 7, points 1–3 and 6 | An administrator finds the model and gets an answer in a Playground. A developer finds none. | **Verified** — The owner got answers from Qwen in a Playground as `ai-admin`. As `ai-developer`, the owner found neither **Private models** nor a model in **Demo sandbox**. |

**Accepted by the owner on 2026-12-25**, for the reference cluster at `ed28a3b`. The owner waived the three checks marked in the table. They were not run, so they count as unproven, and the [backlog](../../BACKLOG.md#component-deployment) keeps them open. The waivers hold for this cluster only. On a new one every check is required. The acceptance neither publishes the model nor starts Models-as-a-Service.

Point 4 of step 7 belongs to the demonstration, not to the acceptance. On a new environment the Foundation can be accepted when all 17 components pass at one revision with a running GPU and every step in this table is verified. Evaluation needs a ready EvalHub and a visit to the Evaluation Gallery, but no benchmark.

These limits are known and do not stand in the way: [no confirmed Red Hat support for two Operators](../../gitops/platform/components/observability-operators/README.md#support), and a [GPU that Red Hat has not validated for this model](../../gitops/platform/models/qwen3-8-27b/README.md#limitations). The dependencies of the storage Operator also have an [approved exception](../../gitops/platform/components/openshift-data-foundation/README.md#approval-of-dependencies). [Database restores, a pipeline with the sandbox bucket](../../BACKLOG.md#component-deployment) and the same acceptance on a [fresh environment](../../BACKLOG.md#rhdp-validation) follow later.

### Acceptance session

On the reference cluster, points 1, 2 and 4 are the checks that the owner waived. Use them to close the gaps later, and run the whole session on a new environment. The other evidence above stays valid while its inputs do not change.

**1. Compare both users.** Follow steps 1–3 in two separate browser sessions. The sandbox holds the stopped workbench `test-wb` and three [storage connections](../../gitops/platform/cluster-configs/users-and-projects/README.md#architecture). It has no pipeline server, and the acceptance needs none.

**2. Store an object from a workbench.** As `ai-admin`, start `test-wb` in **Demo sandbox**, which uses the connection **Demo sandbox storage**. It opens code-server, where **Terminal → New Terminal** is in the menu. Run this there. It checks the certificate, uses an object name of its own and removes that object even if a step fails:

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

**3. Browse the Evaluation Gallery.** As `ai-admin`, open **Develop & train → Evaluations**, select `model-evaluation` and stay on the tab **Gallery**. *Expect* three tiles: **Coding v1**, **Fairness and Bias v1** and **Safety and Ethical Principles v1**. Select one and read what its benchmarks measure. Choose neither **Run** nor **Customize**. Benchmarks run in Models-as-a-Service.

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

**5. Reuse the rest.** The two console pages and the trace are verified. Open them again only if you want to see them.

**6. Finish.** Stop the port-forward and the workbench. Keep no copy of a token, because it stays valid for up to a day by OpenShift’s default. Record the date, the revision and each result in the table. Then the owner decides about the acceptance.

## Explore more

These scenes are optional and no part of the acceptance. Show one only when its service is available.

- **Saved prompt** — In the Playground of step 7, save the system instruction on the **Prompt** tab, change it and save a second version. Find both under **Gen AI studio → Prompts**. MLflow keeps them after the Playground is deleted. This is a Technology Preview.
- **Ask about a file** — Attach a document to a message and ask for a summary. The Playground [reads its text](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) and sends all of it with the question, while **RAG** sends only the passages that match. The [text version](data/about-adnan-drina.txt) of the same document shows the difference. This is a Technology Preview.
- **Images** — Not possible with Qwen yet. The Playground offers them only for a model with the tag **Vision**, and nobody has [tested images with ours](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio).
- **Choose by capability** — In **AI hub → Models → Catalog**, filter by capability and open the entry of Qwen to see its tool calling settings. Compare them with the arguments of [our deployment](../../gitops/platform/models/qwen3-8-27b/instance/model.yaml). Under **Deployments**, Qwen carries the tag **Tool calling**. These are Technology Previews.
- **Look into the deployment wizard** — As `ai-admin`, start **Deploy model** in **Demo sandbox**. Show the topology choices for llm-d and the YAML that the wizard would create, then cancel. Our models come from Git. These are Technology Previews.
- **MCP servers** — Open **AI hub → MCP servers** for Red Hat’s catalog. With [stage 14](../../gitops/platform/components/openshift-mcp-servers/README.md), the **MCP** tab of **AI asset endpoints** lists the servers of the selected project. `ai-admin` finds two in **Private models**, and `ai-developer` finds none in **Demo sandbox**, because only administrators register a server that takes a token. The catalog, the registry and this discovery are Technology Previews. [AI Ops](../ai-ops/README.md) uses the tools.
- **Workbench** — Start a small workbench on a volume and reopen a saved notebook after restarting it.
- **Pipelines** — With a pipeline server and a writable bucket, follow a successful run from its definition to the output artifact.
- **Training jobs** — When Trainer and JobSet are available, inspect an entry with its runtime, resources, status and logs. Leave new GPU work for an approved run.
- **Skills and Data** — Look for an authorized skill version and dataset metadata. These registries are Technology Previews. Data Connect Hub awaits documented setup.
- **Agent traces** — Under **Observe & monitor**, select a project with a GenAI experiment in MLflow. Follow a synthetic request through its spans, timing and feedback. Infrastructure traces in Tempo alone do not appear there.
- **Administrator settings** — Compare workbench images, connection types and storage classes with the developer session. Explain what a hardware profile with dynamic resource allocation (DRA) would require. Its dashboard flag provisions no devices. Check the [preview limits](../../gitops/platform/components/openshift-ai/README.md#dashboard-features) first.

## Wrap-up

Return to the question. Ask the audience to identify the model digest, the workload and the evidence that protects it. After the first visit, report only steps 1–3.

Record the revision, roles and observed results outside Git. Keep gaps in the evidence apart from dashboard observations. Mark an unavailable prerequisite as pending and unexpected behavior as failed. Delete the Playground and close both sessions. Leave the model private.

## References

- [Platform stages and required tests](../../gitops/platform/ARCHITECTURE.md#acceptance) and the [Qwen deployment](../../gitops/platform/models/qwen3-8-27b/README.md)
- Red Hat OpenShift AI 3.6 [workbenches](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-create_a_workbench), [pipeline servers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configuring_pipeline_servers), [connections](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_project_connections) and [agent traces](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_and_inspect_agent_traces_2)
- Red Hat OpenShift AI 3.6 [Playground setup](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground), [model parameters](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_and_evaluate_models_in_the_playground) and [saved prompts](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_playground_prompts)
- Red Hat OpenShift AI 3.6 [distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) and [its authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configure_llminferenceservice_authentication)

## Next demo

You acted as the provider of a private model. [Models-as-a-Service](../models-as-a-service/README.md) takes the same deployment through qualification and approval, until `ai-developer` uses it in a Playground with a token budget.
