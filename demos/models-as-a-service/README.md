# Models-as-a-Service

**Audience** — Platform engineers, model evaluators and application developers.

**Status** — Planned walkthrough for the profile [`models-as-a-service`](../../gitops/platform/ARCHITECTURE.md#deployment-stages). Nothing here has run yet. Verify the screens and responses against the delivered profile before presenting it as demonstrated. See [what is outstanding](#profile-acceptance).

## Why this matters

The order-service team needs a coding assistant. [Enterprise AI Platform](../enterprise-ai-platform/README.md) ended with a model that only its provider could use. Can a developer now use the same Qwen model within a token budget while the Platform team retains control of the deployment?

## What you'll do

Trace one model from restricted evaluation through human approval to its publication. Then change sides: as a developer, find it, create a Playground and use it with a subscription. Show what happens at the limit and how much the subscription consumed.

## Before you begin

- **Starting state** — Start with the [accepted Foundation](../enterprise-ai-platform/README.md#foundation-acceptance). Bring the model digest, the deployment identity and the evidence from immediately before and after the gateway change. See the [readiness gates](../../gitops/platform/ARCHITECTURE.md#readiness-gates) and the [deployment guide](../../deployment/README.md) for setup and recovery.
- **Identities** — Prepare separate sessions for the administrator, an evaluator and `ai-developer`, plus evidence from an account outside the approved audience. The approved policy names the evaluators.
- **Limits of the session** — Use a preapproved test subscription and an authorized test budget. Never grant access, alter shared limits or switch gateways for the presentation.
- **Past decisions** — Replay the evidence for decisions and changes that already happened. If the candidate is awaiting approval, end after step 3. Send a live request only with approval.
- **Data** — The fictional order request goes to the Qwen deployment on the cluster. Keep credentials, private endpoints, raw traces and personal data off screen.
- **Previews and gaps** — Red Hat lists the dashboard flag behind **MaaS governance** as a [Technology Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference). The usage dashboard is one too, and so is the database that comes with a Playground. Foundation already provides **Gen AI studio** and [the OGX Operator](../../gitops/platform/components/openshift-ai/README.md#gen-ai-studio). Task 006 adds the MaaS pages. Have an authorized API client ready in case the Playground is not available.

## Step 1 — Inspect the service behind the endpoint

1. As the administrator, show the deployed revision and the successful checks of the MaaS database, gateway, observability and OpenShift AI configuration.
2. Confirm `ModelsAsAServiceReady=True` and that the required policies report `Enforced=True`.
3. Open **Settings → MaaS governance**. Find the evaluator subscription with its groups, model and token limit. Then open **Authorization policies**. A caller needs both.

**What you should see** — The service is ready, and the subscription identifies a restricted audience and a measurable limit. Stop if a required policy is missing or not enforced. Models can then be [reachable without a key](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation).

## Step 2 — Prove the candidate is restricted

1. Compare the registry version and deployment identity of Qwen with Foundation.
2. Show the move from `openshift-ai-inference` to `maas-default-gateway`, and what happened when the caller that was authorized before tried the old route.
3. Review the evaluator’s successful request and the developer’s denial before promotion.
4. Check the results for a missing and an invalid key.

**What you should see** — The evaluator reaches the same model through MaaS. It was not deployed again. Ordinary developers cannot use the candidate, and the [former route](../../gitops/platform/ARCHITECTURE.md#private-model-serving) no longer serves it. Stop if either restriction fails.

## Step 3 — Explain the promotion decision

1. Open the candidate’s evidence in MLflow. Compare an EvalHub capability result, a [GuideLLM measurement](../../gitops/platform/components/evalhub/README.md#architecture), the agreed quality and safety examples and the cost estimate with the acceptance criteria.
2. Identify the configuration, the model digest, the intended audience and the person who decided.
3. Explain what would change the decision.
4. Show the publication that followed the approval: the authorization policy and the subscription for the developers. Compare the deployment with the one from Foundation. Only its audience changed.

**What you should see** — The evidence and the decision cover exactly the version and configuration being offered. No test result or agent takes this decision. A missing, failed or mismatched decision keeps the [candidate restricted](../../gitops/platform/models/README.md#model-lifecycle). End the demonstration here in that case.

## Step 4 — Discover the approved model as a developer

1. Switch to `ai-developer`. Review the assigned subscription and its limits.
2. Open **Gen AI studio → AI asset endpoints** and select **Demo sandbox**. In Foundation this list was empty. Now find Qwen among the MaaS models.
3. Open the project list. **Private models** is still missing.
4. Keep the actual address of the model private.

**What you should see** — The developer discovers the approved model without getting access to `private-models`. A user outside the approved audience is still denied when calling it.

## Step 5 — Create a Playground and ask for one regression test

1. As `ai-developer`, add Qwen to a playground in **Demo sandbox** and wait for the chat to load.
2. On the **Model** tab, select Qwen and then the approved **Subscription**. A Playground needs no API key, because it uses the quota of the subscription.
3. Send this prompt:

> Write one regression test for a missing order. The service must return HTTP 404 with exactly `{"code":"ORDER_NOT_FOUND"}` and no customer details. An existing order must keep its successful response. Use fictional data only.

**What you should see** — Qwen answers in a project that holds no model and no GPU. Inspect the proposed assertions. A successful response proves access. Assess separately whether the test is useful.

**The same request from an application** — Send the prompt to `/v1/chat/completions` with the approved client and a temporary MaaS key, held privately. Its response includes the token usage, which steps 6 and 7 need.

## Step 6 — Show the subscription limit in action

Use the evidence of the approved, bounded quota test. Avoid generating extra load during the session.

1. Show the configured token limit and its time window.
2. Show the responses that the client received: an allowed request, the HTTP 429 and a successful retry after the window resets.

**What you should see** — The request over the limit received HTTP 429. The same authorized caller recovered after the reset. Distinguish this from a failed authentication, 401, or missing access, 403.

**Say this too** — Token limits cover Chat Completions only. Requests to `/v1/messages` and `/v1/responses` still need a valid key and access, but [neither count nor stop](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) at the limit. Red Hat documents that [a Playground consumes the quota](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground). Confirm it with the counters before you say so.

## Step 7 — Relate the requests to usage metrics

1. Start with the client’s own record from step 6: the time, the HTTP 429 response and the token usage of the allowed requests.
2. As the administrator, open **Observe & monitor → Dashboard → Usage** and select the same interval.
3. Compare the tokens and requests of the test subscription with the client’s record. Then look for a rise in rate-limited requests at the time of the 429.

**What you should see** — The client response proves the refusal. The dashboard shows matching activity in the same interval. Explain any delay before reporting a missing result.

**Say this too** — This is a correlation of totals, not proof of who sent which request. OpenShift AI 3.6 [limits what its metrics can tell](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability):

| Question | What the metrics record |
| --- | --- |
| Tokens used | By subscription and model |
| Requests allowed | By subscription, without the model |
| Requests refused with 429 | A total, without user, subscription or model |
| Which user | Nothing by default, because `captureUser` is `false`. Expect no reliable user names in the dashboard. |

We keep these defaults and add no logging for this step. Attribution to an individual request or user stays **pending** until it is verified. The figures suit showback, not billing. Which parts of the dashboard `ai-admin` can open is [still open](../../BACKLOG.md#task-006-models-as-a-service).

## Step 8 — Check external access only if enabled

External inference is an optional Technology Preview and off by default. Omit this step unless the owner enabled it. Identify the provider and what would leave the cluster. Review the approved synthetic request, the provider’s own access controls and the refusal of an unauthorized caller.

**What you should see** — External inference has its own passing functional evidence. A successful private Qwen call cannot establish this.

## Profile acceptance

This walkthrough explains the result and complements the tests. The [readiness gates](../../gitops/platform/ARCHITECTURE.md#readiness-gates) and [mandatory functional tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages) decide. Passing them approves no model.

| Step | What it confirms | Required evidence, all outstanding |
| --- | --- | --- |
| 1 | A ready service with enforced policies | Readiness gate 6 |
| 2 | Restricted access through one route | Readiness gate 7, `platform-maas` and `platform-model-publication` |
| 3 | Qualification and human approval | Recorded results and the decision for this revision, configuration and audience, readiness gate 8 |
| 4–5 | Developer consumption | `platform-model-publication`: the approved audience gets an answer and others are denied. One visit as `ai-developer` that creates a Playground in `demo-sandbox` and shows its tokens on the subscription. |
| 6 | Quota and throttling | `platform-maas` |
| 7 | Usage by subscription, and 429 responses that match the metrics in time | `platform-maas`. Attribution to an individual request or user is pending and needs its own evidence. |
| 8 | External inference, only when enabled | `platform-external-models` |

The same acceptance on a [fresh environment](../../BACKLOG.md#rhdp-validation) will show that the profile can be reproduced.

## Explore more

These scenes are optional and no part of the acceptance.

- **Company knowledge** — Ask in the Playground what the orders API should return for a missing order. Without access to the company policy the model can only guess. [Enterprise RAG](../enterprise-rag/README.md) shows how it answers from permitted evidence.
- **Inference priority** — As the administrator, show where a subscription gets its priority. Explain which requests go first when the GPU is busy.
- **Generated code and tools** — Review the prompt, parameters and application code in the playground. If an approved MCP server is available, show its **Registered** source without calling a tool. Leave Developer Preview agent saving and deployment off.

## Wrap-up

Ask who approved this model, who can invoke it and how to verify the limit. Compare the two sides: the provider runs one deployment, and the consumer sees a model, a subscription and a budget. Confirm the results for `platform-maas` and `platform-model-publication`, plus `platform-external-models` when enabled.

Delete the Playground, revoke any temporary key created for this session, close the sessions and leave shared subscriptions unchanged. Record the revision and the evidence outside Git, without private details, for comparison after the rebuild.

## References

- [Model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) and [mandatory tests](../../gitops/platform/ARCHITECTURE.md#deployment-stages)
- Red Hat OpenShift AI 3.6 [installation verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation), [subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard), [authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) and [observability](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability)
- Red Hat OpenShift AI 3.6 [model discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models), [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys), [inference requests](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and the [playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-test_maas_models_in_playground)
- [Red Hat AI Services MaaS guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/index.html) inspired the sequence. It covers 3.4 and 3.5, so use the 3.6 documentation for configuration.

## Next demo

Let the approved model work on a real change in [Enterprise AI Development](../enterprise-development/README.md). After the rebuild, return to [Enterprise AI Platform](../enterprise-ai-platform/README.md) on the fresh environment and compare the two deployments.
