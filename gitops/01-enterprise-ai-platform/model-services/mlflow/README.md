# MLflow

Records experiments and evaluation results: parameters, metrics and files. Every project gets its own workspace in one shared service.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[Argo CD](application.yaml) owns the MLflow instance, its database and its bucket claim in [manifests/](manifests/). All run in `redhat-ods-applications`, where OpenShift AI expects them.

- **Metadata** is kept in a PostgreSQL 16 instance that belongs to MLflow alone.
- **Files** go to the bucket `mlflow-artifacts` in our [object storage](../../infrastructure/storage/object-storage/README.md). MLflow reads and writes them itself, so users need no storage credentials.
- **Access** follows OpenShift permissions. Someone who may view a project sees its experiments, and someone who may edit it can write them.

[configure.sh](configure.sh) creates the database credentials once. They are not a manifest, because Git holds no credentials. Until then the database and MLflow wait.

## Dependencies

[OpenShift AI Core](../../infrastructure/openshift-ai/core/README.md) and [object storage](../../infrastructure/storage/object-storage/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-mlflow --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-mlflow
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-mlflow
```

[validate.sh](validate.sh) checks the database, its volume, the bucket and MLflow. The functional test stores a run with a metric and a file in `model-evaluation`, reads both back and deletes them. It uses your own login and needs [platform access](../../infrastructure/identity/access/README.md) first.

```bash
./gitops/01-enterprise-ai-platform/model-services/mlflow/tests/functional.sh
```

## Operations

- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`, only reachable from this service. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Restart** — Run the verification. MLflow retries until its database answers.
- **Upgrade** — MLflow migrates its database when OpenShift AI brings a new version. Back it up first.
- **Backup** — Stop writes, then take a volume snapshot of `data-mlflow-database-0` with the class `csi-aws-vsc`. Keep it with a copy of the bucket, because neither is useful alone.

## Recovery and removal

An interrupted deployment continues with the same command. To restore, create the volume claim from the snapshot before the database starts. The restore is untested. If the Secret is lost, rerunning `deploy.sh` creates a new one. Restart the database so that it takes the new password, then restart MLflow.

Argo CD never prunes the database, the bucket or MLflow. Deleting the bucket claim deletes every file. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../README.md#review-status)

Core enables the MLflow Operator. This component configures the shared tracking service. Keep metadata recovery independent of the MaaS database. [platform-mlflow ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Scope | [MLflow and MLflowConfig](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | Use the cluster-scoped `MLflow` named `mlflow`. A project override uses a namespaced `MLflowConfig` named `mlflow`. | Check the singleton and verify access boundaries between projects. | Pending |
| Metadata | [Deploy MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | PostgreSQL through `spec.backendStoreUriFrom`, in [mlflow.yaml](manifests/mlflow.yaml). This component owns its recovery. | Verify the connection and restore a test run with its metric. | Pending |
| Artifacts | [Workspace-aware artifact serving](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | `serveArtifacts` with `artifactsDestination`, and no direct S3 address as the default root. | Write and retrieve a test artifact and verify denial from an unrelated project. | Pending |

## Limitations

- The connection to the database is not encrypted. It uses a password and a network policy that admits only MLflow, which is the approved demo posture.
- One database replica. MLflow is unavailable while it restarts.
