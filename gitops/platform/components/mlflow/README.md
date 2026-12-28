# MLflow

Records experiments and evaluation results: parameters, metrics and files. Every project gets its own workspace in one shared service.

> **Status, 2026-12-25** — Deployed on the reference cluster. The functional test stored and read back a metric and an artifact, and access from outside the project was refused. On a fresh cluster on 2026-12-28 the test passed again, and the architect [found the trace](../../../../demos/enterprise-ai-platform/README.md#fresh-environment) of a Playground request. Restoring the database is untested.

## Architecture

Argo CD owns the MLflow instance, its database and its bucket claim in [instance/](instance/). All run in `redhat-ods-applications`, where OpenShift AI expects them.

- **Metadata** is kept in a PostgreSQL 16 instance that belongs to MLflow alone.
- **Files** go to the bucket `mlflow-artifacts` in our [object storage](../openshift-data-foundation/README.md). A [dedicated artifact server](instance/mlflow.yaml) reads and writes them, so users need no storage credentials. It checks the caller’s access to the project before each transfer.
- **Access** follows OpenShift permissions. Someone who may view a project sees its experiments, and someone who may edit it can write them.

The deployment [creates the database credentials](../../../../deployment/lib/platform/services.sh) once. They are not a manifest, because Git holds no credentials. Until then the database and MLflow wait.

## Dependencies

[OpenShift AI Core](../openshift-ai/README.md) and [object storage](../openshift-data-foundation/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan projects-and-data-services
```

```bash
./deployment/deploy.sh apply projects-and-data-services
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-mlflow
```

The [shared validation](../../../../deployment/README.md#validate) checks the database, its volume, the bucket and MLflow. The [functional test](../../../../deployment/tests/functional/platform-mlflow.sh) shows what no status can: that MLflow keeps and returns data. It stores a run with a metric and a file in `model-evaluation`, reads both back, confirms that an account of another project is refused, and deletes them. It uses your own login and needs [platform access](../../cluster-configs/users-and-projects/README.md) first.

```bash
./deployment/deploy.sh test --component platform-mlflow
```

## Operations

- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`, only reachable from this service. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Restart** — Run the verification. MLflow retries until its database answers.
- **Upgrade** — MLflow migrates its database when OpenShift AI brings a new version. Back it up first.
- **Backup** — Stop writes, then take a volume snapshot of `data-mlflow-database-0` with the class `csi-aws-vsc`. Keep it with a copy of the bucket, because neither is useful alone.

## Recovery and removal

An interrupted deployment continues with the same command. To restore, create the volume claim from the snapshot before the database starts. The restore is untested. If the Secret is lost, the deployment stops and a person decides how to restore it.

Argo CD never prunes the database, the bucket or MLflow. Deleting the bucket claim deletes every file. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23

Core enables the MLflow Operator. This component configures the shared tracking service. Keep metadata recovery independent of the MaaS database. [platform-mlflow ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Scope | [MLflow and MLflowConfig](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | Use the cluster-scoped `MLflow` named `mlflow`. A project override uses a namespaced `MLflowConfig` named `mlflow`. | Live, 2026-12-25. One instance is ready, and the test shows the boundary between projects. | Aligned |
| Metadata | [Deploy MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | PostgreSQL through `spec.backendStoreUriFrom`, in [mlflow.yaml](instance/mlflow.yaml). This component owns its recovery. | Verify the connection and restore a test run with its metric. | Pending |
| Artifacts | [Workspace-aware artifact serving](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | `artifactsServer` with `serveArtifacts: false` and no `defaultArtifactRoot`, in [mlflow.yaml](instance/mlflow.yaml). Red Hat leaves this separation off by default. | Live, 2026-12-25, with the functional test. | Aligned |

## Limitations

- The connection to the database is not encrypted. It uses a password and a network policy that admits only MLflow, which is the approved demo posture.
- One database replica. MLflow is unavailable while it restarts.
