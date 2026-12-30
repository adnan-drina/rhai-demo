# Enterprise AI Platform

The Platform lets a team offer governed AI models on its own infrastructure. It brings up GPUs, shared AI services and a first private model, and then opens approved models to users with permissions, budgets and usage records. Every [solution](../README.md#solutions) builds on it.

## What the Platform delivers

The owner confirmed this scope of the Foundation on 2026-12-25. `apply openshift-ai-foundation` has to reproduce it [without a person on the way](../../deployment/README.md#start-on-a-new-cluster).

| Area | Result |
| --- | --- |
| Access | `ai-admin` and `ai-developer` with [their rights](cluster-configs/users-and-projects/README.md#architecture), and the projects **Demo sandbox**, **Private models** and **Model evaluation** |
| Working in projects | Workbenches, AI Pipelines and [buckets with ready connections](cluster-configs/users-and-projects/README.md) in **Demo sandbox** |
| Models | Catalog, `demo-registry` with the approved version, and [Qwen3.8 27B](models/qwen3-8-27b/README.md) on one GPU behind an authenticated gateway |
| Gen AI Studio | Qwen as an AI asset endpoint for administrators, and Playgrounds with optional tracing. A person creates a Playground, so none is delivered. |
| Shared services | MLflow, EvalHub, object storage, and GPU quotas with hardware profiles |
| Observability | Metrics, alerts and traces for `ai-admin`, and the [GPU dashboard](components/gpu-operator-certified/README.md#architecture) and storage pages in the OpenShift console |

Models-as-a-Service (MaaS) then opens the same model to approved users: restricted evaluation, human approval, subscriptions, token budgets and usage, and shared tools for assistants.

## Deployment profiles

Two profiles share the same components. Deploy the first one alone, or continue with the second.

| Profile | You get |
| --- | --- |
| `openshift-ai-foundation` | A private model that only administrators and automated checks can call |
| `models-as-a-service` | Governed access to the same model for developers, applications and agents |

An optional stage adds [models of external providers](models/external-models/README.md) for evaluators. No profile depends on it. The architecture lists the [stages](ARCHITECTURE.md#deployment-stages).

## Deployment and operations

The [deployment guide](../../deployment/README.md#start-on-a-new-cluster) leads through both profiles, including the environment, the bootstrap, approvals, GPU cost and recovery. The targets are `openshift-ai-foundation`, `models-as-a-service` and, for every stage, `platform`. `./deployment/deploy.sh status` shows what a cluster has.

Each component has a guide for its configuration, operation, Red Hat alignment and evidence. The [component inventory](ARCHITECTURE.md#component-inventory-and-ownership) links to all of them. [components/](components/) holds products, [cluster-configs/](cluster-configs/) settings of the cluster, and [models/](models/README.md) the models with their way from candidate to approved service.

## Demonstrations

| Demonstration | Shows |
| --- | --- |
| [Enterprise AI Platform](../../demos/enterprise-ai-platform/README.md) | The Foundation |
| [Models-as-a-Service](../../demos/models-as-a-service/README.md) | Governed access |
| [Model Evaluation](../../demos/model-evaluation/README.md) | How we choose a model |

## Acceptance and known limitations

The owner accepted the Platform on an environment that no longer exists. That supports the design and the model approval. A new environment needs its own checks and [acceptance](ARCHITECTURE.md#acceptance). The one of 2026-12-30 [passed all checks and tests](../../deployment/README.md#what-happens-on-the-way). The [backlog](../../docs/BACKLOG.md#current-priorities) says what is still open. Every date in a component guide is evidence from the environment of that day.

| Part | Accepted by the owner |
| --- | --- |
| Foundation | 2026-12-28, [without waivers](#foundation-results) · [Acceptance checks](#foundation-checks) |
| Models-as-a-Service | 2026-12-28, [with the checks of both users](components/models-as-a-service/README.md#fresh-environment) · [Acceptance checks](components/models-as-a-service/README.md#profile-acceptance) |
| [External models](models/external-models/README.md) | Optional and for evaluators only, with [accounting gaps](models/external-models/README.md#limitations) |

The guides explain the approved exceptions and the known limitations. The [backlog](../../docs/BACKLOG.md#known-limitations) says when the open ones close.

| Area | Exceptions and limitations |
| --- | --- |
| OpenShift AI | [OGX-1](components/openshift-ai/README.md#limitations), [MAAS-4](components/openshift-ai/README.md#login-of-the-page-usage) |
| GPU | [GPU-1](cluster-configs/gpu-workers/README.md#limitations), [GPU-2](components/gpu-operator-certified/README.md#limitations) |
| Storage | [ODF-1](components/openshift-data-foundation/README.md#approval-of-dependencies) |
| Observability | [OBS-1](components/observability-operators/README.md#support) |
| Private model | [QWEN-1, MAAS-1](models/qwen3-8-27b/README.md#limitations) |
| Governed access | [MAAS-2, MAAS-3](components/models-as-a-service/README.md#limitations) |
| Tools for assistants | [MCP-1, MCP-2, MCP-4](components/openshift-mcp-servers/README.md#limitations) |
| External models | [EXT-1](models/external-models/README.md#limitations) |

## Foundation acceptance

Review the [readiness gates](ARCHITECTURE.md#readiness-gates) and [five mandatory tests](ARCHITECTURE.md#acceptance). The owner decides whether to accept the profile.

### Foundation checks

<details>
<summary>Check the deployment and both users before acceptance</summary>

Reuse [valid evidence](../../docs/decisions/0018-pragmatic-engineering-and-lightweight-governance.md) for the same environment and unchanged inputs. For a readiness check, use `./deployment/deploy.sh validate openshift-ai-foundation`. If a functional test needs to run again, `./deployment/deploy.sh test openshift-ai-foundation` also checks readiness.

**Check [which gateway serves Qwen](../../deployment/README.md#what-happens-on-the-way) first.** Automated tests use service accounts. They cannot establish what a person saw or did.

- **Before publication**, use the private Playground and perform the direct checks in item 4.
- **After publication**, follow the [MaaS acceptance checks](components/models-as-a-service/README.md#profile-acceptance) for current access. If this environment has no evidence for a private check, mark it pending for owner review. Leave the current route in place.

**1. Compare both users.** Use separate private sessions for [walkthrough steps 1, 2 and 4](../../demos/enterprise-ai-platform/README.md). Check the [access table](cluster-configs/users-and-projects/README.md#architecture). Only `ai-admin` sees **Settings**, the project **Permissions** tab and **Private models**. Check that `ai-developers` has **Contributor** access in **Demo sandbox**. As `ai-developer`, open **Demo sandbox** and **Model evaluation**. Inspect the workbench and pipeline forms and cancel. Before publication, expect no Qwen endpoint in **Demo sandbox**. Stop on unexpected access.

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

**3. Check the Evaluation Gallery.** As `ai-admin`, open **Develop & train → Evaluations** (Technology Preview). Select `model-evaluation` and open **Gallery**. Confirm that the [configured collections](components/evalhub/README.md#architecture) appear. Open a collection and inspect its scoring rule without starting a run.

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

**5. Confirm observability.** As `ai-admin`, open **Storage → Data Foundation** and the **NVIDIA DCGM Exporter Dashboard** in the OpenShift console. With the GPU running, confirm that all eight panels show data. Follow [Trace a Playground request](../../demos/enterprise-ai-platform/README.md#trace-a-playground-request) for the private trace before publication. Record any trace through MaaS separately.

**6. Finish.** Stop the port-forward and any workbench you started. Keep no copy of either token. Record the date, revision, roles and results. Mark missing evidence as pending and unexpected behavior as failed. Ask the owner to review outstanding checks.

</details>

### Foundation results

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
| GPU monitoring | The NVIDIA dashboard first returned `Bad Request`. After the [permissions correction](components/gpu-operator-certified/README.md#operations) at `c0b9a9e`, all eight panels showed data, including under **All Projects**. |

The team verified all three checks waived on the first cluster. The MaaS infrastructure and controllers were already present, but Qwen still used the private gateway. Publication followed acceptance. After an unplanned restart, the team [recovered the catalog and OGX](../../deployment/README.md#return-after-a-shutdown). Qwen was ready after 8.5 minutes and passed its test again.

</details>

<details>
<summary>2026-12-25 · Owner accepted the reference cluster at <code>ed28a3b</code> with three waivers</summary>

All five mandatory tests passed at `da9a1d8`. The dashboard captures show `ai-admin` at `ed28a3b`. The team confirmed the model digest, the Gallery, both console dashboards, a Playground reply and its MLflow trace. The [private inference checks](../../demos/enterprise-ai-platform/media/private-inference-checks.jpg) used service accounts.

The owner waived the full two-user walkthrough, storage access from a workbench and direct requests as both users on this cluster only.

</details>

See [Acceptance and known limitations](#acceptance-and-known-limitations) for support limitations and the [backlog](../../docs/BACKLOG.md#component-deployment) for open checks.

## Architecture and further reading

- [Architecture](ARCHITECTURE.md) — components, owners, dependencies, readiness, and which [product capabilities](ARCHITECTURE.md#product-capabilities) we adopt
- [Model lifecycle](models/README.md#model-lifecycle) — from candidate to approved service
- [Lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) for upgrades
- [GitOps guide](../README.md#place-a-component) — add or change a component
- [Backlog](../../docs/BACKLOG.md) — open work and decisions
