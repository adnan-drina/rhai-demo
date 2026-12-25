# EvalHub

EvalHub runs benchmarks and standard evaluations as jobs and records the results in MLflow.

> **Status, 2026-12-25** — Deployed on the reference cluster. EvalHub is ready with its tools and collections and prepared the evaluation project. No benchmark has run yet.

## Architecture

Argo CD owns the project `evalhub` with the EvalHub instance and its PostgreSQL 16 database, and the permissions in `model-evaluation`. See [instance/](instance/).

- **Jobs** run in `model-evaluation`, not beside the service. They share its [CPU quota](../../cluster-configs/gpu-quotas/README.md) and never request a GPU. The model they call uses the GPU.
- **Tools** — GuideLLM measures speed. LM Evaluation Harness and LightEval measure capability.
- **Collections in the gallery** — `coding-v1`, `fairness-bias-v1` and `safety-ethical-principles-v1`. The [gallery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) shows only collections that Red Hat curated. These three are the ones that need nothing beyond the tools above.
- **Collections for the API** — `leaderboard-v2`, `standard-llm-evals-v1`, `reasoning-v1` and `instruction-following-v1`. Red Hat ships them without curation, so EvalHub reports them as active and the gallery leaves them out.
- **Access** — Both demo users may run evaluations in `model-evaluation`. That alone does not let them reach a model.

**Benchmarks** — The same measurements for every model, so results can be compared. EvalHub runs them in `model-evaluation` and records the results in MLflow. All use synthetic prompts of 2,000 tokens and answers of 256.

| File | Question |
| --- | --- |
| [latency.json](benchmarks/latency.json) | How fast does one user get an answer? |
| [concurrency.json](benchmarks/concurrency.json) | How does that change with eight users at once? |
| [throughput.json](benchmarks/throughput.json) | How much can this GPU serve in total? |
| [capability.json](benchmarks/capability.json) | How well does the model follow instructions? |

Each performance run is limited to three minutes. The capability run uses the benchmark `leaderboard_ifeval`. The definitions match the published API of EvalHub 3.6 and have not run yet. Task 006 runs them through restricted Models-as-a-Service access.

Replace `MODEL_URL` with the address of the model. Keep the credential in a Secret named `model-access` in `model-evaluation`. Never write either into these files.

## Dependencies

[MLflow](../mlflow/README.md) and [platform access](../../cluster-configs/users-and-projects/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan inference-and-evaluation
```

```bash
./deployment/deploy.sh apply inference-and-evaluation
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-evaluation
```

The [shared validation](../../../../deployment/README.md#validate) checks the database and EvalHub. A [step of its own](../../../../deployment/lib/platform/services.sh) adds what the status of EvalHub does not say: whether each selected tool and collection is active and whether the evaluation project is prepared. It runs no evaluation. The first complete run belongs to Task 006.

The deployment also [creates the database credentials](../../../../deployment/lib/platform/services.sh) once, because Git holds no credentials.

## Operations

- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`, only reachable from this service. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Add a tool or collection** — Change [evalhub.yaml](instance/evalhub.yaml). For the gallery, choose a collection whose `curation_order` is above zero and add every tool that it needs. The other curated ones need more tools, and some need a judge model or a model that reads images. Adversarial tests, judge models and tests with private data belong to [Enterprise Data](../../../solutions/ai-data/README.md).
- **Backup** — Results are in MLflow. The database holds the jobs and their state. Snapshot `data-evalhub-database-0` if you need them.

## Recovery and removal

An interrupted deployment continues with the same command. Without its database EvalHub starts empty, and earlier results stay in MLflow. The restore from a snapshot is untested. Argo CD never prunes the project, the database or EvalHub. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-24 · [Release and evidence status](../../README.md#review-status)

[platform-evaluation ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Service | [TrustyAI Operator, 3.6](https://github.com/red-hat-data-services/trustyai-service-operator/tree/rhoai-3.6) | `trustyai.opendatahub.io/v1` with PostgreSQL and separate projects in [evalhub.yaml](instance/evalhub.yaml). | Live, 2026-12-25. The service is ready with its database. | Aligned |
| Jobs | [EvalHub API, 3.6](https://github.com/red-hat-data-services/eval-hub/blob/rhoai-3.6/docs/openapi.yaml) | The label `evalhub.trustyai.opendatahub.io/tenant` prepares a project. Each request names it in the `X-Tenant` header. | Run a benchmark as `ai-developer` and see a refusal in another project. | Pending |
| Gallery | [Collections gallery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) | It shows collections with a `curation_order` above zero, as the [dashboard source](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/packages/eval-hub/frontend/src/app/components/BenchmarkSuitesGallery.tsx) of 3.6 confirms. The field description of the resource says that zero disables curation. | Live, 2026-12-25 at `ed28a3b`. EvalHub reported seven active collections. The [Gallery in Chrome](../../../../demos/enterprise-ai-platform/README.md#step-5--choose-a-coding-benchmark-for-qwen) displayed the three curated ones and opened LiveCodeBench v6. | Aligned |
| Tracking | [MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | Results go to the workspace of the evaluation project. | Find a run with its metrics. | Pending |

## Limitations

- `collectionOverrides` in the EvalHub resource could also show the four collections without curation in the gallery. We leave them as Red Hat ships them.
- The standard collections download their datasets from Hugging Face during a run, so the jobs need internet access.
- The benchmark `ifeval` [cannot load its dataset in 3.6](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes), so `instruction-following-v1` fails and `standard-llm-evals-v1` ends partially failed. Use `leaderboard_ifeval` instead, as [capability.json](benchmarks/capability.json) does.
- Some tools use community images that OpenShift AI selects. Review them before evaluating anything confidential.
- The connection to the database is not encrypted. It uses a password and a network policy that admits only EvalHub.
