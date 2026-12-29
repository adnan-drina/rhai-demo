# OpenShift MCP servers

Gives assistants tools to inspect the cluster through the Model Context Protocol (MCP). It runs Red Hat’s MCP server for OpenShift for two kinds of users: Playgrounds in Gen AI Studio, and assistants that act for a signed-in user, which come through an MCP Gateway or need an [exception](#limitations-of-the-mcp-gateway).

> **Status, 2026-12-26** — Deployed on the reference cluster, and the [functional test](#verify) passed. The owner approved it without an [MCP Gateway](#limitations). The catalog and the registry work in the browser.

> **MCP Gateway, 2026-12-28** — Deployed at `cb58fa9` on the fresh environment with its server OpenShift-MCP-ReadOnly. The [functional test](#verify) passed, and it works [without guardrails](#mcp-gateway-for-assistants). The owner approved both the gateway and its Technology Preview in OpenShift AI. OpenShift Lightspeed uses it since 2026-12-29. The two older servers and [MCP-1](#limitations) stay as they are.

> **Direct access for Lightspeed, 2026-12-29** — The owner approved that OpenShift Lightspeed calls OpenShift-MCP-ReadOnly directly, with three more tools for metrics, under the exception [MCP-4](#limitations-of-the-mcp-gateway). Deployed on that day at `05ce039`. The server restarted by itself with the new configuration and offers nine tools, and the [functional test](#verify) passed. The gateway still offers its six tools. The log named missing permissions as the reason for the refusals through the gateway. On the same day AI Ops tested charts in Lightspeed as `ai-admin` with the private Qwen. Five questions gave five charts, so the token of the person reaches Thanos. One chart showed twice the real memory, because Qwen had written a wrong query. So check the query behind a chart before you rely on it. Two people with different permissions have not been compared yet.

> **Demo sandbox, 2026-12-29** — The owner decided to offer both servers for Gen AI Studio in **Demo sandbox**, and no longer in **Private models**. That gives developers access to them. The project **MCP servers** lists both too, for administrators. Deployed on that day, last at `9a00c9e`, and the [functional test](#verify) and the [network check](#network-and-dashboard) passed. `ai-admin` confirmed both projects in the browser. `ai-developer` found both servers in **Demo sandbox** and cannot open **Private models**.

## Architecture

### Servers for Gen AI Studio

| | OpenShift-MCP | OpenShift-MCP-ReadWrite |
| --- | --- | --- |
| Purpose | Inspection and troubleshooting | Authorized changes |
| Resource | [openshift-mcp](instance/openshift-mcp.yaml) | [openshift-mcp-readwrite](instance/openshift-mcp-readwrite.yaml) |
| Acts as | Its own [service account](instance/inspector.yaml) | The caller, whose OpenShift token it hands on |
| May | List and read what the Roles `rhai-demo-model-inspector` name, one in each project | What OpenShift allows the caller |
| Tools | [Five](instance/openshift-mcp-config.yaml), for resources, pods and events | [The core toolset](instance/openshift-mcp-readwrite-config.yaml) without destructive tools. In version 1.1.0 that leaves [13 tools, all for reading](#limitations). |
| Secrets | Refused by the server, and not in its Roles | Refused by the server, whoever asks |
| Without a token | Answers whoever reaches it from `demo-sandbox` | 401 |
| Reached from | Playgrounds in `demo-sandbox`, where administrators and developers work | The same |
| Registered in | `demo-sandbox` for use, `mcp-servers` for administrators to look up | The same |

**One image, two configurations** — Both run version 1.1.0 of the entry `com.redhat/openshift-mcp-server` in Red Hat’s MCP Catalog, pinned by digest. Red Hat’s [container catalog](https://catalog.redhat.com) lists the image as generally available, and the server is [generally available in OpenShift 5.0](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/whats_new-rn_ocp_release_notes_new_features).

**What the read-only server shows to developers** — It asks callers for no token. Whoever may work in `demo-sandbox` therefore reads what its account reads, even where OpenShift refuses that person: the private and external models, who may use them with which budget, and events. The owner accepted this on 2026-12-29. Three things limit it:

1. **Network** — Its policy admits the operator that checks it, Gen AI Studio, which lists its tools, and pods in `demo-sandbox` with the label of a Playground. Developers can create such a pod.
2. **Registry** — MLflow keeps one registry for each project and asks for permission. Gen AI Studio finds a server only in a project whose Playgrounds the signed-in user may list, and this one is registered in `demo-sandbox` and in `mcp-servers`, which only administrators can open.
3. **Roles** — Its account reads models, their access, pods and events in three projects. It reads no Secret and no log, and nothing else in the cluster.

**How the read-write server stays harmless** — Its account has no permission. It refuses a request without a token and never replaces a token by its own identity. The API of the cluster checks each token and applies the permissions of its owner.

**Risk in Demo sandbox** — A caller sends this server an OpenShift token. Whoever can change a registry entry can point it at another address and collect such tokens, and developers can change every entry of `demo-sandbox`. The owner accepted this for the demo on 2026-12-29. So only demo accounts with few permissions enter a token there, and [never an administrator](#operations).

**Why two projects list them** — People use the servers in `demo-sandbox`. The project `mcp-servers` is the inventory of what the Platform runs. Administrators have the role `view` there, so they can read an entry and not change it, and developers cannot open the project. Compare an address in `demo-sandbox` with it if in doubt. No Playground exists in `mcp-servers`, and `ai-admin` cannot create one. The server behind the gateway is in no registry, because the dashboard cannot reach it.

**Models follow the subscription, servers follow the project** — Gen AI Studio lists registered servers for the selected project. It lists the models of Models-as-a-Service by the subscriptions of the user, in every project, as the [3.6 source](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/packages/gen-ai/bff/internal/api/aaa_models_handler.go) says. OpenShift AI 3.6 has no setting that limits those models to a project.

### MCP Gateway for assistants

An assistant calls the tools for the person who asks. It passes that person’s OpenShift token on, and OpenShift decides about every call. The gateway is the shared entry for this. [OpenShift Lightspeed](../../../solutions/ai-ops/README.md) calls the same server [directly](#direct-access-for-openshift-lightspeed), because the gateway drops what its charts need.

| Part | What it does |
| --- | --- |
| [Gateway](instance/gateway.yaml) `mcp-gateway` | HTTPS inside the cluster, apart from the gateways for models. No load balancer, no Route. |
| [AuthPolicy](instance/gateway-access.yaml) `mcp-gateway` | Admits a caller whose OpenShift token is valid and who may `get` the server in `mcp-servers`. That is `rhods-admins` and cluster administrators. |
| [MCPGatewayExtension](instance/gateway-extension.yaml) `mcp-gateway` | Lets Connectivity Link run the broker that collects the tools and passes the calls on |
| [MCPServer](instance/openshift-mcp-readonly.yaml) `openshift-mcp-readonly` | Reads with the token of the caller. Its own account has no permission. |
| [MCPVirtualServer](instance/gateway-extension.yaml) `lightspeed` | The selection of tools that a caller of the gateway sees. Its name comes from its first consumer. |

**What a caller needs to know**

| Setting | Value |
| --- | --- |
| Address | `https://mcp-gateway-openshift-default.openshift-ingress.svc/mcp`, with a certificate from OpenShift’s own issuer for services |
| Header `Authorization` | `Bearer` and the OpenShift token of the user |
| Header `X-Mcp-Virtualserver` | `mcp-servers/lightspeed` |
| Tools | `openshift_resources_list`, `openshift_resources_get`, `openshift_pods_list_in_namespace`, `openshift_pods_get`, `openshift_pods_log`, `openshift_events_list` |

- **Three layers decide** — The gateway checks who may enter. The [configuration of the server](instance/openshift-mcp-readonly-config.yaml) offers only reading tools and refuses Secrets to everyone. OpenShift applies the permissions of the caller to each request.
- **Marked as reading** — The six tools carry `readOnlyHint: true`, as the AI Ops team read through the gateway on 2026-12-28. The mark is a statement of the server and no protection.
- **The virtual server is no permission** — It selects what is listed. A caller can still name a tool that is not in the list. So the server itself must never offer more than any caller may use. The three tools for metrics are such unlisted tools. They answer only to a caller who may read the metrics of the cluster in OpenShift.
- **Native registration** — `spec.gateway` of the server names the provider `kuadrant`. The MCP Lifecycle Operator then creates the route and the registration, and nobody edits them.
- **One listener without a host name** — Red Hat’s example uses a wildcard host name, which needs a certificate that OpenShift does not issue for services. This listener takes both names of its service instead, as our two gateways for models do. The broker answers under the short name and the server under the long one. A second server behind this gateway therefore needs a wildcard certificate first.
- **Trust in its own certificate** — For the present version of the protocol the gateway calls itself to open a session. A [step](../../../../deployment/lib/platform/mcp.sh) copies the issuer from OpenShift’s ConfigMap into the Secret `mcp-gateway-ca`, because the gateway reads only a Secret. It holds a public certificate and no key.
- **Not in the registry** — Gen AI Studio does not offer this server, so the registry has no entry for it.
- **No guardrails** — Red Hat’s configuration guide calls them optional, while the release notes describe a dependency of the dashboard. We declare the server in Git and use none. On 2026-12-28 the server registered itself and answered through the gateway without them.

### Direct access for OpenShift Lightspeed

Lightspeed draws a chart when the description of a tool names it in the metadata `olsUi`. The MCP Gateway [drops that metadata](https://github.com/Kuadrant/mcp-gateway/issues/1765) when it lists the tools. So Lightspeed calls the server itself, and the registration at the gateway stays.

| Setting | Value |
| --- | --- |
| Address | `http://openshift-mcp-readonly.mcp-servers.svc.cluster.local:8080/mcp` |
| Header `Authorization` | `Bearer` and the OpenShift token of the person who asks |
| Tools | The six reading tools without the prefix `openshift_`, and `list_metrics`, `execute_range_query` and `show_timeseries` |
| Metrics | Thanos of OpenShift, which asks for the role `cluster-monitoring-view`. Among people, only `rhods-admins` and cluster administrators have it. |
| Admitted by the network policy | The service pods of Lightspeed in `openshift-lightspeed`, besides the gateway and the operator |

- **Who checks the caller** — Lightspeed answers only people with its own role, which `rhods-admins` have, and it checks their token. OpenShift and Thanos check the token again with each call. The server itself asks for none, because the gateway lists the tools without one and the MCP Lifecycle Operator offers no setting for a credential. A call without a token has the permissions of the server’s account, which has none, and Thanos gets no token at all.
- **The connection to Thanos is checked** — The server trusts the issuer of OpenShift through the CA in its pod. Release 1.1 refuses to skip that check.
- **Limits for queries** — All default guardrails of the toolset stay on. They refuse queries without a selection and metrics with too many series.
- **What charts need besides** — The [console plugin and the data source](../../cluster-configs/monitoring/README.md) of the Platform.

### What both share

**Shared parts** — `platform-rhoai-core` turns on the MCP Lifecycle Operator, the MCP Catalog and the MCP Registry in its [AI hub overlay](../openshift-ai/README.md#mcp-servers). [MLflow](../mlflow/README.md) stores the registry. This component brings the servers and their entries. Assistants that use them belong to a [solution](../../../README.md#solutions).

**Why a step registers them** — The registry is a database, and OpenShift AI has no resource for an entry. The annotation `rhai-demo/registered-in` names the projects of a server. A small [step](../../../../deployment/lib/platform/mcp.sh) creates a missing entry and changes no existing one. The older ConfigMap `gen-ai-aa-mcp-servers` would show each server to everyone, so we do not use it.

## Dependencies

[OpenShift AI Core](../openshift-ai/README.md) with the MCP Lifecycle Operator, [Connectivity Link](../redhat-connectivity-link/README.md) with the class `openshift-default` and TLS for Authorino, [MLflow](../mlflow/README.md), and the projects `private-models`, `models-as-a-service` and `demo-sandbox`. No GPU and no model. No model and no subscription depends on this component. [External models](../../models/external-models/README.md) neither need it nor are reachable through it.

## Deploy

It joins the profile Models-as-a-Service in [stage 09](../../ARCHITECTURE.md#deployment-stages). [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan models-as-a-service
```

```bash
./deployment/deploy.sh apply models-as-a-service
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-mcp-servers
```

The [step](../../../../deployment/lib/platform/mcp.sh) adds whether the gateway enforces its policy, knows its server and has no address outside the cluster, and whether each registry entry still leads to our server. `Verified` with the reason `AuthSkipped` is normal for the read-write server, because the operator has no token.

The [functional test](../../../../deployment/tests/functional/platform-mcp-servers.sh) uses short tokens of three restricted accounts and never your own. It shows:

- **Tools** — Each server and the virtual server offer what Git selects, and no tool behind them changes anything.
- **Permitted reads** — Each server and the gateway return the published model to an account that may read it.
- **Refusals by code** — The read-write server refuses a caller without a token (401). The gateway refuses one too (401), and an account outside the audience (403).
- **Refusals by permission** — OpenShift confirms that the accounts may not read Secrets, another project or, for two of them, the models. Requests for these through the servers return an error and no data. The same request succeeds for the permitted account, so each server uses the permissions of its caller.

A tool reports every problem as an error without a code. If it gives neither data nor such an error, the test stays pending.

```bash
./deployment/deploy.sh test --component platform-mcp-servers
```

### Verify the refusals by hand

After the first deployment and after each change of the permissions or the server. The test asks about its own accounts only. These commands only read, and need a cluster administrator.

1. Ask OpenShift who else has the permissions.

   ```bash
   oc adm policy who-can list pods -n demo-sandbox
   ```

   ```bash
   oc adm policy who-can list secrets -n private-models
   ```

   *Expect* no account of `mcp-servers` in either list.
2. Compare `denied_resources` in the configurations in [instance/](instance/). It blocks Secrets in the server itself, also for a caller who may read them.
3. If a test result is unclear, read the reason in the log of the server. Do not copy it elsewhere, because it can name private resources.

**Evidence, 2026-12-26** — The three lists were as expected, and both configurations block Secrets.

**Evidence, 2026-12-28, fresh environment** — After the test, the log of each server named missing permissions as the reason for the refusals. No account of `mcp-servers` may read Secrets in `private-models` or `demo-sandbox`, or pods in `demo-sandbox`.

**Evidence, 2026-12-29 at `9a00c9e`** — The functional test passed, and each unclear refusal has a cause:

| Asked for | Cause |
| --- | --- |
| Another project, or a permitted project by an account without permission | The log of the server names missing permissions |
| An invalid token at the read-write server | The log names a failed authentication |
| A tool outside the virtual server | The log of the gateway shows the call without a server behind it |
| Secrets | No request to OpenShift appears in the log, which fits the block in the configuration. No account of `mcp-servers` may read Secrets in `private-models` or `demo-sandbox` either. |

**With the token of a person** — Do this once after the direct access is deployed. Ask Lightspeed the same question as `ai-admin` and as an administrator with more permissions. *Expect* that each sees what `oc` shows to that person. The [log of the server](#operations) names the reason of a refusal.

### Network and dashboard

The test uses a forwarded port, which passes the network policies. Check those once from a pod in `demo-sandbox` with the label `app: ogx`, which Playgrounds carry. *Expect* an answer from `openshift-mcp`, 401 from `openshift-mcp-readwrite` and from the gateway, and a timeout for `openshift-mcp-readonly` and the broker on port 8080. From `private-models`, *expect* a timeout for each server.

**Evidence, 2026-12-29** — A temporary pod in each project got exactly that. After the last deployment of that day, the registries of `demo-sandbox` and `mcp-servers` list both servers, and those of `private-models`, `model-evaluation` and `external-models` list none.

**Evidence, 2026-12-28, fresh environment** — Before the servers moved to `demo-sandbox`, a temporary pod there got four timeouts, and 401 from the gateway. The gateway has no address outside the cluster. Reading the log of a pod through the gateway was not tried. Neither were two users with different permissions. That is still open. On 2026-12-29 the log of the gateway showed 28 calls of Lightspeed with the token of a user, which [it cannot name](#limitations-of-the-mcp-gateway).

**Evidence, 2026-12-26** — The functional test passed. OpenShift confirmed that `ai-developer` cannot read or change the registry of `private-models`, but can change the one of `demo-sandbox`. Gen AI Studio [lists servers](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/packages/gen-ai/bff/internal/api/middleware.go) only to callers who may list the Playgrounds of the project. It answered 403 at its public address to an account without that permission, and `ai-developer` lacks it in `private-models`. Before the restriction, a temporary pod in `demo-sandbox` got a timeout from `openshift-mcp` and 401 from `openshift-mcp-readwrite`. Repeat that after the deployment. The assistant’s kinds of requests for models, access and events returned results. In the browser, `ai-admin` found both servers in the registry of `private-models` and in Gen AI Studio. There the read-write server shows **Token Required**, as intended, and the read-only one ends in **Error**.

## Operations

- **Use them** — Open **Gen AI studio → AI asset endpoints → MCP servers** in the project, then choose the server in a Playground. The [Ops Assistant](../../../../demos/models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) shows how.
- **Token for the read-write server** — Gen AI Studio asks each user for a token and keeps it for the session. Use a token of a restricted account. Enter it only while the validation reports the entry as registered, because developers can change its address. Never use the token of `ai-admin` or of a cluster administrator.
- **Offer a server in another project** — Add the project to the annotation and to the network policy. That needs approval of the owner. Deploying removes no old entry, so [delete](#recovery-and-removal) one that is no longer wanted.
- **Look into a refused call** — `oc logs deployment/openshift-mcp-readonly -n mcp-servers`. A refusal by OpenShift names the account, the verb and the resource.
- **New certificate issuer** — When OpenShift renews the issuer of its service certificates, deploy the stage again, so that the gateway trusts the new one. The step replaces the copy.
- **Change the gateway in Git only** — Saving the server in the dashboard uses an older version of the resource, which knows no `spec.gateway` and would remove the registration.
- **Upgrade** — Compare the catalog entry, change both digests and `MCP_VERSION` in the step together, then run the test. The tools and their names can change.

## Recovery and removal

**Repair an entry** — Delete the entry in the registry of the project and deploy the stage again. The registry refuses to delete an active version. Mark the version as deprecated first, then delete the version and at last the entry.

**After a move to another project** — Deploying again removes no old entry, and the validation checks only the entries that Git wants. Delete the old one by hand, with approval of the owner. On 2026-12-29 both entries in `private-models` were deleted that way. A fresh environment never gets them.

**Stop a server** — Set `runtime.replicas` to 0 in Git. Argo CD [never prunes](../../../../deployment/README.md), so removing a file stops nothing.

**Remove the component** — Not tested yet. Remove it from Git with approval, delete the registry entries, then the `MCPVirtualServer`, the three `MCPServer` resources, the `MCPGatewayExtension`, the policy, the grant and the gateway `mcp-gateway` in `openshift-ingress`, and the Roles and RoleBindings `rhai-demo-model-inspector` in `private-models` and `models-as-a-service`. Those in `external-models` belong to [external models](../../models/external-models/README.md#recovery-and-removal). Take them out of Git there, or leave them, because they have no effect without this server. The namespace has to be deleted on purpose.

> **First use with a model, 2026-12-29** — `ai-developer` asked Qwen two questions in a Playground of **Demo sandbox**, at `577ed49` and under the [conditions of MCP-1](#review-of-mcp-1). Qwen called two tools for each, for the first one `resources_list` and `pods_list_in_namespace`. A comparison with the cluster found no wrong statement in either answer. They used 18,745 and 16,483 tokens of **Coding assistants**, and none was refused. See [step 11](../../../../demos/models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) of the MaaS walkthrough.

## Product alignment

**OpenShift AI 3.6, MCP server for Red Hat OpenShift 1.1** · Documentation reviewed 2026-12-26

[platform-mcp-servers ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Lifecycle | [Deploy and manage MCP servers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers) | `mcp.x-k8s.io/v1beta1`, declared in Git instead of the dashboard. The operator is generally available for this. | `Accepted`, `Available` and `Verified` are true | Observed on 2026-12-26 |
| Gateway for this server | The same page | Red Hat asks for a ready MCP Gateway. See [MCP-1](#limitations). | Approved by the owner on 2026-12-26 | Deviation MCP-1 |
| Configuration | [Upstream reference of release 1.1](https://github.com/openshift/openshift-mcp-server/blob/release-1.1/docs/configuration.md) | Keys as documented for that release | Functional test | Passed on 2026-12-26 |
| MCP Gateway | [Registration by the MCP Lifecycle Operator](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers), the [listener](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_config_mcp_gateway_listener) and the [reference](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/reference-ref_mcp_gateway_install_gateway_ext_api) of Connectivity Link | Connectivity Link 1.5 supports the gateway. Its integration into OpenShift AI is a Technology Preview, approved by the owner on 2026-12-28. The Operator never writes a status for `MCPVirtualServer`, so only the functional test shows that it works. | Functional test, then a question in Lightspeed | Functional test passed on 2026-12-28 |
| Metrics for charts | [Charts in Lightspeed](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-generate_and_save_perses_charts_to_analyze_performance) and the [upstream reference of the toolset](https://github.com/openshift/openshift-mcp-server/blob/release-1.1/docs/observability/metrics.md) | Charts need Cluster Observability 1.5 or later. The status of the toolset is [unclear](#limitations-of-the-mcp-gateway). Exception MCP-4. | Live, 2026-12-29, tested by AI Ops. Charts of the memory of two pods appeared in Lightspeed as `ai-admin`, and one was saved to a dashboard. The first matched the console. Later the same words gave a chart without the sum for each pod, and one of five charts counted the memory twice. The server and the connection work, the queries of the model need a check. Compare a person with fewer rights. | Works, comparison pending |
| Registry and discovery | [Dashboard options](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) | Technology Previews, approved by the owner for the Catalog, the Registry and discovery on 2026-12-26 | Both users find both servers in `demo-sandbox`, `ai-admin` finds them in `mcp-servers` too, and no other project lists one | Both users confirmed it on 2026-12-29. |

## Limitations

- **MCP-1 · No MCP Gateway** — Red Hat’s procedure names a ready [MCP Gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers) as a prerequisite for this one server, and the [release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) ask for guardrails on it, so that tool calls are filtered. The dashboard blocks the deployment without it. A declared `MCPServer` works without a gateway, but departs from that guidance. *Risk* — Nothing filters what a tool returns before a model reads it. *Mitigation* — No destructive tools, no Secrets, narrow permissions, internal addresses only and no connection to an external model. *Approval* — The owner accepted this on 2026-12-26 for the demo. The [first use with a model](#review-of-mcp-1) was approved on 2026-12-29. *Review again* before another consumer uses the servers, before any tool may write, and at every upgrade of OpenShift AI, Connectivity Link or the MCP server. *Remove when* a gateway is approved, or Red Hat drops the requirement.

### Review of MCP-1

Due before the first session with a model. Reviewed on 2026-12-26 against the installed configuration. **The owner approved the exception on 2026-12-29 for step 11 of the MaaS walkthrough, under the conditions below.** On the same day the owner had opened both servers to developers in `demo-sandbox`.

| Question | Finding |
| --- | --- |
| What can reach the model? | Names, conditions, access rules, budgets and events of three projects. No Secret, no log and no prompt of a user. |
| Who could plant an instruction in it? | Whoever writes a resource or causes an event there. Developers can do neither. Messages of external services can appear in a condition or an event. |
| What could a misled model do? | Call the same five reading tools again, or give a wrong answer. It has no tool that changes anything, and it cannot send data out. |
| Would a gateway close the gap? | Not by itself. It adds one address, permissions for each tool and a record of the calls. Only guardrails read the content of a result, and they are another service. |
| What would it cost now? | A gateway listener and an extension for two servers with few users. Its integration into OpenShift AI is a Technology Preview, and the release notes list a controller that runs out of memory. |

*Approved* — For [step 11](../../../../demos/models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) of the MaaS walkthrough, under these conditions:

- the private Qwen only, and never an external model
- the server OpenShift-MCP only, with its five reading tools
- in `demo-sandbox` only, where the owner offers the servers since 2026-12-29
- for `ai-developer` and `ai-admin`. The developer uses the existing subscription **Coding assistants** with 200,000 tokens a minute. The owner raised it from 60,000 later that day.
- a person reviews every proposed remediation

Ask again before one of them changes, before a second consumer, and at every upgrade.

### Limitations of the MCP Gateway

- **MCP-1 stays open** — The gateway stands in front of the new server only. Close MCP-1 once it has proven itself and the two older servers are behind it or gone.
- **Plain HTTP on the last stretch** — The gateway takes the token over HTTPS and hands it to the server over HTTP on port 8080, inside the cluster network. The MCP Lifecycle Operator creates that route and offers no TLS for it. Only the gateway, its broker, the operator and Lightspeed may reach the server. See the [same limitation](#further-limitations) of the read-write server.
- **No user in the log of the gateway** — An OpenShift token is not a JSON Web Token, so the gateway cannot name the user. The audit log of OpenShift does.
- **MCP-4 · Lightspeed bypasses the gateway** — Approved by the owner on 2026-12-29. Red Hat documents [Lightspeed behind an MCP gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-connect_openshift_lightspeed_to_an_mcp_gateway), and charts do not work that way today. *Covers* — OpenShift Lightspeed only, the server OpenShift-MCP-ReadOnly only, for `rhods-admins`, with the private Qwen and never an external model, and nine reading tools. *Accepted* — The token of the person crosses the cluster network over HTTP, as it does behind the gateway. Red Hat [documents the same](https://docs.redhat.com/en/documentation/red_hat_advanced_cluster_management_for_kubernetes/5.0/integrate-enable_acm_mcp_lightspeed_2) for another MCP server. The gateway neither checks nor records these calls. Metrics show the names of Secrets, never their contents, and the toolset has no setting to hide single metrics. The same people see those names in the console. *Ask again* before one of these limits changes, before another assistant calls a server directly, and at every upgrade. *Ends when* a supported release of the gateway keeps the metadata and a chart works through it. Lightspeed then goes back to the gateway.
- **No assistant behind the gateway** — Once Lightspeed calls the server directly, only the functional test uses the gateway. It stays as the shared entry for the next assistant.
- **Metrics are a preview** — The support status of the toolset for our release is unclear. The [4.22 documentation](https://docs.redhat.com/en/documentation/openshift_container_platform/4.22/integrate-ai_app_mcp_server_install_helm) lists the toolset `metrics` as a Technology Preview. In 5.0 the server is generally available, and the release notes name the toolset neither among the new ones nor among those that stay a preview. We treat it as a preview until Red Hat states otherwise. The owner approved it that way on 2026-12-29, for charts in Lightspeed.
- **Could replace both older servers** — The new server reads what they read, with the permissions of the caller, and the read-write one [changes nothing today](#further-limitations). Decide after the first sessions through the gateway. Gen AI Studio would then need a way to send the token of its user through the gateway, which is not tested.

### Further limitations

- **Plain HTTP inside the cluster** — The servers speak HTTP on port 8080, as the catalog entry sets them up. The token for the read-write server therefore crosses the internal network unencrypted. Accepted under the [demo security posture](../../../../docs/decisions/0019-lightweight-demo-security.md) for restricted demo accounts. Since 2026-12-29 this includes `ai-developer`. *Recommendation* — Serve the read-write server over HTTPS before anyone beyond the demo accounts enters a token. The products support it: the server [takes a certificate and a key](https://github.com/openshift/openshift-mcp-server/blob/release-1.1/docs/configuration.md), and `MCPServer` has `transport.tls`, after which [its address uses `https`](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers). OpenShift can issue the certificate for the Service. *Open questions* — Playgrounds do not trust that issuer: it was missing in their CA bundle on 2026-12-26, and the bundle is a shared setting of Core. The operator also wants the CA in a Secret, while OpenShift provides it in a ConfigMap. Test both before the change. The read-only server receives no token and gains little.
- **MCP-3 · Closed on 2026-12-29** — Gen AI Studio showed an error for the read-only server while both servers ran stateless. Since 2026-12-28 they keep sessions, which is also the default of the [server](https://github.com/openshift/openshift-mcp-server/blob/release-1.1/docs/configuration.md) and the [operator](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers). A Playground now lists the five tools without an error, and Qwen used them. Keep the stateless mode off in both places, the resource and the configuration.
- **MCP-2 · The read-write server changes nothing yet** — With destructive tools off, version 1.1.0 offers no write at all, as observed on 2026-12-26. It marks creating, updating, scaling and running a pod as destructive too. The server is therefore useful today for reading with the caller’s own permissions. A change needs a short list of named tools instead of `disable_destructive`. The owner selects them with the first remediation scene, and until then destructive and write tools stay off.
- **DNS** — The operator opens port 53 for DNS, but the DNS pods of OpenShift listen on 5353. Both servers therefore open that port themselves. Without it they start, pass the check of the operator and then fail every request.
- **Only the first address counts** — Gen AI Studio uses the first endpoint of an entry.
