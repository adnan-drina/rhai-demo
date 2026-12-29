# External models

Offers models of external providers through the same gateway, keys and token budgets as private ones: GPT-6 Luna from OpenAI, Claude Sonnet 5.5 from Anthropic and Nemotron 3.5 Super from NVIDIA.

> **Status, 2026-12-28** — Deployed at `e058457`. All three answer through MaaS, and callers outside the audience are refused. The usage dashboards show the chats of all three. The token budget counts those of Claude and Nemotron, but of GPT-6 Luna [only a few](#limitations). The owner approved all three for evaluators only. None is qualified, so nobody else gets access.

**Every request leaves the cluster.** The provider processes the prompt and the answer. Send harmless demonstration text only. Never send information about this cluster, credentials, source code, personal or customer data, and never connect the [tools that inspect the cluster](../../components/openshift-mcp-servers/README.md) to an external model.

| Model | Provider and its terms | What it costs | What limits the cost at the provider |
| --- | --- | --- | --- |
| `gpt-6-luna` | OpenAI | [$0.10 and $0.50](https://developers.openai.com/api/docs/models/gpt-6-luna.md) for a million input and output tokens | A [hard limit](#limit-the-spending) for each month, agreed at $5 |
| `claude-sonnet-5-5` | Anthropic | [$2 and $10](https://platform.claude.com/docs/en/about-claude/pricing) for a million input and output tokens | A [limit for each month](#limit-the-spending), and a prepaid balance |
| `nemotron-3-5-super-vl-120b-a12b` | NVIDIA, as a [trial](https://assets.ngc.nvidia.com/products/api-catalog/legal/NVIDIA%20API%20Trial%20Terms%20of%20Service.pdf) for evaluation and never for production. NVIDIA logs prompts and answers and may use them to improve its products and models. | [Free](https://docs.api.nvidia.com/nim/docs/product) for members of its developer program | No spending limit found. The trial [ends with its credits](#limit-the-spending). |

Prices and terms were read on 2026-12-28, those of OpenAI on 2026-12-26.

## Architecture

| Resource in [instance/](instance/) | What it says |
| --- | --- |
| [Project](instance/namespace.yaml) `external-models` | Keeps external models apart from private ones. Administrators can [look, but not change anything or read the key](instance/readers.yaml). |
| ExternalProvider [`openai`](instance/openai.yaml), [`anthropic`](instance/anthropic.yaml), [`nvidia`](instance/nvidia.yaml) | Where the provider is and which Secret holds its key |
| ExternalModel and MaaSModelRef [`gpt-6-luna`](instance/gpt-6-luna.yaml), [`claude-sonnet-5-5`](instance/claude-sonnet-5-5.yaml), [`nemotron-3-5-super-vl-120b-a12b`](instance/nemotron-3-5-super-vl-120b-a12b.yaml) | The model and its publication through MaaS. This grants nobody access. |
| [MaaSAuthPolicy](instance/restricted-access.yaml) `external-models-restricted` | `rhods-admins` and the accounts `model-evaluator` and `model-checks` may call all three |
| [MaaSSubscription](instance/evaluators-subscription.yaml) `external-evaluators` | For each of them in 24 hours: 100,000 tokens of GPT-6 Luna, 100,000 of Nemotron and 20,000 of Claude |

A request goes to the MaaS gateway with a MaaS key. The gateway checks the key, the policy and the budget, replaces the key by the one of the provider and sends the request to the provider. Callers never see the key of the provider.

**One format for all** — Every model uses `openai-chat` and `/v1/chat/completions`, because MaaS [counts tokens for subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-route_inference_traffic_to_external_model_providers) in this format only.

- **Claude** — Red Hat’s example for Anthropic uses the format `messages`, which is a Technology Preview, needs a setting of the MaaS tenant and counts no tokens for the subscription. We use Anthropic’s [endpoint for clients of OpenAI](https://platform.claude.com/docs/en/api/openai-sdk) instead. Anthropic calls it a way to test and compare models and no long-term solution, which fits an evaluation. The provider type is `openai`, because the gateway refuses the type `anthropic` with this format (`APIFormatUnsupported`, seen on 2026-12-28). Decide again before a wider audience.
- **Nemotron** — NVIDIA is not among the providers that Red Hat names. Its API follows the one of OpenAI, so the provider type is `openai` with NVIDIA’s address. This is our own combination, and it works since 2026-12-28. NVIDIA lists Nemotron 3 Ultra, but refused it to our account with 404 on that day, so we use Nemotron 3.5 Super. NVIDIA calls the model by another name in its answers, and the usage pages show that one: `private/nvidia/nemotron-3.5-super-120b-a12b`.
- **Names** — OpenShift AI names the route after the model, so the name has to fit DNS. The gateway passes on the model name of the caller and does not replace it by `targetModel`, as seen on 2026-12-28. If the provider uses another name, `modelName` holds it, and callers write that one: `nvidia/nemotron-3.5-super-vl-120b-a12b`.
- **One address for all** — Call `/v1/chat/completions` at the address of MaaS, with the model in the request. Red Hat describes this as [routing by the request body](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_external_model_reference). The address of a single model works for GPT-6 Luna and Claude only. For Nemotron it ends with 403, because its name contains a slash.

**The token budget is no spending limit.** The gateway [counts after each answer](../model-publication/README.md#limitations) and does not count [two kinds of requests](#limitations) in full, so a provider can charge more than the budget suggests. At the prices above a caller can spend up to $0.05 a day on GPT-6 Luna and $0.20 on Claude with counted tokens. Only the provider can limit what it charges, so set [its controls](#limit-the-spending) first.

**The keys** — A [step](../../../../deployment/lib/platform/models.sh) reads `OPENAI_API_KEY`, `ANTHROPIC_API_KEY` and `NVIDIA_API_KEY` from `.env` once and creates the Secrets `openai-api-key`, `anthropic-api-key` and `nvidia-api-key`, with the label that [Red Hat’s procedure](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-route_inference_traffic_to_external_model_providers) requires. It never changes an existing one and never shows the value.

**Promotion** follows the [same lifecycle](../README.md#model-lifecycle) as for private models. It adds a policy and a subscription for consumers in a change of its own.

## Dependencies

[MaaS](../../components/openshift-ai/README.md#models-as-a-service) with its [gateway](../../components/redhat-connectivity-link/README.md#architecture), an account at each provider, and access from the cluster to `api.openai.com`, `api.anthropic.com` and `integrate.api.nvidia.com`. The Role that lets Argo CD write policies comes with [model publication](../model-publication/README.md#deploy). The [MCP servers](../../components/openshift-mcp-servers/README.md) are optional: this project already lets their read-only account look at its models, and without them that permission has no effect. No GPU.

## Deploy

1. Set the [limits at each provider](#limit-the-spending) and create a key for this demo alone.
2. Set the three keys in your own `.env`, as described in [env.example](../../../../env.example). Never put one into a chat, a command or Git.
3. Deploy [stage 11](../../ARCHITECTURE.md#deployment-stages). [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan external-models
```

```bash
./deployment/deploy.sh apply --stage external-models
```

If a key is missing, the command creates the others, names the missing one and stops. Set it and run the same command again.

## Verify

```bash
./deployment/deploy.sh validate --component platform-external-models
```

The [functional test](../../../../deployment/tests/functional/platform-external-models.sh) shows for each model that a missing or invalid key, an account outside the audience and a key for Qwen only are refused, and that the check account gets an answer. It sends one short prompt to each provider, less than a cent in all, but only if you name the component as below. A test of the whole stage ends before that and reports the answer as pending. While Qwen is paused, MaaS issues no key of another subscription. The test then reports that part as pending and ends with exit code 2.

The validation shows that the gateway enforces its policies. That does not show that every token is counted.

```bash
./deployment/deploy.sh test --component platform-external-models
```

**After the first deployment**, a person compares the usage record of each model with the usage in the answer of its provider, for a plain and a streamed chat, and asks `/v1/responses` once. That answers [EXT-1](#limitations) for all three.

**Evidence for GPT-6 Luna, 2026-12-26** — Requests from the account `model-checks`, compared with the usage that OpenAI reported in each answer:

| Request | Result | Usage record |
| --- | --- | --- |
| Without a key, with an invalid key | 401 | No user, no tokens |
| Account outside the audience | 403 | No user, no tokens |
| Three plain chats | 23 tokens each | 23 tokens each, with the account and the subscription |
| Streamed chat, with and without `include_usage` | Answered | 23 tokens each |
| `/v1/responses` | Answered, 15 tokens | **None**, see [EXT-1](#limitations) |
| `/v1/messages`, `/v1/completions`, an unknown path | 404 | No tokens |

Through the proxy of the [personal usage dashboard](../../components/openshift-ai/README.md#usage-dashboards), `model-checks` found its own records only, and three other accounts found none.

**Present environment, 2026-12-28** — A caller without a key or with an invalid one gets 401 from all three. An account outside the audience and a key for Qwen only get 403. Tokens in the answer of the provider, compared with the counter of the token budget more than a minute later:

| Request | GPT-6 Luna | Claude Sonnet 5.5 | Nemotron 3.5 Super |
| --- | --- | --- | --- |
| Plain chat | **Not counted**, in seven requests | Counted | Counted |
| Streamed chat, with and without `include_usage` | **Counted in three of six requests** | Counted | Counted |
| Streamed chat with `continuous_usage_stats` | Refused by OpenAI with 400 | Counted | Seems to count [only the input](#limitations) |
| `/v1/responses` | **Not counted** | Refused by Anthropic with 404 | Counted |

**Counter and usage log compared, 2026-12-29** — From the records of the day before, without a new request. The usage log, which the [usage dashboards](../../components/openshift-ai/README.md#usage-dashboards) read, holds all 13 answered chats of GPT-6 Luna, each with its tokens: 431 in all. The counter of the budget reached 138, which is three streamed chats. For Claude both show 358 tokens for the same six chats. Pods of the gateway that missed GPT-6 Luna counted Claude or Nemotron, so no single pod is at fault.

## Operations

### Limit the spending

These controls belong to the account at the provider, so its owner sets them. From here nobody can see whether they are set.

**OpenAI** (documentation read on 2026-12-26)

1. **Enforce a hard limit.** OpenAI offers [spend limits](https://developers.openai.com/api/docs/guides/spend-limits) for each month on the organization, the project and the key. By default they only send an alert. Turn on **Enforce a hard limit** for a project of this demo alone. The owner agreed $5 a month. Requests then fail with 429. OpenAI does not enforce it instantly, so the bill can end slightly above it. A [prepaid balance](https://help.openai.com/en/articles/8264644-how-can-i-set-up-prepaid-billing) is no replacement, because it is no instant cutoff either and reloads by default.
2. **Restrict the key.** A [restricted key](https://help.openai.com/en/articles/9186755-managing-projects-in-the-api-platform) has separate permissions for [chat completions and for the Responses API](https://developers.openai.com/api/docs/guides/rbac). Allow requests for **Model capabilities** and set **Responses API** and everything else to **None**. This limits what a stolen key can do. Do not count on it to close the [uncounted endpoint](#limitations).
3. **Allow one model.** In the limits of the project, allow `gpt-6-luna` only.

**Anthropic** (documentation read on 2026-12-28)

1. **Create a workspace** for this demo alone, and the key inside it. A key of a [workspace](https://platform.claude.com/docs/en/manage-claude/workspaces) reaches only that workspace.
2. **Set its spend limit** for each month in the console. At the limit, requests [fail with 400](https://platform.claude.com/docs/en/api/rate-limits). Anthropic’s guide does not say how exact the limit is, and does not describe a way to allow one model only.
3. **Turn off auto-reload.** Usage is paid from [prepaid credits](https://support.claude.com/en/articles/8977456-how-do-i-pay-for-my-claude-api-usage) and stops when they are used up, unless the balance reloads by itself.

**NVIDIA** (terms and documentation read on 2026-12-28)

No setting for a spending limit was found. The trial gives credits and stops without them, and only a separate subscription continues it. Use an account without a subscription and without purchased credits. Then nothing can be charged. NVIDIA’s terms forbid confidential, sensitive and personal data.

Then [replace a key](#daily-use) that does not meet this.

### Daily use

- **Call them** — Create a key for the subscription **External model evaluators** and use `/v1/chat/completions`. The models differ in what they accept. The notes come from the providers’ documentation and an earlier project, and only those for GPT-6 Luna were seen here.

  | Model | Tokens | Other settings |
  | --- | --- | --- |
  | `gpt-6-luna` | `max_completion_tokens`, because it refuses `max_tokens` | No temperature of its own. Tools only with `reasoning_effort` set to `none`. |
  | `claude-sonnet-5-5` | Either one | Leave out the temperature and `top_p`, because other values than the default are refused |
  | `nemotron-3-5-super-vl-120b-a12b`, called `nvidia/nemotron-3.5-super-vl-120b-a12b` | Either one, with room for its reasoning before the answer | The shared service answers 429 or 503 when it is busy |

- **Replace a key** — Set the new one in `.env`, delete its Secret in `external-models` and deploy the stage again. Then revoke the old key at the provider.
- **Leave out a provider** — Remove its provider, its model and the two entries for it from Git before the first deployment. Afterwards also delete the resources by name, because Argo CD [never prunes](../../../../deployment/README.md).
- **Add a provider or a model** — Review what leaves the cluster and what it costs, then add an `ExternalProvider`, an `ExternalModel` with its reference, a restricted policy and a budget. It needs approval of the owner.

## Recovery and removal

**In an emergency** — Revoke the key at the provider. That stops every request to it at once. Then take the policy away as described for [private models](../model-publication/README.md#recovery-and-removal). Removing a file from Git alone revokes nothing.

**Remove the component** — Not tested yet. Remove it from Git with approval, delete the subscription, the policy, the references, the models and the providers in that order, then the Secrets, and revoke the keys at the providers. The Role and RoleBinding `rhai-demo-model-inspector` in this project belong to this component as well, although the [MCP servers](../../components/openshift-mcp-servers/README.md) use them. Delete them here. The namespace has to be deleted on purpose.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-28

[platform-external-models ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Provider and model | [Route traffic to external providers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-route_inference_traffic_to_external_model_providers) | API `inference.opendatahub.io/v1alpha1`. Calls through the gateway are [generally available](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes), managing them in the dashboard is a Technology Preview that we do not use. | Functional test | Live, 2026-12-28, for all three: authentication, audience, a key of another subscription and an answer. |
| Dashboard | [Dashboard options](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) | `externalModels` is deprecated and cannot be set on a new installation, so it stays unset | The models appear under AI asset endpoints for `ai-admin` | Pending |
| Limits | [Usage reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) | Tokens count on `/v1/chat/completions` only | Compare the usage of OpenAI’s answer with the usage record | [Compared](#verify) for all three on 2026-12-28. Most chats with GPT-6 Luna are missing in the budget, but not in the usage log. See [EXT-1](#limitations). |

## Limitations

- **EXT-1 · Some answers of GPT-6 Luna are not counted** — On 2026-12-28 the token budget counted [three of its 13 chats](#verify), all streamed. On the previous environment, two days before, it had counted plain chats too. The gateway reads the tokens of every answer, because the usage log has them all, so the loss is between the policy filter and the counter. The cause is unknown, and finding it needs further paid requests. The usage dashboards therefore show what an evaluator used, but the budget does not stop them in time. The [hard limit at OpenAI](#limit-the-spending) is what really limits the cost. The owner accepted this gap too on 2026-12-28, for evaluators only. Besides, `/v1/responses` answers, but MaaS counts no token and writes no usage record, a [known gap](../../components/models-as-a-service/README.md#limitations) of the release. An evaluator could spend more than the budget there, without a trace in the dashboards. Setting `path` on the model does not prevent it. For Qwen we [closed](../qwen3-8-27b/README.md#architecture) such endpoints in its route, but OpenShift AI creates the route of an external model. *Mitigation* — Evaluators only, and the [controls at the provider](#limit-the-spending). The restricted key might not close this endpoint: with our format `openai-chat` the gateway [always translates](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_external_model_reference) a request, so OpenAI may see an ordinary chat request that the key allows. *Accepted* for GPT-6 Luna and evaluators on 2026-12-28 under the [conditions of ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). *Open until* MaaS counts every answer of GPT-6 Luna, or refuses what it does not count. For the others `/v1/responses` is settled: Anthropic refuses it, and MaaS counts it for NVIDIA.
- **Shared limits of the provider** — All callers of a model use one key, so the limits of its provider apply to all of them together.
- **Guardrails** — An `AIGuardrail` on the tenant breaks external models in 3.6, as Red Hat’s [release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) say. We use none.
- **Streamed output can be missing** — A client that streams with `continuous_usage_stats` [pays only for its input](../../components/models-as-a-service/README.md#limitations). This was measured with Qwen. For Nemotron the sums of 2026-12-28 suggest the same. Claude was counted in full, and OpenAI refuses the option. The provider charges for the output in any case.
- **No wider audience before a decision** — Both gaps have to be resolved, or the owner accepts them explicitly, before anyone but evaluators gets access.
- `Ready` means that the configuration is complete. It says nothing about the key or the provider.
