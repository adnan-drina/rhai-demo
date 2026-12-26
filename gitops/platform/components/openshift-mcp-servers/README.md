# OpenShift MCP servers

Gives assistants tools to inspect the cluster through the Model Context Protocol (MCP). It runs Red Hat’s MCP server for OpenShift twice, once with a restricted account of its own and once with the permissions of the caller, and registers both for Gen AI Studio.

> **Status, 2026-12-26** — Deployed on the reference cluster, and the [functional test](#verify) passed. The owner approved it without an [MCP Gateway](#limitations). No assistant has used it yet, and nobody has checked the pages in the browser.

## Architecture

| | OpenShift-MCP | OpenShift-MCP-ReadWrite |
| --- | --- | --- |
| Purpose | Inspection and troubleshooting | Authorized changes |
| Resource | [openshift-mcp](instance/openshift-mcp.yaml) | [openshift-mcp-readwrite](instance/openshift-mcp-readwrite.yaml) |
| Acts as | Its own [service account](instance/inspector.yaml) | The caller, whose OpenShift token it hands on |
| May | List and read what the Roles `rhai-demo-model-inspector` name, one in each project | What OpenShift allows the caller |
| Tools | [Five](instance/openshift-mcp-config.yaml), for resources, pods and events | [The core toolset](instance/openshift-mcp-readwrite-config.yaml) without destructive tools. In version 1.1.0 that leaves [13 tools, all for reading](#limitations). |
| Secrets | Refused by the server, and not in its Roles | Refused by the server, whoever asks |
| Without a token | Answers, so the network decides who reaches it | 401 |
| Reached from | Playgrounds in `private-models`, which only administrators can open | Playgrounds in `private-models` and `demo-sandbox` |
| Registered in | `private-models` | `private-models` and `demo-sandbox` |

**One image, two configurations** — Both run version 1.1.0 of the entry `com.redhat/openshift-mcp-server` in Red Hat’s MCP Catalog, pinned by digest. Red Hat’s [container catalog](https://catalog.redhat.com) lists the image as generally available, and the server is [generally available in OpenShift 5.0](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/whats_new-rn_ocp_release_notes_new_features).

**How the read-only server stays private** — It asks callers for no token, so three things keep developers away from it:

1. **Network** — Its policy admits the operator that checks it, Gen AI Studio, which lists its tools, and Playground pods in `private-models`. Developers cannot create a pod there.
2. **Registry** — MLflow keeps one registry for each project and asks for permission. Gen AI Studio finds a server only in a project that the signed-in user can read, and this one is registered in `private-models` alone.
3. **Roles** — Even a caller who got through would read models, their access and events in three projects, and nothing else in the cluster.

**How the read-write server stays harmless** — Its account has no permission. It refuses a request without a token and never replaces a token by its own identity. The API of the cluster checks each token and applies the permissions of its owner.

**Shared parts** — `platform-rhoai-core` turns on the MCP Lifecycle Operator, the MCP Catalog and the MCP Registry in its [AI hub overlay](../openshift-ai/README.md#mcp-servers). [MLflow](../mlflow/README.md) stores the registry. This component brings the servers and their entries. Assistants that use them belong to a [solution](../../../README.md#solutions).

**Why a step registers them** — The registry is a database, and OpenShift AI has no resource for an entry. The annotation `rhai-demo/registered-in` names the projects of a server. A small [step](../../../../deployment/lib/platform/mcp.sh) creates a missing entry and changes no existing one. The older ConfigMap `gen-ai-aa-mcp-servers` would show each server to everyone, so we do not use it.

## Dependencies

[OpenShift AI Core](../openshift-ai/README.md) with the MCP Lifecycle Operator, [MLflow](../mlflow/README.md), and the projects `private-models` and `models-as-a-service`. No GPU and no model. Nothing of Models-as-a-Service depends on this component.

## Deploy

It is the first component of [stage 14](../../ARCHITECTURE.md#deployment-stages). [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes. The commit that adds it also turns on the MCP Lifecycle Operator in Core, so wait until Core is ready again.

```bash
./deployment/deploy.sh plan platform-extensions
```

```bash
./deployment/deploy.sh apply --stage platform-extensions
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-mcp-servers
```

The [step](../../../../deployment/lib/platform/mcp.sh) adds whether each registry entry still leads to our server. `Verified` with the reason `AuthSkipped` is normal for the read-write server, because the operator has no token.

The [functional test](../../../../deployment/tests/functional/platform-mcp-servers.sh) shows the tools, a permitted read, the refusal of Secrets and other projects, and the refusal of a missing token, an invalid token and an account without permission.

```bash
./deployment/deploy.sh test --component platform-mcp-servers
```

The test uses a forwarded port, which passes the network policies. Check those once from a pod in `demo-sandbox` with the label `app: ogx`, which Playgrounds carry. *Expect* a timeout for `openshift-mcp` and 401 for `openshift-mcp-readwrite`.

**Evidence, 2026-12-26** — The functional test passed. A temporary pod in `demo-sandbox` got a timeout from `openshift-mcp` and 401 from `openshift-mcp-readwrite`. OpenShift confirmed that `ai-developer` cannot read the registry of `private-models`, but can read and change the one of `demo-sandbox`. The assistant’s kinds of requests for models, access and events returned results.

## Operations

- **Use them** — Open **Gen AI studio → AI asset endpoints → MCP servers** in the project, then choose the server in a Playground. The [Ops Assistant](../../../../demos/ai-ops/README.md) shows how.
- **Token for the read-write server** — Gen AI Studio asks each user for a token and keeps it for the session. Use a token of a restricted account. **Administrators use this server in `private-models` only.** Developers can change the registry entries of `demo-sandbox`, so an entry there could lead a token to another address.
- **Offer a server in another project** — Add the project to the annotation and to the network policy. For the read-only server that needs approval of the owner.
- **Upgrade** — Compare the catalog entry, change both digests and `MCP_VERSION` in the step together, then run the test. The tools and their names can change.

## Recovery and removal

**Repair an entry** — Delete the entry in the registry of the project and deploy the stage again.

**Stop a server** — Set `runtime.replicas` to 0 in Git. Argo CD [never prunes](../../../../deployment/README.md), so removing a file stops nothing.

**Remove the component** — Not tested yet. Remove it from Git with approval, delete the registry entries, then the two `MCPServer` resources and the Roles and RoleBindings `rhai-demo-model-inspector` in `private-models`, `models-as-a-service` and `external-models`. The namespace has to be deleted on purpose.

## Product alignment

**OpenShift AI 3.6, MCP server for Red Hat OpenShift 1.1** · Documentation reviewed 2026-12-26 · [Release and evidence status](../../README.md#review-status)

[platform-mcp-servers ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Lifecycle | [Deploy and manage MCP servers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers) | `mcp.x-k8s.io/v1beta1`, declared in Git instead of the dashboard. The operator is generally available for this. | `Accepted`, `Available` and `Verified` are true | Observed on 2026-12-26 |
| Gateway for this server | The same page | Red Hat asks for a ready MCP Gateway. See [MCP-1](#limitations). | Approved by the owner on 2026-12-26 | Deviation MCP-1 |
| Configuration | [Upstream reference of release 1.1](https://github.com/openshift/openshift-mcp-server/blob/release-1.1/docs/configuration.md) | Keys as documented for that release | Functional test | Passed on 2026-12-26 |
| Registry and discovery | [Dashboard options](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) | Technology Previews, approved by the owner for the Catalog, the Registry and discovery on 2026-12-26 | `ai-admin` finds both servers in `private-models`, and `ai-developer` only the second in `demo-sandbox` | Pending |

## Limitations

- **MCP-1 · No MCP Gateway** — Red Hat’s procedure names a ready [MCP Gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-deploying_and_managing_mcp_servers) as a prerequisite for this one server, and the [release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) ask for guardrails on it, so that tool calls are filtered. The dashboard blocks the deployment without it. A declared `MCPServer` works without a gateway, but departs from that guidance. *Risk* — Nothing filters what a tool returns before a model reads it. *Mitigation* — No destructive tools, no Secrets, narrow permissions, internal addresses only and no connection to an external model. *Approval* — The owner accepted this on 2026-12-26 for the demo. *Remove when* a gateway is approved, or Red Hat drops the requirement.
- **Plain HTTP inside the cluster** — The servers speak HTTP on port 8080, as the catalog entry sets them up. The token for the read-write server therefore crosses the internal network unencrypted. Accepted under the [demo security posture](../../../../docs/decisions/0019-lightweight-demo-security.md) for restricted demo accounts. Never use the token of a cluster administrator.
- **MCP-2 · The read-write server changes nothing yet** — With destructive tools off, version 1.1.0 offers no write at all, as observed on 2026-12-26. It marks creating, updating, scaling and running a pod as destructive too. The server is therefore useful today for reading with the caller’s own permissions. A change needs a short list of named tools instead of `disable_destructive`, which the owner has to approve.
- **DNS** — The operator opens port 53 for DNS, but the DNS pods of OpenShift listen on 5353. Both servers therefore open that port themselves. Without it they start, pass the check of the operator and then fail every request.
- **Only the first address counts** — Gen AI Studio uses the first endpoint of an entry.
