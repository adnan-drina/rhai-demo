# Evaluation service

EvalHub runs benchmarks and standard evaluations as jobs and records the results in MLflow.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[Argo CD](application.yaml) owns the project `evalhub` with the EvalHub instance and its PostgreSQL 16 database, and the permissions in `model-evaluation`. See [manifests/](manifests/).

- **Jobs** run in `model-evaluation`, not beside the service. They share its [CPU quota](../../infrastructure/compute/gpu-quotas/README.md) and never request a GPU. The model they call uses the GPU.
- **Tools** — GuideLLM measures speed. LM Evaluation Harness and LightEval measure capability.
- **Collections** — `leaderboard-v2`, `standard-llm-evals-v1`, `reasoning-v1` and `instruction-following-v1`.
- **Access** — Both demo users may run evaluations in `model-evaluation`. That alone does not let them reach a model.

[Reusable benchmark definitions](../../model-lifecycle/benchmarking/README.md) are ready to use. Running them against our model waits for restricted access through Models-as-a-Service in Task 006.

## Dependencies

[MLflow](../mlflow/README.md) and [platform access](../../infrastructure/identity/access/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-evaluation --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-evaluation
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-evaluation
```

[validate.sh](validate.sh) checks the database, EvalHub, the selected tools and collections and that EvalHub prepared the evaluation project. It runs no evaluation. The first complete run belongs to Task 006.

## Operations

- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`, only reachable from this service. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Add a tool or collection** — Change [evalhub.yaml](manifests/evalhub.yaml). Adversarial tests, judge models and tests with private data belong to later modules.
- **Backup** — Results are in MLflow. The database holds the jobs and their state. Snapshot `data-evalhub-database-0` if you need them.

## Recovery and removal

An interrupted deployment continues with the same command. Without its database EvalHub starts empty, and earlier results stay in MLflow. The restore from a snapshot is untested. Argo CD never prunes the project, the database or EvalHub. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-24 · [Release and evidence status](../../README.md#review-status)

[platform-evaluation ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Service | [TrustyAI Operator, 3.6](https://github.com/red-hat-data-services/trustyai-service-operator/tree/rhoai-3.6) | `trustyai.opendatahub.io/v1` with PostgreSQL and separate projects in [evalhub.yaml](manifests/evalhub.yaml). | Compare with the installed API before the first sync. | Pending |
| Jobs | [EvalHub API, 3.6](https://github.com/red-hat-data-services/eval-hub/blob/rhoai-3.6/docs/openapi.yaml) | The label `evalhub.trustyai.opendatahub.io/tenant` prepares a project. Each request names it in the `X-Tenant` header. | Run a benchmark as `ai-developer` and see a refusal in another project. | Pending |
| Tracking | [MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | Results go to the workspace of the evaluation project. | Find a run with its metrics. | Pending |

## Limitations

- The standard collections download their datasets from Hugging Face during a run, so the jobs need internet access.
- Some tools use community images that OpenShift AI selects. Review them before evaluating anything confidential.
- The connection to the database is not encrypted. It uses a password and a network policy that admits only EvalHub.
