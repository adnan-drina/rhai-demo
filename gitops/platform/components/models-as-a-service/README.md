# Models-as-a-Service

Models-as-a-Service (MaaS) gives approved users a model through subscriptions, API keys and token limits. This component owns its database today, and later its shared policies.

> **Status, 2026-12-25** — Prepared in Git for [stage 09](../../ARCHITECTURE.md#deployment-stages), not deployed. MaaS itself is off.

## Architecture

Argo CD owns the namespace `maas-database` with one PostgreSQL 16 instance. See [instance/](instance/). `maas-api` keeps API keys there. OpenShift AI brings `maas-api` when [Core](../openshift-ai/README.md) turns MaaS on, but [no database](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass).

- **A namespace of its own** — `maas-api` runs in `redhat-ai-gateway-infra`. OpenShift AI marks that namespace as generated, and [uninstalling the Operator deletes such namespaces](https://github.com/red-hat-data-services/rhods-operator/blob/rhoai-3.6/pkg/upgrade/uninstallation.go) with everything in them. The database would go with it.
- **Encrypted connection** — Red Hat’s connection string uses `sslmode=require`, so PostgreSQL serves a certificate that OpenShift issues for its service.
- **Reach** — A network policy admits only `maas-api`.

The [gateway of MaaS](../redhat-connectivity-link/README.md#architecture) belongs to Connectivity Link. Core alone activates MaaS.

## Dependencies

No other component. The database uses the storage class `gp3-csi` of the cluster. [Stage 09](../../ARCHITECTURE.md#deployment-stages) follows the accepted Foundation.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan maas-infrastructure
```

```bash
./deployment/deploy.sh apply maas-infrastructure
```

The deployment also [creates the database credentials](../../../../deployment/lib/platform/services.sh) once, because Git holds no credentials.

## Verify

```bash
./deployment/deploy.sh validate --component platform-maas
```

The [shared validation](../../../../deployment/README.md#validate) checks that the database runs. It says nothing about MaaS, which is not on yet.

## Operations

- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Certificate** — OpenShift renews it in the Secret `maas-database-tls`. PostgreSQL reads the new one after a restart.
- **Backup** — Snapshot `data-maas-database-0`. Losing the database invalidates every API key.

## Recovery and removal

An interrupted deployment continues with the same command. The restore from a snapshot is untested. Argo CD never prunes the namespace or the database. Removal needs owner approval and must follow the removal of MaaS from Core.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-25 · [Release and evidence status](../../README.md#review-status)

[platform-maas ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| PostgreSQL | [Infrastructure requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Version 14 or later, provided by us. The same pinned PostgreSQL 16 image as the other databases, in [database.yaml](instance/database.yaml). | Database runs with its volume. | Pending |
| Encryption | [Database Secret](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | `sslmode=require`, with a certificate from OpenShift in [database-options.yaml](instance/database-options.yaml). | The server reports `ssl = on`, and later `maas-api` connects. | Pending |
| Connection of `maas-api` | [Database Secret](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | `maas-db-config` belongs in the infrastructure namespace. Red Hat needs no restart if it exists before MaaS is turned on. [When it arrives](../../../../BACKLOG.md#task-006-models-as-a-service) is an open decision. | `maas-api` starts with its database. | Pending |

The requirements for access, policies and limits are still in the [Platform overview](../../README.md#models-as-a-service-planned) and move here with stage 11.

## Limitations

- One instance without replication, like every database of this demo.
- `sslmode=require` encrypts but does not check who answers. The network policy limits who can connect.
