# Model Catalog and registry

The Model Catalog shows which models Red Hat offers. `demo-registry` records which of them we approved, in which exact version.

> **Status, 2026-12-25** — Deployed on the reference cluster. The Model Catalog offers the approved artifact, and `demo-registry` records it by digest. On a fresh cluster on 2026-12-28 the architect [confirmed](../../../../demos/enterprise-ai-platform/README.md#fresh-environment) that catalog, registry and running model name the same artifact.

## Architecture

OpenShift AI provides the catalog with Red Hat’s official sources. No source is added. Argo CD owns `demo-registry`, its PostgreSQL 16 database, the access for administrators and the list of approved models in [instance/](instance/).

**Registration** — [registered-models.yaml](instance/registered-models.yaml) names each approved model with its immutable image digest. The registry keeps its entries in its own database and has no Kubernetes resource for them, so the deployment [adds them](../../../../deployment/lib/platform/models.sh) through its API. It also creates the database credentials once. It first looks for exactly that artifact in the catalog. The catalog names images by tag, so the cluster asks Red Hat’s registry which digest is behind the tag. If the catalog does not offer the approved digest, the deployment stops and registers nothing. Otherwise it adds the missing model, version and artifact and records the catalog source. It never changes or deletes an entry.

This gives one traceable chain: catalog entry, registered version, artifact digest, [deployment](../../models/README.md) and the evaluation results in [MLflow](../mlflow/README.md).

The script reaches both services through a local port to their pods, so it needs an administrator of the project `rhoai-model-registries`.

## Dependencies

[OpenShift AI Core](../openshift-ai/README.md) and [platform access](../../cluster-configs/users-and-projects/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan platform-services
```

```bash
./deployment/deploy.sh apply platform-services
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-model-registry
```

The [shared validation](../../../../deployment/README.md#validate) checks the database and the registry. A [step of its own](../../../../deployment/lib/platform/models.sh) adds the catalog and whether every approved model is registered with its artifact, which only the registry itself knows. Then sign in as `ai-admin` and open the registry in the dashboard. `ai-developer` must not see it.

## Operations

- **Compare a candidate** — It stands in [candidates.yaml](overlays/candidate/candidates.yaml), which only the optional stage [prepare-candidate](../../../../deployment/README.md#compare-a-candidate) adds. A normal deployment therefore does not depend on it. The registration itself is the same, and it is no approval.
- **Approve a model** — Add it to [registered-models.yaml](instance/registered-models.yaml) with a digest, publish the change and deploy the stage again.
- **New artifact** — Give it a new version. A registered version never changes.
- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`, only reachable from this service. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Backup** — Take a volume snapshot of `data-demo-registry-database-0` with the class `csi-aws-vsc`.

## Recovery and removal

An interrupted deployment continues with the same command. Approved models can be registered again from Git. Entries that people added in the dashboard exist only in the database. The restore from a snapshot is untested.

If the registry assigns new numbers after a rebuild, deploy the stage of each model again, which renews the link. Argo CD never prunes the registry or its database. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-24

[platform-model-registry ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Registry | [Model registry API, 3.6](https://github.com/red-hat-data-services/model-registry-operator/tree/rhoai-3.6) | `v1beta1` with an external PostgreSQL database in [registry.yaml](instance/registry.yaml). | Live, 2026-12-25. The registry is available and answers. | Aligned |
| Access | [Model registry Operator, 3.6](https://github.com/red-hat-data-services/model-registry-operator/tree/rhoai-3.6) | The Operator creates the role `registry-user-demo-registry`. We bind it to `rhods-admins` only. | Live, 2026-12-28. The [walkthrough check](../../../../demos/enterprise-ai-platform/README.md#fresh-environment) with both users passed. | Aligned |
| Catalog | [Model Catalog API, 3.6](https://github.com/red-hat-data-services/model-registry/blob/rhoai-3.6/api/openapi/catalog.yaml) | Red Hat’s default sources. | Live, 2026-12-25. The catalog offers exactly the approved digest. | Aligned |

## Limitations

- OpenShift AI 3.6 links a llm-d deployment to its registered version only through labels. The registry keeps no serving record for it and does not stop anyone from archiving a version that is in use.
- The connection to the database is not encrypted. It uses a password and a network policy that admits only the registry.
