# Models-as-a-Service

Models-as-a-Service (MaaS) gives approved users a model through subscriptions, API keys and token limits. This component owns its database and proves that its shared rules work.

> **Status, 2026-12-26** — [Stage 07](../../ARCHITECTURE.md#deployment-stages) is deployed on the reference cluster, and the owner accepted it. The database runs with encryption on, and `maas-db-config` holds its connection. [Stage 08](../openshift-ai/README.md#models-as-a-service) turned MaaS on the same day. `maas-api` started with this database and created its tables. Its [functional test](#verify) passes since stage 10, on 2026-12-26. The same on a [fresh cluster](../../../../demos/models-as-a-service/README.md#fresh-environment) on 2026-12-28. There the gateway counted 7,204 tokens, four calls and one refusal for the developers, exactly what `ai-developer` had used. Two [defects of the product](#limitations) appeared that do not affect access or accounting.

## Architecture

Argo CD owns the namespace `maas-database` with one PostgreSQL 16 instance, and the namespace in which `maas-api` will run. See [instance/](instance/). `maas-api` keeps API keys there. OpenShift AI brings `maas-api` when [Core](../openshift-ai/README.md) turns MaaS on, but [no database](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass).

- **A namespace of its own** — `maas-api` runs in `redhat-ai-gateway-infra`. OpenShift AI marks that namespace as generated, and [uninstalling the Operator deletes such namespaces](https://github.com/red-hat-data-services/rhods-operator/blob/rhoai-3.6/pkg/upgrade/uninstallation.go) with everything in them. The database would go with it.
- **Connection before MaaS** — MaaS [does not become ready without the Secret](https://github.com/red-hat-data-services/models-as-a-service/blob/rhoai-3.6/maas-controller/pkg/platform/tenantreconcile/prerequisites.go) `maas-db-config`. So this component creates `redhat-ai-gateway-infra` and the Secret first. OpenShift AI [accepts the existing namespace](https://github.com/red-hat-data-services/ai-gateway-operator/blob/rhoai-3.6/internal/controller/aigateway/aigateway_infra_rbac.go) and adds its labels, which stay out of Git.
- **Encrypted connection** — Red Hat’s connection string uses `sslmode=require`, so PostgreSQL serves a certificate that OpenShift issues for its service.
- **Reach** — A network policy admits only `maas-api`.

The [gateway of MaaS](../redhat-connectivity-link/README.md#architecture) belongs to Connectivity Link. Core alone activates MaaS.

**Shared rules** — OpenShift AI brings them when Core turns MaaS on, so this component declares none. The gateway [refuses every request](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) without a valid key, a matching policy and a subscription, and it allows no tokens for a model without a limit. It counts tokens per subscription and model. [Model publication](../../models/model-publication/README.md) adds who may use which model.

## Dependencies

No other component. The database uses the storage class `gp3-csi` of the cluster. [Stage 07](../../ARCHITECTURE.md#deployment-stages) follows the accepted Foundation.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan maas-infrastructure
```

```bash
./deployment/deploy.sh apply maas-infrastructure
```

The deployment also [creates the database credentials and the connection for `maas-api`](../../../../deployment/lib/platform/services.sh) once, because Git holds no credentials. It never overwrites either Secret.

## Verify

```bash
./deployment/deploy.sh validate --component platform-maas
```

The [shared validation](../../../../deployment/README.md#validate) checks that the database runs. A [step of its own](../../../../deployment/lib/platform/services.sh) checks that the credentials are complete and that `maas-api` gets the same ones. Neither says anything about MaaS itself. [Core](../openshift-ai/README.md#after-stage-08) has those checks.

Since stage 10 the [functional test](../../../../deployment/tests/functional/platform-maas.sh) proves the shared rules with the first published model. It calls the public address with the account `model-checks` and shows that:

- a missing and an invalid key are refused
- an account gets no key for the subscription of others
- one key goes through its whole life:
  1. A new key gets a visible answer.
  2. The request after the limit gets `429`, and the key works again after a minute.
  3. Prometheus attributes the tokens to the subscription and the model.
  4. Once revoked, the same key is refused within 90 seconds. The gateway [remembers a valid key](../openshift-ai/README.md) for up to 60.

It takes about three minutes, because it waits for the budget to return and for the gateway to forget the key, and needs a running GPU.

```bash
./deployment/deploy.sh test --component platform-maas
```

## Operations

- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`. Its password was generated once and stays the same on every rerun.
- **Certificate** — OpenShift renews it in the Secret `maas-database-tls`. PostgreSQL reads the new one after a restart.
- **Password** — It stands in two Secrets, `maas-database` and `maas-db-config`. Change both together and restart `maas-api`. The deployment stops if they differ.
- **Backup** — Snapshot `data-maas-database-0`. Losing the database invalidates every API key.

## Recovery and removal

An interrupted deployment continues with the same command. If `redhat-ai-gateway-infra` was deleted, Argo CD creates it again and the next deployment restores the Secret from the credentials. The restore from a snapshot is untested.

If the two Secrets do not match, or `maas-database` is incomplete or gone while its connection or data remains, the deployment stops and creates nothing. Find out what happened first. `maas-db-config` holds the user, password and database in its URL, so a person can restore `maas-database` from it, and the other way round. The deployment marks the volume with `rhai-demo/credentials` once the database has credentials, and never creates new ones for a marked or restored volume.

Argo CD never prunes the namespace or the database. Removal needs owner approval and must follow the removal of MaaS from Core.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-25

[platform-maas ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| PostgreSQL | [Infrastructure requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Version 14 or later, provided by us. The same pinned PostgreSQL 16 image as the other databases, in [database.yaml](instance/database.yaml). | Live, 2026-12-25 at `68fe640`. PostgreSQL 16.16 runs with its 10 GiB volume. | Aligned |
| Encryption | [Database Secret](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | `sslmode=require`, with a certificate from OpenShift in [database-options.yaml](instance/database-options.yaml). | Live, 2026-12-25. The server reports `ssl = on`, and in stage 08 `maas-api` connected with TLS 1.3. | Aligned |
| Connection of `maas-api` | [Database Secret](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | `maas-db-config` in `redhat-ai-gateway-infra` holds `DB_CONNECTION_URL`. Red Hat needs no restart if it exists before MaaS is turned on, so stage 07 creates it. The owner approved that order on 2026-12-25. | Live, 2026-12-25. The Secret matches the credentials. In stage 08 `maas-api` started with it, created its tables and needed no restart. | Aligned |
| Authentication and limits | [Usage reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) and [known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | The policies of the product, unchanged. A missing or unenforced policy blocks access. | Live, 2026-12-26 at `d997623`. A missing, invalid or revoked key is refused. After 3,578 tokens the next request got 429, and the same key worked again after the window. | Aligned |
| Usage by subscription and model | [Metrics](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability) | User names are off in these counters. Stage 09 records them in the [usage logs](../openshift-ai/README.md#usage-dashboards). | Live, 2026-12-26. Six answers with 4,282 tokens and eight refusals, all under the subscription `platform-checks`. The names in Prometheus are `authorized_hits`, `authorized_calls` and `limited_calls`, without the `_total` of the guide. | Aligned |

## Limitations

- **Output that is not counted** — If a client streams with the option `continuous_usage_stats`, OpenShift AI 3.6 counts only its input. It takes the first usage report of the answer, which comes before any output. Measured on 2026-12-26: a streamed answer with 59 input and 304 output tokens counted as 59. The same request without that option counted in full, with and without `include_usage`. The input always counts, so the limit still works, but such a client gets its output for free. Red Hat’s documentation does not mention it. GuideLLM sets the option, so the usage of the benchmarks shows their input only. The owner [accepted this](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) on 2026-12-28 under conditions.
- **Other API formats** — In 3.6 `/v1/messages` and `/v1/responses` [bypass token counting](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes), and governing embedding models is a Technology Preview. Prove usage and throttling for each further endpoint before anyone uses it, also for Enterprise Data.
- **A restart resets the token budgets** — Limitador keeps its counters in memory, because its resource sets no `storage`. After every restart of the environment or of Limitador, each budget starts at zero, also those for 24 hours and those of the [external models](../../models/external-models/README.md#limitations). Read on the cluster on 2026-12-29. The usage dashboards keep their records. Limitador can use a disk or Redis instead, but the demo does not need that.
- One instance without replication, like every database of this demo.
- `sslmode=require` encrypts but does not check who answers. The network policy limits who can connect.
- The counters in Prometheus name no user. Calls and refusals name the subscription and the route, and only tokens also name the model. The [usage dashboards](../openshift-ai/README.md#usage-dashboards) of stage 09 add the user.
- **MAAS-2, the cleanup of API keys fails** — OpenShift AI 3.6.0 creates the CronJob `maas-api-key-cleanup` in `redhat-ai-gateway-infra`, and every run fails. Found on a fresh cluster on 2026-12-28.
  - **Cause** — The job calls `https://maas-api:8443`, but the certificate holds only the names that end in `.svc` and `.svc.cluster.local`. `curl` ends with code 60, for a certificate that it does not trust. With the full name, the same certificate is accepted.
  - **Effect** — Expired short-lived keys and keys past their retention of 90 days stay in the database as records. **Access is not affected.** By the [3.6 source](https://github.com/red-hat-data-services/models-as-a-service/blob/rhoai-3.6/maas-api/internal/api_keys/store_postgres.go), `maas-api` compares date and status whenever it checks a key. Live, with the job failing: a key for one minute answered before its end and got 403 eleven seconds after it, and the [functional test](#verify) saw a revoked key refused.
  - **Correction** — None that we could set was found. OpenShift AI owns the job and offers no setting for its address. The [upstream source](https://github.com/opendatahub-io/models-as-a-service/pull/1887) uses the full name since 2026-11-25. We change nothing and add no job of our own. In a demonstration the leftover records do no harm.
- **MAAS-3, no metrics from `maas-api` itself** — OpenShift AI 3.6.0 creates the ServiceMonitor `maas-api-metrics` with a token from a file. Both possible collectors refuse that, on purpose: the monitoring for user projects of OpenShift, and the collector of OpenShift AI. `maas-controller-metrics` has the same problem. Found on 2026-12-28.
  - **Missing** — The four [documented](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability) metrics that begin with `maas_api_`: requests, their duration, key checks and new keys. No dashboard and no alert on the cluster uses them.
  - **Not affected** — Tokens and refusals by subscription come from Limitador through a monitor of its own and arrive. The [usage dashboards](../openshift-ai/README.md#usage-dashboards) read request logs from Loki.
  - **Correction** — The [upstream change](https://github.com/opendatahub-io/models-as-a-service/pull/1818) is still open. It adds a ServiceAccount, a token that does not expire and further permissions. The owner accepted the gap on 2026-12-28, so we add no monitor of our own and wait for the product. Allowing files for all monitors would weaken the cluster and is no option.
