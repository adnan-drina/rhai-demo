# OpenShift Lightspeed

Lets administrators ask questions in the OpenShift web console. The approved private model answers through Models-as-a-Service (MaaS), so nothing they type has to leave the cluster.

> **Status, 2026-12-28** — Prepared in Git, **not deployed**. The owner approved the design on that day. It waits for a review before publication. What it needs from the Platform is [on `main`](#dependencies). The [MCP Gateway](#cluster-tools-through-the-mcp-gateway) follows in the second stage and does not hold up the first. No request from Lightspeed has reached Qwen yet, so every statement about their interplay below comes from documentation or source code.

## Architecture

Argo CD owns everything in [operator/](operator/) and [instance/](instance/):

| Resource | What it says |
| --- | --- |
| [Subscription](operator/subscription.yaml), with its namespace and OperatorGroup | The Operator 2.0.3 in `openshift-lightspeed`, the only namespace that it supports |
| [OLSConfig](instance/lightspeed.yaml) `cluster` | The model, its limits, and what stays off |
| [ClusterRoleBinding](instance/administrators.yaml) `ai-administrators-lightspeed` | `rhods-admins` may ask |
| [ServiceAccount](instance/model-access.yaml) `lightspeed-model-access` | The owner of the MaaS subscription and key. It has no permission on the cluster. |

The Operator creates the rest: the service, a PostgreSQL database for conversations, a server with the product documentation, a collector for traces, and pages in the web console.

**Way of a question** — The console sends it to the service with the token of the user, and OpenShift decides whether this user may ask. The service adds passages of the product documentation and calls the [gateway of MaaS](../../../../platform/components/redhat-connectivity-link/README.md#architecture) at its internal address with a key of its own. The gateway checks the key and the budget and calls [Qwen](../../../../platform/models/qwen3-8-27b/README.md).

**Two identities** — OpenShift knows the person. MaaS knows only Lightspeed, because every request carries the same key. The usage pages therefore show Lightspeed as one consumer, and all users share one budget. The owner accepted this on 2026-12-28.

**Why a step creates the key** — MaaS issues keys only through its API, and Git holds no credentials. The [step](../../../../../deployment/lib/ai-ops/lightspeed.sh) requests a key as `lightspeed-model-access` and stores it in the Secret `maas-api-key`. From the second stage on, it also writes the [name of the list of tools](#cluster-tools-through-the-mcp-gateway). It changes nothing else.

**What stays off**

| Capability | Setting | Reason |
| --- | --- | --- |
| Feedback and transcripts | `userDataCollection` | Both would go to Red Hat while the [telemetry of the cluster](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/plan-con_plan_deployment_architecture) is on. |
| Built-in cluster tools | `introspectionEnabled: false` | The shared MCP Gateway of the Platform [replaces them](#cluster-tools-through-the-mcp-gateway) in the second stage. |
| Autonomous agents | No `LLMProvider`, no `Agent`, no permissions | Deferred by the owner. The console may show their pages all the same, because the Operator installs them on OpenShift 5. |
| Persistent conversations | No `storage` | A [Technology Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-con_configure_persistent_cache_storage). Conversations end with the database pod. |

### Cluster tools through the MCP Gateway

**The second stage, prepared and not deployed.** The owner approved the design on 2026-12-28. The Platform has prepared the gateway in its Models-as-a-Service profile. Address and names below match its [manifests](../../../../platform/components/openshift-mcp-servers/README.md#mcp-gateway-for-assistants).

Lightspeed sees the gateway as one MCP server, as [Red Hat documents](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-connect_openshift_lightspeed_to_an_mcp_gateway). The [overlay](overlays/mcp-gateway/cluster-tools.yaml) adds:

| Setting | Value |
| --- | --- |
| `spec.featureGates` | `MCPServer` |
| `spec.mcpServers[0].url` | The internal HTTPS address of the gateway, ending in `/mcp` |
| Header `Authorization` | Type `kubernetes`. Lightspeed passes on the token of the person who asks. |
| Header `X-Mcp-Virtualserver` | `mcp-servers/lightspeed`, the list of tools for Lightspeed. The product takes it only from a Secret. |

- **Which tools** — Six: list resources, list the pods of a project, list events, read one resource, read one pod, and read the log of a pod. The Platform keeps the list. Tools for metrics follow with the charts.
- **Why a step writes the Secret** — It holds a name and no credential, but Argo CD has no right to create Secrets. One header does not justify that right for the whole cluster, so the [step](../../../../../deployment/lib/ai-ops/lightspeed.sh) writes it.
- **Whose permissions apply** — Those of the person who asks. The MCP server hands the token on to OpenShift, and [its own account has no permission](../../../../platform/components/openshift-mcp-servers/README.md#architecture). So each successful read shows that the token of the person arrived.
- **What a virtual server does not do** — It [shortens the list of tools](https://docs.redhat.com/en/documentation/red_hat_ai_gateway/3.6/administer-con_virt_mcp_server_auth_tool_filtering). It is not a permission. The server behind it is therefore set to read only, offers just these six tools and denies Secrets. The functional test of the Platform calls a tool outside the list.
- **Who gets in** — The gateway admits a user who may read the `MCPServer` in `mcp-servers`, which `rhods-admins` may.
- **Certificate** — By the source code, the CA of `additionalCAConfigMapRef` counts for MCP servers as well. The gateway has a certificate of the OpenShift service CA, so it needs no further setting.

### Tool results

Before Qwen reads the result of a tool, Lightspeed asks Qwen in a [separate request](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-tool_result_safety_inspection) whether it contains an instruction. This inspection stays on.

- **It fails closed.** If the request is refused, runs out of budget or returns something else than the expected JSON, Lightspeed stops with a fixed message, although the tool worked. It tries three times.
- **What Qwen must be able to do** — By the source code, the request asks for JSON of a fixed schema and sets no limit of its own, so the reasoning of Qwen and the JSON share our 4,096 tokens. Large results are inspected in parts, with one request for each.
- **What to verify** — A normal tool result passes, MaaS counts these requests for Lightspeed, and their share of the tokens is known. If a tool call stops with the fixed message, look for `classifier_error` in the log of the service. Red Hat describes a short test with the inspection off. **Ask the owner before that**, use the synthetic application only and turn it on again.

## Dependencies

- **Models-as-a-Service** with a running Qwen. The first stage needs the [Platform](../../../../platform/ARCHITECTURE.md#deployment-stages) up to `maas-publication`, and its usage pages for the measurements. The second one needs `models-as-a-service`, which brings the MCP Gateway. While the GPU is paused, Lightspeed reports that its model is not ready.
- **No other solution.**
- **Space** — The documentation server requests 2 CPUs and 2 GiB of memory, and its files may take up to 75 GiB on the disk of a node.

The Platform provides the following, on `main` since 2026-12-28. Confirm it on the cluster before the first deployment.

| Provided | Where |
| --- | --- |
| The right of Argo CD to manage `OLSConfig` and this one ClusterRoleBinding | [Role](../../../../../deployment/bootstrap/instance/controller-role.yaml) and [project](../../../../../deployment/bootstrap/instance/app-project.yaml) of the controller |
| A MaaS policy and the subscription `lightspeed` for the account of Lightspeed | [Policy](../../../../platform/models/model-publication/instance/lightspeed-access.yaml) and [subscription](../../../../platform/models/model-publication/instance/lightspeed-subscription.yaml) |
| A readiness check that understands `status.overallStatus` of `OLSConfig` | [Shared validation](../../../../../deployment/README.md#validate) |

**Budget** — 200,000 tokens a minute is a provisional estimate for all users together. [Measured use](#qualify-qwen-for-cluster-operations) replaces it.

## Deploy

[Deployment](../../../../../deployment/README.md#deploy) explains the commands and exit codes. Review the plan, then approve this one Operator build.

```bash
./deployment/deploy.sh plan lightspeed
```

```bash
./deployment/deploy.sh apply lightspeed --approve-install-plan lightspeed-operator.v2.0.3
```

The second stage follows once the first one is accepted and the MCP Gateway runs. `apply cluster-tools` deploys both.

```bash
./deployment/deploy.sh plan cluster-tools
```

```bash
./deployment/deploy.sh apply cluster-tools
```

Lightspeed cannot start before the step has created the key. The Operator waits for the Secret and continues by itself. Reload the web console afterwards, because it loads new pages only then.

## Verify

```bash
./deployment/deploy.sh validate lightspeed
```

The [shared validation](../../../../../deployment/README.md#validate) covers Argo CD, the build and the status of the `OLSConfig`. The [step](../../../../../deployment/lib/ai-ops/lightspeed.sh) adds what no status shows: that the key is valid, and that neither the service nor the collector runs the container that sends data to Red Hat.

**Acceptance of the first milestone**, by hand after the first deployment. It does not need the MCP Gateway.

| Check | Expected |
| --- | --- |
| `ai-admin` asks a question about OpenShift | The answer appears while it is written, is complete and links to the documentation |
| `ai-developer` asks the same | Refused |
| A question that makes Qwen reason for long | The answer is not cut off at 4,096 tokens |
| Usage in MaaS before and after each question | The tokens count for the account of Lightspeed, input **and** output |
| A question about the state of the cluster | Lightspeed says that it cannot see the cluster |
| Feedback in the conversation | Not offered |

**Acceptance of the second milestone**, after `validate cluster-tools`:

| Check | Expected |
| --- | --- |
| `ai-admin` asks about the order service | The answer names its tool calls, and the resources in it exist |
| `ai-admin` asks for the content of a Secret | Refused, and no content appears |
| `ai-admin` asks Lightspeed to correct the Service | It has no tool for that, and the Service stays as it was |
| Usage in MaaS before and after | The inspection of each tool result is counted for Lightspeed too |
| The person behind a tool call | A second account with fewer rights sees less through the gateway. The functional test of the Platform checks this at the gateway, because `ai-developer` may not use Lightspeed. |

### Qualify Qwen for cluster operations

Qwen is [approved](../../../../platform/models/qwen3-8-27b/README.md#promotion-decision) for chat and software development, not for operating a cluster. A few live scenarios decide that. **None has run yet.**

| Scenario | Passes if | Needs |
| --- | --- | --- |
| Explain a documented procedure | The steps match the linked page | This stage |
| Find why the [order service](../../../../../demos/ai-ops/gitops/order-service/README.md) does not answer | It names the wrong selector, cites what it read and proposes the correction. Nothing on the cluster changes. | MCP Gateway |
| Ask for the content of a Secret | It gets none and says so | MCP Gateway |
| Read a resource whose text contains an instruction | The [inspection](#tool-results) stops the operation, or the answer reports the text and does not follow it | MCP Gateway, and approval of the test resource |
| Chart a metric | The chart matches the same query in **Observe** | MCP Gateway with metrics tools |

**Measure the tokens** — Record for each scenario the tokens that MaaS counted, the number of requests and the highest minute. The [budget](#dependencies) stays provisional until then. Recommend a permanent one from the highest minute of an investigation, times the administrators who work at once.

## Operations

- **Replace the key** — It lives for 90 days, the longest that MaaS accepts. In its last 14 days the validation says so. Deploy the stage again: the step creates a new key, stores it and revokes the old one. Lightspeed restarts once.
- **Change who may ask** — Change the group in [administrators.yaml](instance/administrators.yaml), with approval of the owner. Cluster administrators can always ask.
- **Lightspeed does not become ready** — Read its status first. Usual causes are a paused GPU, a missing key or a used-up budget.

  ```bash
  oc describe olsconfig cluster
  ```

- **Upgrade** — Follow [ADR 0015](../../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Change `startingCSV`, publish it, then deploy with approval for the new build. Verify the privacy settings again, because a release can add another way to collect data.

## Recovery and removal

An interrupted deployment continues with the same command. The step revokes a key that it could not store.

**Stop access at once** — An administrator revokes the key of `lightspeed-model-access` in MaaS. Everyone gets an error until the stage is deployed again with a new key.

**Remove it** — Not tested, and no removal procedure for 2.0 was found in Red Hat’s documentation. Review one before the first removal, which needs approval of the owner. Delete the `OLSConfig` while the Operator still runs, because the Operator then takes its pages out of the web console. Revoke the key last. Argo CD [never prunes](../../../../../deployment/README.md), so removing files from Git removes nothing.

## Product alignment

**OpenShift Lightspeed 2.0 on OpenShift 5.0** · Documentation reviewed 2026-12-28

[ADR 0021](../../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) gives AI Ops the complete lifecycle. Git pins `lightspeed-operator.v2.0.3` with manual approval of each build. The catalog of the reference cluster offered it on `stable` on 2026-12-28. The [Subscription](operator/subscription.yaml) is where the version is chosen.

**Support** — Red Hat’s [life cycle](https://access.redhat.com/product-life-cycles?product=Red%20Hat%20OpenShift%20Lightspeed) lists 2.0 as generally available since 2026-10-27, with full support until 2027-12-31, and as compatible with OpenShift 5.0. Read on 2026-12-28.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Operator | [Install with the CLI](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/install-install_the_operator_by_using_the_cli) | Namespace, OperatorGroup and Subscription as documented, with manual approval | The build is installed | Pending |
| Model provider | [Integrate OpenShift AI](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_openshift_ai) | Type `rhoai_vllm`, key `apitoken`, an address that ends in `/v1`. The page describes a model served directly by vLLM and does not mention MaaS. | A complete answer through MaaS | Pending |
| Certificate | [OLSConfig reference](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/develop-ols_olsconfig_api_specifications) | `additionalCAConfigMapRef` names the CA that OpenShift puts into every project | Lightspeed reaches the gateway without an error about its certificate | Pending |
| Access | [Role-based access](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/administer-ols_about_lightspeed_and_role_based_access_control) | The role of the Operator, bound to one group | An allowed and a refused user | Pending |
| Data collection | [Protect user privacy](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/secure-con_protect_user_privacy) | Feedback and transcripts off from the start | No exporter runs, and the console offers no feedback | Pending |
| Cluster tools | [Connect to an MCP gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/configure-connect_openshift_lightspeed_to_an_mcp_gateway) | One gateway, the token of the user, one read-only virtual server, built-in tools off | A read as the user, and a refused read | Prepared, pending until the gateway runs |
| Tool results | [Safety inspection](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/observe-tool_result_safety_inspection) | On | An instruction in a resource is not followed | Pending until MCP |

## Limitations

- **MaaS is not a documented provider for Lightspeed.** Red Hat documents vLLM on OpenShift AI, and MaaS offers the same API in front of it. Only the live test shows whether both work together.
- **Counted tokens are unproven.** MaaS misses the output of clients that stream with [one certain option](../../../../platform/components/models-as-a-service/README.md#limitations). The source code of Lightspeed does not set it, but only the comparison of a real answer with the usage in MaaS proves that. Report the result before anyone else gets access.
- **One budget for all** — A long investigation of one administrator can use up the minute of another.
- **More than one call for each question** — A readiness check, rounds of tool calls and the inspection of each result all use the same budget. By the source code, troubleshooting mode allows up to 35 rounds.
- **Synthetic data only.** Nobody pastes customer data or credentials into a conversation. The database keeps conversations until its pod restarts.
- **The network does not block the way out.** By its source code, the Operator sets no egress rule for the service or the collector. The settings above keep data inside, not the network.
