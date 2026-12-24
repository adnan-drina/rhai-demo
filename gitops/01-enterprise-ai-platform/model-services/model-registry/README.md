# Model Catalog and registry

The Model Catalog shows which models Red Hat offers. `demo-registry` records which of them we approved, in which exact version.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

OpenShift AI provides the catalog with Red Hat’s official sources. No source is added. [Argo CD](application.yaml) owns `demo-registry`, its PostgreSQL 16 database, the access for administrators and the list of approved models in [manifests/](manifests/).

**Registration** — [registered-models.yaml](manifests/registered-models.yaml) names each approved model with its immutable image digest. [configure.sh](configure.sh) first looks for exactly that artifact in the catalog. If the catalog does not offer it, the script stops and registers nothing. Otherwise it adds the missing model, version and artifact and records the catalog source. It never changes or deletes an entry.

This gives one traceable chain: catalog entry, registered version, artifact digest, [deployment](../../models/README.md) and the evaluation results in [MLflow](../mlflow/README.md).

The script reaches both services through a local port to their pods, so it needs an administrator of the project `rhoai-model-registries`.

## Dependencies

[OpenShift AI Core](../../infrastructure/openshift-ai/core/README.md) and [platform access](../../infrastructure/identity/access/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-model-registry --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-model-registry
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-model-registry
```

[validate.sh](validate.sh) checks the database, the registry, the catalog and that every approved model is registered with its artifact. Then sign in as `ai-admin` and open the registry in the dashboard. `ai-developer` must not see it.

## Operations

- **Approve a model** — Add it to [registered-models.yaml](manifests/registered-models.yaml) with a digest, publish the change and rerun `deploy.sh`.
- **New artifact** — Give it a new version. A registered version never changes.
- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`, only reachable from this service. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Backup** — Take a volume snapshot of `data-demo-registry-database-0` with the class `csi-aws-vsc`.

## Recovery and removal

An interrupted deployment continues with the same command. Approved models can be registered again from Git. Entries that people added in the dashboard exist only in the database. The restore from a snapshot is untested.

If the registry assigns new numbers after a rebuild, rerun `deploy.sh` for each model, which links it again. Argo CD never prunes the registry or its database. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-24 · [Release and evidence status](../../README.md#review-status)

[platform-model-registry ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Registry | [Model registry API, 3.6](https://github.com/red-hat-data-services/model-registry-operator/tree/rhoai-3.6) | `v1beta1` with an external PostgreSQL database in [registry.yaml](manifests/registry.yaml). | Compare with the installed API before the first sync. | Pending |
| Access | [Model registry Operator, 3.6](https://github.com/red-hat-data-services/model-registry-operator/tree/rhoai-3.6) | The Operator creates the role `registry-user-demo-registry`. We bind it to `rhods-admins` only. | Test both demo users in the dashboard. | Pending |
| Catalog | [Model Catalog API, 3.6](https://github.com/red-hat-data-services/model-registry/blob/rhoai-3.6/api/openapi/catalog.yaml) | Red Hat’s default sources. | Find the approved artifact before registration. | Pending |

## Limitations

- OpenShift AI 3.6 links a llm-d deployment to its registered version only through labels. The registry keeps no serving record for it and does not stop anyone from archiving a version that is in use.
- The connection to the database is not encrypted. It uses a password and a network policy that admits only the registry.
