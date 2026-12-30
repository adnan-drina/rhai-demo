# Models-as-a-Service

Models-as-a-Service (MaaS) gives approved users a model through subscriptions, API keys and token limits. This component owns its database and proves that its shared rules work.

> **Status, 2026-12-26** — [Stage 07](../../ARCHITECTURE.md#deployment-stages) is deployed on the reference cluster, and the owner accepted it. The database runs with encryption on, and `maas-db-config` holds its connection. [Stage 08](../openshift-ai/README.md#models-as-a-service) turned MaaS on the same day. `maas-api` started with this database and created its tables. Its [functional test](#verify) passes since stage 10, on 2026-12-26. The same on a [fresh cluster](#fresh-environment) on 2026-12-28. There the gateway counted 7,204 tokens, four calls and one refusal for the developers, exactly what `ai-developer` had used. Two [defects of the product](#limitations) appeared that do not affect access or accounting.

## Architecture

Argo CD owns the namespace `maas-database` with one PostgreSQL 16 instance, and the namespace in which `maas-api` runs. See [instance/](instance/). `maas-api` keeps API keys there. OpenShift AI brings `maas-api` when [Core](../openshift-ai/README.md) turns MaaS on, but [no database](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass).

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

- **Output that is not counted** — If a client streams with the option `continuous_usage_stats`, OpenShift AI 3.6 counts only its input. It takes the first usage report of the answer, which comes before any output. Measured on 2026-12-26: a streamed answer with 59 input and 304 output tokens counted as 59. The same request without that option counted in full, with and without `include_usage`. The input always counts, so the limit still works, but such a client gets its output for free. Red Hat’s documentation does not mention it. GuideLLM sets the option, so the usage of the benchmarks shows their input only. The owner [accepted this](../../../../docs/decisions/0003-governed-model-access.md#exceptions-for-uncounted-usage) on 2026-12-28 under conditions.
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

## Profile acceptance

Run the [mandatory profile tests](../../ARCHITECTURE.md#acceptance). Use the [MaaS walkthrough](../../../../demos/models-as-a-service/README.md) to check the experience of both users. Reuse valid evidence and record the date, deployed revision and result. For historical evidence, see the [reference cluster](#reference-cluster) and [fresh environment](#fresh-environment).

**MCP Gateway** — A platform operator runs the functional test with three accounts. Check that the gateway refuses unauthorized access. Verify that [Secrets and other projects remain protected](../openshift-mcp-servers/README.md#verify).

```bash
./deployment/deploy.sh test --component platform-mcp-servers
```

Look for both results.

```text
PASS     The MCP Gateway refuses a caller without a token and an account outside the audience
PASS     It offers the tools of the virtual server, and one returns the published model to a permitted account
```

*Test result and [file](https://github.com/adnan-drina/rhai-demo/blob/05ce039/gitops/platform/components/openshift-mcp-servers/instance/gateway-extension.yaml) of 2026-12-29 at `05ce039`.*

| Who decides | What it checks |
| --- | --- |
| The gateway | Is the OpenShift token of the caller valid, and may this caller use the tools at all? |
| The selection | Which tools does an assistant see? |
| OpenShift | May this caller read this object? The same rules apply as with `oc`. |

| What to compare | [MaaS counter](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability) | What it can show |
| --- | --- | --- |
| Playground and API consumption in separate intervals | `authorized_hits` | Tokens by subscription and model |
| Successful requests | `authorized_calls` | Calls by subscription across models |
| The client’s HTTP 429 | `limited_calls` | A rise in refusals for the subscription |

Compare the change between readings. The benchmarks of the evaluators [count with their input only](#limitations), so compare ordinary requests. The client identifies who received HTTP 429. The counter identifies only the subscription.

**Usage isolation** — Check that `ai-developer` sees only personal usage. Compare with the provider’s row over the same period. Stop if another user’s records appear.

**Verify access separately.** A visible endpoint alone cannot prove who can call it. The evidence for [restricted access](../../models/README.md#model-lifecycle), metering and rollback had to be complete before the qualification.

1. Match the registry version, artifact digest and deployment identity to Foundation. Check the [gateway change](../../ARCHITECTURE.md#private-model-serving) from `openshift-ai-inference` to `maas-default-gateway`.
2. Verify `ModelsAsAServiceReady=True` and `Enforced=True` on the required authentication and token policies. Match each subscription with its matching authorization policy.
3. Compare the evaluator’s successful request with the refusals for an account outside every audience and for missing or invalid credentials. `ai-developer` was such an account until the promotion. Confirm that the former route no longer answers even for a previously authorized caller.

If one of these checks fails, stop and [close the access](../../models/model-publication/README.md#recovery-and-removal).

**Metering** — Review the evidence for developer requests. In OpenShift AI 3.6, [only Chat Completions enforces token limits](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference). Verify that `/v1/responses`, `/v1/messages` and every unmetered inference path are closed to consumers. If one is reachable, stop. If the Playground needs an unmetered path, keep it blocked, mark this step pending and use the metered API in step 8.

**Limits and recovery** — Use the [profile tests](../../ARCHITECTURE.md#acceptance) to check enforcement and recovery. Confirm the Playground debit before sending API traffic. Check the developer’s own limit separately with approval, using a bounded synthetic request and a retry. The check account has a different budget.

**Finish with the key** — In the Portal, open **API keys** and [revoke](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) the temporary key from step 7. The key leaves the active list, but the gateway remembers a valid key [for up to 60 seconds](../openshift-ai/README.md#maas-portal) and may still answer. After 90 seconds, as in our [functional test](#verify), run the application once more. *Expect* HTTP 401 or 403 and no model answer. The usage records stay. Always clear the key from the terminal.

```bash
unset MAAS_API_KEY
```

### Reference cluster

In the [baseline cost comparison](../../../../demos/models-as-a-service/media/qwen-cost.jpg) for December 26, the eight-user run cost about $3 per million output tokens. The maximum throughput run cost $1.49 and included 10 refusals.

**Playground usage before API traffic, 2026-12-28** — Over the same seven days, the Portal and OpenShift AI showed `ai-developer` one request, 349 tokens and no refusals. The cluster administrator saw that same row under **Developers** across three users. The developer saw no other user’s records. This was the Playground request in step 6.

**Developer API, 2026-12-28 at `0772e99`** — On the reference cluster, `ai-developer` created a temporary **Developers** key, discovered Qwen and received a streamed answer (552 tokens). A separate 6,136-token check exhausted the budget. The next request returned HTTP 429. The same key worked again 69 seconds later (27 tokens). After revocation and the cache wait, the same short request returned HTTP 403.

**Usage comparison** — The Portal’s 30-minute view showed four requests, one rate limited and 7K tokens. Three API calls succeeded, using 6,715 tokens. The provider’s seven-day view also included the earlier 349-token Playground call. It showed 7.06K tokens and four successful calls, with one refusal listed separately. The Developers counters confirmed 7,064 tokens, four authorized calls and one limited call. The two views cover different periods.

**Gateway transition, 2026-12-26 (CET)** — During the rollback at `c112f27`, Qwen was ready on the Foundation gateway while the MaaS model reference and both subscriptions reported **Failed**. The rollout team reported restored Foundation access, an empty HTTP 404 through MaaS and no model restart. After Qwen returned to MaaS at `198acb2`, the model reference was **Ready**, both subscriptions were **Active** and the gateway and model token policies reported `Enforced=True`. The GIF in step 1 shows the restricted candidate. Step 5 shows the later developer policy.

**Reference cluster evidence** — The visuals cover the period before and after promotion. Steps 10–12 passed their functional tests.

| Step | What the team recorded |
| --- | --- |
| 1 | Before the promotion. [Captured as ai-admin](../../../../demos/models-as-a-service/README.md#step-1--follow-qwen-from-private-inference-to-maas) on 2026-12-26 at `d997623`. One ready deployment, two subscriptions, one restricted policy and one listing in Demo sandbox. |
| 2 | [Captured as ai-admin](../../../../demos/models-as-a-service/README.md#step-2--measure-inference-performance) on 2026-12-28 at `0a092d2`. The 2026-12-26 MLflow runs show 50.43 and 311 output tokens per second. We repeated the eight-user run on the candidate on 2026-12-28. |
| 3 | [Captured as ai-admin](../../../../demos/models-as-a-service/README.md#step-3--evaluate-coding-capabilities) on 2026-12-28 at `0a092d2`. The 2026-12-26 run scored 42% and recorded 56 truncated answers. The later run at `medium` scored 46% on 2026-12-28. An estimated 22 of 50 problems hit the limit. |
| 4 | [The public commit](../../../../demos/models-as-a-service/README.md#step-4--review-the-decision-to-approve-and-publish-qwen), captured on 2026-12-28 without a login. The cost comparison was captured as ai-admin on the same day at `0a092d2`. The owner [approved Qwen for developer chat and demonstrations](../../models/qwen3-8-27b/README.md#promotion-decision) that day. Commit `3b206c0` published it. Only the reference cluster had the original MLflow tags. |
| 5 | [Captured as ai-admin](../../../../demos/models-as-a-service/README.md#step-5--govern-access-and-consumption) on 2026-12-28 after promotion. Two policies and three subscriptions. Verify enforcement separately. |
| 6 | [Captured as ai-developer](../../../../demos/models-as-a-service/README.md#step-6--explore-the-approved-model) on 2026-12-28 at `5ef3faf`. Only Demo sandbox and Model evaluation appeared. Created the Playground in Demo sandbox. Before API traffic, Developers went from no Qwen series to one call and 349 tokens, matching Response metrics. |
| 7 | [Captured as ai-developer](../../../../demos/models-as-a-service/README.md#step-7--discover-and-consume-ai-as-a-service) on 2026-12-28 at `5ef3faf`. One Ready model, one subscription, 6,000 tokens per minute and zero active keys. The developer created a key off screen at `0772e99`. |
| 8 | [Live response excerpt](../../../../demos/models-as-a-service/README.md#step-8--ask-qwen-from-an-application) at `0772e99`. The client reported 552 tokens. |
| 9 | [Developer Portal](../../../../demos/models-as-a-service/README.md#step-9--understand-usage-and-cost) at `0772e99`. Personal usage, limit recovery and key revocation confirmed. [Before promotion](../../../../demos/models-as-a-service/media/maas-usage.jpg), this developer had no usage. |
| 10 | [Captured as ai-admin](../../../../demos/models-as-a-service/README.md#step-10--compare-private-and-external-models) on 2026-12-29 at `9a00c9e`. The [automated account](../../models/external-models/README.md#verify) received an answer from each provider on 2026-12-28. The walkthrough covered discovery only. |
| 11 | [Captured as ai-developer](../../../../demos/models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) on 2026-12-29 at `577ed49`. Four tool calls, two answers that match the cluster, 35,228 tokens and no refusal. The session followed the [conditions of MCP-1](../openshift-mcp-servers/README.md#review-of-mcp-1), which the owner had approved. |
| 12 | [The virtual server in the public repository](../../../../demos/models-as-a-service/README.md#step-12--can-the-assistant-change-the-cluster), captured on 2026-12-29 at `05ce039` without a login. The functional test passed at the same commit. |

### Fresh environment

The publication, the usage logs and the Portal were deployed from Git on 2026-12-28 at `ec16f9c`, after the owner accepted the [Foundation](../../README.md#foundation-results). **The owner accepted this profile on 2026-12-28 at `d3514ad`.**

**Before the publication** — Artifact, serving configuration, images, hardware, audience and budget were [the same as approved](../../../../deployment/README.md#who-gets-access-at-stage-10), so no benchmark was repeated.

| Check | Result |
| --- | --- |
| Deployment | All 19 Applications Synced and Healthy. No check failed or stayed pending. |
| Both [mandatory tests](../../ARCHITECTURE.md#acceptance) | Passed right after the publication and again with the usage logs |
| Limit | After 3,536 tokens the check account got 429, and the same key worked again a minute later |
| Keys | The gateway refused a revoked key and an expired key |
| Former gateway | Returned 404 for Qwen |
| Subscription **Developers** | Active for `ai-developers` with 6,000 tokens a minute |
| Accounting | Prometheus counted the tokens for the subscription and the model |
| Usage records | Loki recorded the account, subscription, model and result. Each account saw only its own records. |
| MaaS Portal | The Portal redirected signed-out users to the login page. |

**Walkthrough as `ai-developer`** — An independent check on the second cluster confirmed the developer journey on 2026-12-28 at `65c2e82`.

| Step | Result |
| --- | --- |
| [6](../../../../demos/models-as-a-service/README.md#step-6--explore-the-approved-model), Playground | Shared Playground created in **Demo sandbox** with 5 GiB of storage. Qwen answered through **Developers** with 380 tokens. |
| [7](../../../../demos/models-as-a-service/README.md#step-7--discover-and-consume-ai-as-a-service), Portal | Found Qwen and the subscription with 6,000 tokens per minute. Created a temporary key. |
| [8](../../../../demos/models-as-a-service/README.md#step-8--ask-qwen-from-an-application), application | The streamed request succeeded with 655 tokens. |
| Limit | One request used 6,136 tokens. The next one got HTTP 429. |
| Recovery | The same key worked again after 66 seconds, with 33 tokens. |
| Revocation | HTTP 403, 90 seconds after the key was revoked |
| [9](../../../../demos/models-as-a-service/README.md#step-9--understand-usage-and-cost), usage | The gateway counted 7,204 tokens, four successful calls and one refusal. The developer’s Portal showed the same. |

Loki recorded all four requests and the refusal for `ai-developer`. In the same hours the check account used 3,590 tokens, which the developer’s Portal did not include.

**As `ai-admin`** — Checked on 2026-12-28 at `d3514ad`. In the dashboard, **Usage** over six hours showed 11K tokens, 20 requests and 13 refusals of both accounts. Filtered for `ai-developer`, it showed 7.2K tokens, four successful requests and one refusal. The Portal offered only Qwen with the subscription **Evaluators**, and **My Usage** was empty, because this account had sent nothing.

**Usage dashboard** — All panels failed when the data source [lost its login](../openshift-ai/README.md#login-of-the-page-usage). A manual repair restored the panels on 2026-12-28. On 2026-12-30 stage 09 repaired the login by itself on a new cluster. Open the page there to confirm that it shows data.

**Accepted limitations** — Cleanup of old API keys failed and `maas-api` produced no metrics of its own. Neither affected access, limits or accounting. See [MAAS-2 and MAAS-3](#limitations).
