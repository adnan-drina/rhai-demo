# OpenShift MCP servers

Gives assistants tools to inspect the cluster through the Model Context Protocol (MCP). It runs Red Hat’s MCP server for OpenShift for two kinds of users: Playgrounds in Gen AI Studio, and assistants that act for a signed-in user, which come through an MCP Gateway or need an [exception](#limitations-of-the-mcp-gateway).

> **Status, 2026-12-26** — Deployed on the reference cluster, and the [functional test](#verify) passed. The owner approved it without an [MCP Gateway](#limitations). The catalog and the registry work in the browser.

> **MCP Gateway, 2026-12-28** — Deployed at `cb58fa9` on the fresh environment with its server OpenShift-MCP-ReadOnly. The [functional test](#verify) passed, and it works [without guardrails](#mcp-gateway-for-assistants). The owner approved both the gateway and its Technology Preview in OpenShift AI. OpenShift Lightspeed uses it since 2026-12-29. The two older servers and [MCP-1](#limitations) stay as they are.

> **Direct access for Lightspeed, 2026-12-29** — The owner approved that OpenShift Lightspeed calls OpenShift-MCP-ReadOnly directly, with three more tools for metrics, under the exception [MCP-4](#limitations-of-the-mcp-gateway). Deployed on that day at `05ce039`. The server restarted by itself with the new configuration and offers nine tools, and the [functional test](#verify) passed. The gateway still offers its six tools. The log named missing permissions as the reason for the refusals through the gateway. On the same day AI Ops tested charts in Lightspeed as `ai-admin` with the private Qwen. Five questions gave five charts, so the token of the person reaches Thanos. One chart showed twice the real memory, because Qwen had written a wrong query. So check the query behind a chart before you rely on it. Two people with different permissions have not been compared yet.

> **Demo sandbox, 2026-12-29** — The owner decided to offer both servers for Gen AI Studio in **Demo sandbox**, and no longer in **Private models**. That gives developers access to them. The project **MCP servers** lists both too, for administrators. Deployed on that day, last at `9a00c9e`, and the [functional test](#verify) and the [network check](#network-and-dashboard) passed. `ai-admin` confirmed both projects in the browser. `ai-developer` found both servers in **Demo sandbox** and cannot open **Private models**.

> **One tool that changes something, 2026-12-29** — Deployed at `62621a6`, and the [functional test](#verify) passed. OpenShift-MCP-ReadWrite left Gen AI Studio and offers one tool behind the MCP Gateway, for the [corrections of AI Ops](../../../../demos/ai-ops/README.md). On the same day AI Ops ran the scene in Lightspeed. The gateway admitted `ai-admin` and refused `ai-developer` (403), a permitted correction worked, and the server refused a Secret and, as far as the shortened messages show, two RoleBindings. Older evidence below describes the server as it was before.

## Architecture

### OpenShift-MCP and OpenShift-MCP-ReadWrite

| | OpenShift-MCP | OpenShift-MCP-ReadWrite |
| --- | --- | --- |
| Purpose | Inspection and troubleshooting in Gen AI Studio | One approved change at a time, for an assistant behind the [gateway](#mcp-gateway-for-assistants) |
| Resource | [openshift-mcp](instance/openshift-mcp.yaml) | [openshift-mcp-readwrite](instance/openshift-mcp-readwrite.yaml) |
| Acts as | Its own [service account](instance/inspector.yaml) | The caller, whose OpenShift token it hands on |
| May | List and read what the Roles `rhai-demo-model-inspector` name, one in each project | What OpenShift allows the caller |
| Tools | [Five](instance/openshift-mcp-config.yaml), for resources, pods and events | [One](instance/openshift-mcp-readwrite-config.yaml), `resources_create_or_update`. No delete, scale, exec or run. |
| Secrets | Refused by the server, and not in its Roles | Refused by the server, whoever asks. The same holds for Roles and RoleBindings of every kind. |
| Without a token | Answers whoever reaches it from `demo-sandbox` | Lists its tool, because the gateway reads the list without one. A call has no permission. |
| Reached from | Playgrounds in `demo-sandbox`, where administrators and developers work | The gateway, its broker and the MCP Lifecycle Operator |
| Registered in | `demo-sandbox` for use, `mcp-servers` for administrators to look up | The MCP Gateway only |

**One image, two configurations** — Both run version 1.1.0 of the entry `com.redhat/openshift-mcp-server` in Red Hat’s MCP Catalog, pinned by digest. Red Hat’s [container catalog](https://catalog.redhat.com) lists the image as generally available, and the server is [generally available in OpenShift 5.0](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/whats_new-rn_ocp_release_notes_new_features).

**What the read-only server shows to developers** — It asks callers for no token. Whoever may work in `demo-sandbox` therefore reads what its account reads, even where OpenShift refuses that person: the private and external models, who may use them with which budget, and events. The owner accepted this on 2026-12-29. Three things limit it:

1. **Network** — Its policy admits the operator that checks it, Gen AI Studio, which lists its tools, and pods in `demo-sandbox` with the label of a Playground. Developers can create such a pod.
2. **Registry** — MLflow keeps one registry for each project and asks for permission. Gen AI Studio finds a server only in a project whose Playgrounds the signed-in user may list, and this one is registered in `demo-sandbox` and in `mcp-servers`, which only administrators can open.
3. **Roles** — Its account reads models, their access, pods and events in three projects. It reads no Secret and no log, and nothing else in the cluster.

**What limits the read-write server** — Four things, and each works without the others:

1. **Admission** — The gateway refuses whoever may not look at OpenShift-MCP-ReadOnly in `mcp-servers`, such as `ai-developer`. For this server it also asks for the group `rhods-admins`.
2. **Permissions** — The server hands on the token of the caller and never replaces it by its own identity, which has no permission. The API of the cluster checks each token and applies the permissions of its owner. This is the final limit.
3. **Tool** — One tool that creates or updates one resource. The description of the tool does not call it reading, so an assistant can tell the difference.
4. **Resources** — No Secret and nothing that gives permissions, in both API groups that OpenShift has for that.

### MCP Gateway for assistants

An assistant calls the tools for the person who asks. It passes that person’s OpenShift token on, and OpenShift decides about every call. The gateway is the shared entry for this. [OpenShift Lightspeed](../../../solutions/ai-ops/README.md) calls the same server [directly](#direct-access-for-openshift-lightspeed), because the gateway drops what its charts need.

| Part | What it does |
| --- | --- |
| [Gateway](instance/gateway.yaml) `mcp-gateway` | HTTPS inside the cluster, apart from the gateways for models. No load balancer, no Route. |
| [AuthPolicy](instance/gateway-access.yaml) `mcp-gateway` | Admits a caller whose OpenShift token is valid and who may `get` the server in `mcp-servers`. [More people and accounts](#who-decides-about-a-call) than `rhods-admins` may. |
| [MCPGatewayExtension](instance/gateway-extension.yaml) `mcp-gateway` | Lets Connectivity Link run the broker that collects the tools and passes the calls on |
| [MCPServer](instance/openshift-mcp-readonly.yaml) `openshift-mcp-readonly` | Reads with the token of the caller. Its own account has no permission. |
| [MCPServer](instance/openshift-mcp-readwrite.yaml) `openshift-mcp-readwrite` | Creates or updates one resource with the token of the caller. Its own account has no permission. |
| [MCPVirtualServer](instance/gateway-extension.yaml) `lightspeed` | The selection of reading tools that a caller of the gateway sees. Its name comes from its first consumer. |
| [MCPVirtualServer](instance/gateway-extension.yaml) `lightspeed-remediation` | The one tool that changes something, apart from the others |

#### Who decides about a call

Four things decide, one after the other. Only the first three hold for every caller.

| Step | What it enforces | What it does not |
| --- | --- | --- |
| Admission by the gateway | A valid OpenShift token, and the permission to `get` the server `openshift-mcp-readonly` in `mcp-servers`. Checked on 2026-12-29: the groups `rhods-admins` and `system:cluster-readers`, cluster administrators, the accounts `openshift-mcp`, `openshift-mcp-readonly` and `pipeline` of this project, and some accounts of the products. For the tool that changes something also the group `rhods-admins`. Proven the same day: the account `openshift-mcp` got 403 for this tool and could still read, and `ai-admin` made one approved correction in OpenShift Lightspeed. The gateway replaces the host name of every call, so calling the changing server by its own name leads past nothing. | It knows nothing of an approval |
| Discovery of tools | A virtual server selects the tools that a caller sees | It is no permission. Without its name the gateway lists every tool, and a caller can ask for any of them. |
| OpenShift | Each call has the permissions of the caller and no more. The changing server also refuses Secrets and permissions. | It cannot tell a tool from any other client of that person |
| Approval in OpenShift Lightspeed | Lightspeed holds each change that the model asks for until the same person approves it. No answer counts as no. | It covers the chat only. By the source of 2.0.3, its interface for interactive apps calls a tool with the token of the person and without this question. Read in the source by AI Ops, not tried. |

So the approval protects a person from what the model wants to do. It does not limit what that person may do.

**What a caller needs to know**

| Setting | Value |
| --- | --- |
| Address | `https://mcp.openshift-ingress.svc/mcp`, with a certificate from OpenShift’s own issuer for services |
| Header `Authorization` | `Bearer` and the OpenShift token of the user |
| Header `X-Mcp-Virtualserver` | `mcp-servers/lightspeed` or `mcp-servers/lightspeed-remediation` |
| Tools of `lightspeed-remediation` | `change_resources_create_or_update` |
| Tools of `lightspeed` | `openshift_resources_list`, `openshift_resources_get`, `openshift_pods_list_in_namespace`, `openshift_pods_get`, `openshift_pods_log`, `openshift_events_list` |

- **Three layers decide** — The gateway checks who may enter. The configuration of each server decides which tools exist, and refuses Secrets to everyone. The read-write server also refuses service accounts and permissions. OpenShift applies the permissions of the caller to each request.
- **Marked as reading** — The six reading tools carry `readOnlyHint: true`, as the AI Ops team read through the gateway on 2026-12-28. The changing one must not carry it, because Lightspeed asks for approval by this mark. The mark is a statement of the server and no protection.
- **The virtual server is no permission** — It selects what is listed. A caller can still name a tool that is not in the list. So the server itself must never offer more than any caller may use. The three tools for metrics are such unlisted tools. They answer only to a caller who may read the metrics of the cluster in OpenShift.
- **Native registration** — `spec.gateway` of the server names the provider `kuadrant`. The MCP Lifecycle Operator then creates the route and the registration, and nobody edits them.
- **One listener for everything** — With HTTPS the gateway passes a call only to a route of the same listener, as its [guide](https://github.com/Kuadrant/mcp-gateway/blob/main/docs/guides/how-to-install-and-configure.md#https-listener-count) says. So the callers and all servers share one, and its certificate has to cover each name. OpenShift issues such a certificate for a headless service: for the name `mcp.openshift-ingress.svc`, which callers use, and for every name below it, which the servers use. DNS does not know the names of the servers and does not need to.
- **Trust in its own certificate** — For the present version of the protocol the gateway calls itself to open a session. A [step](../../../../deployment/lib/platform/mcp.sh) copies the issuer from OpenShift’s ConfigMap into the Secret `mcp-gateway-ca`, because the gateway reads only a Secret. It holds a public certificate and no key.
- **Not in the registry** — Gen AI Studio does not offer these servers, so the registry has no entry for them.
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

The [step](../../../../deployment/lib/platform/mcp.sh) adds whether the gateway enforces its policy, knows its servers and has no address outside the cluster, and whether each registry entry still leads to our server.

The [functional test](../../../../deployment/tests/functional/platform-mcp-servers.sh) uses short tokens of three restricted accounts and never your own. It shows:

- **Tools** — Each server and the virtual server offer what Git selects, and behind the gateway only the approved tool is not marked as reading.
- **Permitted reads** — The read-only server and the gateway return the published model to an account that may read it.
- **Refusals by code** — The gateway refuses a caller without a token (401), and an account outside the audience (403).
- **Refusals by permission** — OpenShift confirms that the accounts may not read Secrets, another project or, for two of them, the models. Requests for these through the servers return an error and no data. So does a change without a token and one by an account that may only read. The test makes no permitted change, because that belongs to the [acceptance of AI Ops](../../../../demos/ai-ops/README.md). The same request succeeds for the permitted account, so each server uses the permissions of its caller.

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

**Evidence, 2026-12-29 at `62621a6`** — The functional test passed. The gateway knows both servers under its new address and certificate. Behind it, `change_resources_create_or_update` is the only tool that is not marked as reading. A change without a token and one by an account without permission returned an error.

**With the token of a person** — Do this once after the direct access is deployed. Ask Lightspeed the same question as `ai-admin` and as an administrator with more permissions. *Expect* that each sees what `oc` shows to that person. The [log of the server](#operations) names the reason of a refusal.

### Network and dashboard

The test uses a forwarded port, which passes the network policies. Check those once from a pod in `demo-sandbox` with the label `app: ogx`, which Playgrounds carry. *Expect* an answer from `openshift-mcp`, 401 from the gateway, and a timeout for `openshift-mcp-readwrite`, `openshift-mcp-readonly` and the broker on port 8080. From `private-models`, *expect* a timeout for each server.

**Evidence, 2026-12-29** — A temporary pod in each project got exactly that. In the evening the registries of `demo-sandbox` and `mcp-servers` list OpenShift-MCP only, and those of `private-models`, `model-evaluation` and `external-models` list none.

**Evidence, 2026-12-28, fresh environment** — Before the servers moved to `demo-sandbox`, a temporary pod there got four timeouts, and 401 from the gateway. The gateway has no address outside the cluster. Reading the log of a pod through the gateway was not tried. Neither were two users with different permissions. That is still open. On 2026-12-29 the log of the gateway showed 28 calls of Lightspeed with the token of a user, which [it cannot name](#limitations-of-the-mcp-gateway).

**Evidence, 2026-12-26** — The functional test passed. OpenShift confirmed that `ai-developer` cannot read or change the registry of `private-models`, but can change the one of `demo-sandbox`. Gen AI Studio [lists servers](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/packages/gen-ai/bff/internal/api/middleware.go) only to callers who may list the Playgrounds of the project. It answered 403 at its public address to an account without that permission, and `ai-developer` lacks it in `private-models`. Before the restriction, a temporary pod in `demo-sandbox` got a timeout from `openshift-mcp` and 401 from `openshift-mcp-readwrite`. Repeat that after the deployment. The assistant’s kinds of requests for models, access and events returned results. In the browser, `ai-admin` found both servers in the registry of `private-models` and in Gen AI Studio. There the read-write server shows **Token Required**, as intended, and the read-only one ends in **Error**.

## Operations

- **Use them** — Open **Gen AI studio → AI asset endpoints → MCP servers** in the project, then choose the server in a Playground. The [Ops Assistant](../../../../demos/models-as-a-service/README.md#step-11--give-qwen-access-to-openshift) shows how.
- **Offer a server in another project** — Add the project to the annotation and to the network policy. That needs approval of the owner. Deploying removes no old entry, so [delete](#recovery-and-removal) one that is no longer wanted.
- **Look into a refused call** — `oc logs deployment/openshift-mcp-readonly -n mcp-servers`. A refusal by OpenShift names the account, the verb and the resource.
- **New certificate issuer** — When OpenShift renews the issuer of its service certificates, deploy the stage again, so that the gateway trusts the new one. The step replaces the copy.
- **Change the gateway in Git only** — Saving the server in the dashboard uses an older version of the resource, which knows no `spec.gateway` and would remove the registration.
- **Wait a minute after a change** — The gateway asks each server for its tools every 60 seconds. Until then it shows the old list, and the functional test fails at that point.
- **Defaults of Red Hat’s build** — By its [source](https://github.com/openshift/openshift-mcp-server/blob/release-1.1/pkg/config/config_default_overrides.go), this server only reads by default and refuses Secrets, service accounts and permissions. `read_only` and `disable_destructive` hide a tool even if `enabled_tools` names it, and our `denied_resources` replaces the default list. On the read-write server only `enabled_tools` keeps other tools away, and the functional test checks that. Compare these defaults at every upgrade.
- **Upgrade** — Compare the catalog entry, change both digests and `MCP_VERSION` in the step together, then run the test. The tools and their names can change.

## Recovery and removal

**Repair an entry** — Delete the entry in the registry of the project and deploy the stage again. The registry refuses to delete an active version. Mark the version as deprecated first, then delete the version and at last the entry.

**After a move to another project** — Deploying again removes no old entry, and the validation checks only the entries that Git wants. Delete the old one by hand, with approval of the owner. On 2026-12-29 both entries in `private-models` were deleted that way, and those of OpenShift-MCP-ReadWrite in `demo-sandbox` and `mcp-servers`, because no Playground reaches that server any more. A fresh environment never gets them.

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
| Registry and discovery | [Dashboard options](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) | Technology Previews, approved by the owner for the Catalog, the Registry and discovery on 2026-12-26 | Both users find OpenShift-MCP in `demo-sandbox`, `ai-admin` finds it in `mcp-servers` too, and no other project lists one | Both users confirmed it on 2026-12-29, when OpenShift-MCP-ReadWrite was still listed as well. |

## Limitations

- **MCP-1 · No MCP Gateway** — Red Hat’s procedure names a ready [MCP Gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers) as a prerequisite for this one server, and the [release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) ask for guardrails on it, so that tool calls are filtered. The dashboard blocks the deployment without it. A declared `MCPServer` works without a gateway, but departs from that guidance. *Risk* — Nothing filters what a tool returns before a model reads it. *Mitigation* — No tool that writes, no Secrets, narrow permissions, internal addresses only and no connection to an external model. *Approval* — The owner accepted this on 2026-12-26 for the demo. The [first use with a model](#review-of-mcp-1) was approved on 2026-12-29. *Review again* before another consumer uses the servers, before any tool may write, and at every upgrade of OpenShift AI, Connectivity Link or the MCP server. *Remove when* a gateway is approved, or Red Hat drops the requirement.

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

- **MCP-1 stays open** — The gateway stands in front of the two servers for assistants. Playgrounds reach OpenShift-MCP without it. Close MCP-1 once that server is behind the gateway or gone.
- **Plain HTTP on the last stretch** — The gateway takes the token over HTTPS and hands it to the server over HTTP on port 8080, inside the cluster network. The MCP Lifecycle Operator creates that route and offers no TLS for it. Only the gateway, its broker, the operator and Lightspeed may reach the server. For the changing server, Lightspeed is not among them.
- **No user in the log of the gateway** — An OpenShift token is not a JSON Web Token, so the gateway cannot name the user. The audit log of OpenShift does.
- **MCP-4 · Lightspeed bypasses the gateway** — Approved by the owner on 2026-12-29. Red Hat documents [Lightspeed behind an MCP gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-connect_openshift_lightspeed_to_an_mcp_gateway), and charts do not work that way today. *Covers* — OpenShift Lightspeed only, the server OpenShift-MCP-ReadOnly only, for `rhods-admins` and, since the corrections of AI Ops, `ai-developers`, with the private Qwen and never an external model, and nine reading tools. *Accepted* — The token of the person crosses the cluster network over HTTP, as it does behind the gateway. Red Hat [documents the same](https://docs.redhat.com/en/documentation/red_hat_advanced_cluster_management_for_kubernetes/5.0/integrate-enable_acm_mcp_lightspeed_2) for another MCP server. The gateway neither checks nor records these calls. Metrics show the names of Secrets, never their contents, and the toolset has no setting to hide single metrics. The same people see those names in the console. *Ask again* before one of these limits changes, before another assistant calls a server directly, and at every upgrade. *Ends when* a supported release of the gateway keeps the metadata and a chart works through it. Lightspeed then goes back to the gateway.
- **No assistant behind the gateway** — Once Lightspeed calls the server directly, only the functional test uses the gateway. It stays as the shared entry for the next assistant.
- **Metrics are a preview** — The support status of the toolset for our release is unclear. The [4.22 documentation](https://docs.redhat.com/en/documentation/openshift_container_platform/4.22/integrate-ai_app_mcp_server_install_helm) lists the toolset `metrics` as a Technology Preview. In 5.0 the server is generally available, and the release notes name the toolset neither among the new ones nor among those that stay a preview. We treat it as a preview until Red Hat states otherwise. The owner approved it that way on 2026-12-29, for charts in Lightspeed.
- **Could replace OpenShift-MCP** — The server behind the gateway reads what it reads, with the permissions of the caller. Gen AI Studio would then need a way to send the token of its user through the gateway, which is not tested.

### Further limitations

- **Plain HTTP inside the cluster** — The servers speak HTTP on port 8080, as the catalog entry sets them up. OpenShift-MCP receives no token and gains little from HTTPS. For the two servers behind the gateway, see the [last stretch](#limitations-of-the-mcp-gateway). Accepted under the [demo security posture](../../../../docs/decisions/0019-lightweight-demo-security.md).
- **MCP-3 · Closed on 2026-12-29** — Gen AI Studio showed an error for the read-only server while both servers ran stateless. Since 2026-12-28 they keep sessions, which is also the default of the [server](https://github.com/openshift/openshift-mcp-server/blob/release-1.1/docs/configuration.md) and the [operator](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers). A Playground now lists the five tools without an error, and Qwen used them. Keep the stateless mode off in both places, the resource and the configuration.
- **MCP-2 · One tool that writes** — The owner chose the design on 2026-12-29: corrections through the gateway, for administrators of OpenShift AI, each approved by a person in the chat, with the private Qwen and never an external model. *Remaining risk* — The tool can create or update whatever the person may, apart from Secrets and permissions. A person who approves without reading the manifest is the weakest point. *Not enforced* — The gateway [does not check the approval](#who-decides-about-a-call). *Ask again* before a second tool that writes, another audience, another assistant, and at every upgrade.
- **DNS** — The operator opens port 53 for DNS, but the DNS pods of OpenShift listen on 5353. Both servers therefore open that port themselves. Without it they start, pass the check of the operator and then fail every request.
- **Only the first address counts** — Gen AI Studio uses the first endpoint of an entry.
