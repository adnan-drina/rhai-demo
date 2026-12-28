# External models

Offers approved models of external providers through the same gateway, keys and token budgets as private ones. The first one is GPT-6 Luna from OpenAI.

> **Status, 2026-12-26** — Deployed on the reference cluster and open to evaluators only. External inference is operational for them. [Authentication and usage](#verify) have been verified for chat requests. Still pending are the refusal of a key of another subscription, which needs a running Qwen, and the enforcement of the [spending restrictions at OpenAI](#limit-the-spending-at-openai). MaaS does not count [every kind of request](#limitations). The model is not qualified, so nobody else gets access.

**Every request leaves the cluster.** OpenAI processes the prompt and the answer. Send harmless demonstration text only. Never send information about this cluster, credentials, source code or customer data, and never connect the [tools that inspect the cluster](../../components/openshift-mcp-servers/README.md) to an external model.

## Architecture

| Resource in [instance/](instance/) | What it says |
| --- | --- |
| [Project](instance/namespace.yaml) `external-models` | Keeps external models apart from private ones. Administrators can [look, but not change anything or read the key](instance/readers.yaml). |
| [ExternalProvider](instance/openai.yaml) `openai` | Where the provider is and which Secret holds its key |
| [ExternalModel and MaaSModelRef](instance/gpt-6-luna.yaml) `gpt-6-luna` | The model and its publication through MaaS. This grants nobody access. |
| [MaaSAuthPolicy](instance/restricted-access.yaml) `gpt-6-luna-restricted` | `rhods-admins` and the accounts `model-evaluator` and `model-checks` may call it |
| [MaaSSubscription](instance/evaluators-subscription.yaml) `external-evaluators` | 100,000 tokens in 24 hours for each of them |

A request goes to the MaaS gateway with a MaaS key. The gateway checks the key, the policy and the budget, replaces the key by the one of the provider and sends the request to OpenAI. Callers never see the key of the provider.

**Cost** — OpenAI [lists](https://developers.openai.com/api/docs/models/gpt-6-luna.md) $0.10 for a million input tokens and $0.50 for a million output tokens, read on 2026-12-26. At these prices 100,000 counted tokens cost up to $0.05.

**The token budget is no spending limit.** The gateway [counts after each answer](../model-publication/README.md#limitations) and does not count [two kinds of requests](#limitations) in full, so OpenAI can charge more than the budget suggests. Only OpenAI can limit what it charges. Set [both of its controls](#limit-the-spending-at-openai).

**The key** — A [step](../../../../deployment/lib/platform/models.sh) reads `OPENAI_API_KEY` from `.env` once and creates the Secret `openai-api-key`, with the label that [Red Hat’s procedure](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-route_inference_traffic_to_external_model_providers) requires. It never changes an existing one and never shows the value.

**Promotion** follows the [same lifecycle](../README.md#model-lifecycle) as for private models. It adds a policy and a subscription for consumers in a change of its own.

## Dependencies

[MaaS](../../components/openshift-ai/README.md#models-as-a-service) with its [gateway](../../components/redhat-connectivity-link/README.md#architecture), an account at OpenAI, and access from the cluster to `api.openai.com`. The Role that lets Argo CD write policies comes with [model publication](../model-publication/README.md#deploy). The [MCP servers](../../components/openshift-mcp-servers/README.md) are optional: this project already lets their read-only account look at its models, and without them that permission has no effect. No GPU.

## Deploy

1. Create a project at OpenAI for this demo alone, with a hard limit and a restricted key as described [below](#limit-the-spending-at-openai).
2. Set `OPENAI_API_KEY` in your own `.env`, as described in [env.example](../../../../env.example). Never put it into a chat, a command or Git.
3. Deploy [stage 14](../../ARCHITECTURE.md#deployment-stages). [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan platform-extensions
```

```bash
./deployment/deploy.sh apply --stage platform-extensions
```

Without the key the command stops here with exit code 2. Set it and run the same command again.

## Verify

```bash
./deployment/deploy.sh validate --component platform-external-models
```

The [functional test](../../../../deployment/tests/functional/platform-external-models.sh) shows that a missing or invalid key, an account outside the audience and a key of another subscription are refused, and that the check account gets an answer. It sends one short prompt to OpenAI, but only if you name the component as below. A test of the whole stage ends before that and reports the answer as pending. While Qwen is paused, MaaS issues no key of another subscription. The test then reports that part as pending and ends with exit code 2.

The validation shows that the gateway enforces its policies. That does not show that every token is counted.

```bash
./deployment/deploy.sh test --component platform-external-models
```

**Evidence, 2026-12-26** — Requests from the account `model-checks`, compared with the usage that OpenAI reported in each answer:

| Request | Result | Usage record |
| --- | --- | --- |
| Without a key, with an invalid key | 401 | No user, no tokens |
| Account outside the audience | 403 | No user, no tokens |
| Three plain chats | 23 tokens each | 23 tokens each, with the account and the subscription |
| Streamed chat, with and without `include_usage` | Answered | 23 tokens each |
| `/v1/responses` | Answered, 15 tokens | **None**, see [EXT-1](#limitations) |
| `/v1/messages`, `/v1/completions`, an unknown path | 404 | No tokens |

Through the proxy of the [personal usage dashboard](../../components/openshift-ai/README.md#usage-dashboards), `model-checks` found its own records only, and three other accounts found none. **Pending** — The refusal of a key of another subscription. It needs a running Qwen.

## Operations

### Limit the spending at OpenAI

Both controls belong to the account at OpenAI, so its owner sets them. From here nobody can see whether they are set. OpenAI’s documentation was read on 2026-12-26.

1. **Enforce a hard limit.** OpenAI offers [spend limits](https://developers.openai.com/api/docs/guides/spend-limits) for each month on the organization, the project and the key. By default they only send an alert. Turn on **Enforce a hard limit** for the project and set a small amount. Requests then fail with 429. OpenAI does not enforce it instantly, so the bill can end slightly above it. A [prepaid balance](https://help.openai.com/en/articles/8264644-how-can-i-set-up-prepaid-billing) is no replacement, because it is no instant cutoff either and reloads by default.
2. **Restrict the key.** A [restricted key](https://help.openai.com/en/articles/9186755-managing-projects-in-the-api-platform) has separate permissions for [chat completions and for the Responses API](https://developers.openai.com/api/docs/guides/rbac). Allow requests for **Model capabilities** and set **Responses API** and everything else to **None**. This limits what a stolen key can do. Do not count on it to close the [uncounted endpoint](#limitations).
3. **Allow one model.** In the limits of the project, allow `gpt-6-luna` only.

Then [replace the key](#daily-use) if the present one is not restricted.

### Daily use

- **Call it** — Create a key for the subscription **External model evaluators** and use `/v1/chat/completions`. GPT-6 Luna refuses `max_tokens`, so send `max_completion_tokens`. It refused a temperature of its own in an earlier project, which was not tested again. OpenAI supports tools on this endpoint only with `reasoning_effort` set to `none`.
- **Replace the key** — Set the new one in `.env`, delete the Secret `openai-api-key` in `external-models` and deploy the stage again. Then revoke the old key at OpenAI.
- **Add a provider or a model** — Review what leaves the cluster and what it costs, then add an `ExternalProvider`, an `ExternalModel` with its reference, a restricted policy and a budget. It needs approval of the owner.

## Recovery and removal

**In an emergency** — Revoke the key at OpenAI. That stops every request at once. Then take the policy away as described for [private models](../model-publication/README.md#recovery-and-removal). Removing a file from Git alone revokes nothing.

**Remove the component** — Not tested yet. Remove it from Git with approval, delete the subscription, the policy, the reference, the model and the provider in that order, then the Secret, and revoke the key at OpenAI. The Role and RoleBinding `rhai-demo-model-inspector` in this project belong to this component as well, although the [MCP servers](../../components/openshift-mcp-servers/README.md) use them. Delete them here. The namespace has to be deleted on purpose.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-26

[platform-external-models ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Provider and model | [Route traffic to external providers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-route_inference_traffic_to_external_model_providers) | API `inference.opendatahub.io/v1alpha1`. Calls through the gateway are [generally available](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes), managing them in the dashboard is a Technology Preview that we do not use. | Functional test | Authentication, audience and an answer verified on 2026-12-26. Key of another subscription pending. |
| Dashboard | [Dashboard options](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) | `externalModels` is deprecated and cannot be set on a new installation, so it stays unset | The model appears under AI asset endpoints for `ai-admin` | Pending |
| Limits | [Usage reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) | Tokens count on `/v1/chat/completions` only | Compare the usage of OpenAI’s answer with the usage record | Equal for chats on 2026-12-26. See [EXT-1](#limitations). |

## Limitations

- **EXT-1 · Responses are not counted** — `/v1/responses` answers, but MaaS counts no token and writes no usage record, a [known gap](../../components/models-as-a-service/README.md#limitations) of the release. An evaluator could spend more than the budget there, without a trace in the dashboards. Setting `path` on the model does not prevent it. For Qwen we [closed](../qwen3-8-27b/README.md#architecture) such endpoints in its route, but OpenShift AI creates the route of an external model. *Mitigation* — Evaluators only, and the [two controls at OpenAI](#limit-the-spending-at-openai). The restricted key might not close this endpoint: with our format `openai-chat` the gateway [always translates](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_external_model_reference) a request, so OpenAI may see an ordinary chat request that the key allows. *Accepted* for evaluators on 2026-12-28 under the [conditions of ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). *Open until* one request to `/v1/responses` with the restricted key is refused, or MaaS counts it.
- **Shared limits of the provider** — All callers use one key, so OpenAI’s own limits apply to all of them together.
- **Guardrails** — An `AIGuardrail` on the tenant breaks external models in 3.6, as Red Hat’s [release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) say. We use none.
- **Streamed output can be missing** — A client that streams with `continuous_usage_stats` [pays only for its input](../../components/models-as-a-service/README.md#limitations). This was measured with Qwen, not with this model. OpenAI charges for the output in any case, and no permission at OpenAI prevents it.
- **No wider audience before a decision** — Both gaps have to be resolved, or the owner accepts them explicitly, before anyone but evaluators gets access.
- `Ready` means that the configuration is complete. It says nothing about the key or the provider.
