# External models

Offers approved models of external providers through the same gateway, keys and budgets as private ones. The first one is GPT-6 Luna from OpenAI.

> **Status, 2026-12-26** — Prepared in Git, not deployed. It needs a key for OpenAI and approval of the usage cost. After that it is open to evaluators only.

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

**Cost** — OpenAI [lists](https://developers.openai.com/api/docs/models/gpt-6-luna.md) $0.10 for a million input tokens and $0.50 for a million output tokens, read on 2026-12-26. The daily budget therefore costs each caller $0.05 at most. Set a spending limit in the project of the key at OpenAI as well, because the gateway [counts after each answer](../model-publication/README.md#limitations).

**The key** — A [step](../../../../deployment/lib/platform/models.sh) reads `OPENAI_API_KEY` from `.env` once and creates the Secret `openai-api-key`, with the label that [Red Hat’s procedure](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-route_inference_traffic_to_external_model_providers) requires. It never changes an existing one and never shows the value.

**Promotion** follows the [same lifecycle](../README.md#model-lifecycle) as for private models. It adds a policy and a subscription for consumers in a change of its own.

## Dependencies

[MaaS](../../components/openshift-ai/README.md#models-as-a-service) with its [gateway](../../components/redhat-connectivity-link/README.md#architecture), an account at OpenAI, and access from the cluster to `api.openai.com`. The Role that lets Argo CD write policies comes with [model publication](../model-publication/README.md#deploy). The [MCP servers](../../components/openshift-mcp-servers/README.md) are optional: this project already lets their read-only account look at its models, and without them that permission has no effect. No GPU.

## Deploy

1. Create a key in a project at OpenAI that has a small spending limit.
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

The [functional test](../../../../deployment/tests/functional/platform-external-models.sh) shows that a missing or invalid key, an account outside the audience and a key of another subscription are refused, and that the check account gets an answer. It sends one short prompt to OpenAI.

```bash
./deployment/deploy.sh test --component platform-external-models
```

## Operations

- **Call it** — Create a key for the subscription **External model evaluators** and use `/v1/chat/completions`. GPT-6 Luna refused `max_tokens` and a temperature of its own in an earlier project, so send `max_completion_tokens` and no temperature. OpenAI supports tools on this endpoint only with `reasoning_effort` set to `none`.
- **Replace the key** — Set the new one in `.env`, delete the Secret `openai-api-key` in `external-models` and deploy the stage again. Then revoke the old key at OpenAI.
- **Add a provider or a model** — Review what leaves the cluster and what it costs, then add an `ExternalProvider`, an `ExternalModel` with its reference, a restricted policy and a budget. It needs approval of the owner.

## Recovery and removal

**In an emergency** — Revoke the key at OpenAI. That stops every request at once. Then take the policy away as described for [private models](../model-publication/README.md#recovery-and-removal). Removing a file from Git alone revokes nothing.

**Remove the component** — Not tested yet. Remove it from Git with approval, delete the subscription, the policy, the reference, the model and the provider in that order, then the Secret, and revoke the key at OpenAI. The namespace has to be deleted on purpose.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-26 · [Release and evidence status](../../README.md#review-status)

[platform-external-models ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Provider and model | [Route traffic to external providers](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-route_inference_traffic_to_external_model_providers) | API `inference.opendatahub.io/v1alpha1`. Calls through the gateway are [generally available](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes), managing them in the dashboard is a Technology Preview that we do not use. | Functional test | Pending |
| Dashboard | [Dashboard options](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) | `externalModels` is deprecated and cannot be set on a new installation, so it stays unset | The model appears under AI asset endpoints for `ai-admin` | Pending |
| Limits | [Usage reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) | Tokens count on `/v1/chat/completions` only | Compare the usage of OpenAI’s answer with the usage record | Pending |

## Limitations

- **Other endpoints** — For Qwen we [closed](../qwen3-8-27b/README.md#limitations) the endpoints whose tokens nobody counts. OpenShift AI creates the route of an external model, so those rules do not cover it. Check them live before anyone but evaluators gets access.
- **Shared limits of the provider** — All callers use one key, so OpenAI’s own limits apply to all of them together.
- **Guardrails** — An `AIGuardrail` on the tenant breaks external models in 3.6, as Red Hat’s [release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) say. We use none.
- One kind of streaming request [counts only its input](../../components/models-as-a-service/README.md#limitations). OpenAI still charges for the output.
- `Ready` means that the configuration is complete. It says nothing about the key or the provider.
