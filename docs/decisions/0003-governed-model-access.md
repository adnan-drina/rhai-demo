# 0003 · Governed model access, qualification and promotion

**Status** — Accepted by the project owner as part of the founding baseline recorded on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved making this record the only source for model qualification, promotion and token accounting exceptions, which ADR 0021 held before. No restriction or exception changed. Git holds the earlier amendments.

## Context

Applications, development tools and agents need a consistent way to consume private and approved external models. A model can change more often than the cluster that serves it. A running model shows neither that it is good enough for its use nor who may call it.

## Decision

Route every consumer request through Models-as-a-Service (MaaS), for private and external models alike. A person approves a model for its intended use before consumers get access.

### Access

- **Platform owns the controls**: the gateway, identity, keys, quotas, rate limits and usage. Administrators and developers keep separate permissions.
- **Access controls are never proportional.** Authentication, authorization, usage attribution, quota enforcement and isolation through MaaS are mandatory for every model. Only the two [exceptions for uncounted usage](#exceptions-for-uncounted-usage) apply.
- **Candidates are for evaluators.** Every evaluation reaches a candidate through restricted MaaS access. Consumers get access only after the promotion.
- **One exception before MaaS is active.** Only administrators and automated functional checks may call a private model then. They authenticate at a gateway that is reachable only inside the cluster. This serves administration and functional testing, never qualification. It ends when the model moves to the MaaS gateway.

### External models

The owner approved GPT-6 Luna from OpenAI on 2026-12-26, and Claude from Anthropic and Nemotron from NVIDIA on 2026-12-28, for evaluators only. External models follow the same process and criteria as private ones, and they live in a project of their own.

- **Data** — Send harmless demonstration text only, never private cluster information, credentials, source code or customer data. Never connect a tool that inspects the cluster to an external model.
- **Spending** — Nobody sends a request to a provider until the owner has confirmed the [limit there](../../gitops/platform/models/external-models/README.md#limit-the-spending): a hard limit at OpenAI, a spend limit of the workspace at Anthropic, and at NVIDIA a trial account without purchased credits, because no limit is offered there.

### Qualification and promotion

**Qualification is proportional to the intended use and the demonstrated risks.** It answers whether a model is good, fast and economical enough for one named purpose. A coding assistant is therefore measured on code, not on a general catalog of tests. If a use or a demonstrated risk calls for advanced evidence, such as security testing, that becomes a requirement for this use. Otherwise a first model does not wait for it.

1. **Agree on the criteria first.** Platform sets the evidence for each intended use. The owner agrees on the criteria before deciding.
2. **Qualify the candidate** through restricted MaaS access. Missing or failed evidence blocks the promotion.
3. **Obtain human approval** of the exact model revision, its serving configuration, the intended use and the audience. Platform is responsible for the promotion decision and records it.
4. **Open access as a separate change**, and retain a recovery path.

An approval stays valid when the same revision is deployed again, with its approved configuration and audience. A new revision or a material change needs qualification and approval again before consumers switch to it.

The [model lifecycle](../../gitops/platform/models/README.md#model-lifecycle) describes the procedure. [ADR 0021](0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation) says which evaluation belongs to Platform and which to Enterprise Data.

### Cut answers and invalid runs

- **A cut answer proves nothing about capability.** A problem that ends at a generation limit is inconclusive for the capability of a model, and a valid result for its performance under that limit.
- **A score supports a promotion only if it meets the threshold with every cut problem counted as unsolved.** If cut problems could change the outcome, the score is inconclusive: it neither qualifies nor disqualifies the model. The promotion stays pending until there is better evidence or the owner approves an exception.
- **A failure of the evaluation infrastructure makes a run invalid.**
- **Original results stay in MLflow.** No score is recalculated from completed answers only.

### Exceptions for uncounted usage

OpenShift AI does not count every kind of request. The owner accepted these two gaps on 2026-12-28 for demonstrations with synthetic data. Authentication, authorization and isolation have no exception.

| | Private model Qwen | External models |
| --- | --- | --- |
| **Accepted gap** | The output of a client that streams with [`continuous_usage_stats`](../../gitops/platform/components/models-as-a-service/README.md#limitations) | The same, every request to [`/v1/responses`](../../gitops/platform/models/external-models/README.md#limitations), and the chats of GPT-6 Luna that do not stream |
| **Audience** | The developer group of the demo, once the owner has approved the promotion | Evaluators only |
| **Condition** | Our own applications use a setting that counts in full | The confirmed [spending limit](#external-models) at the provider, and harmless demonstration text only |
| **Ends** | When the product counts such requests, or before real users or real data | The same, and before anyone but evaluators gets access |

Neither exception promotes a model or approves a cost. Test both gaps again at every upgrade.

### Withdrawal

Keep a rejected or unreviewed candidate restricted. If an approved model fails in use, close access to it and restore a previously approved configuration when there is one. Before retiring a model, identify its consumers, then migrate them or revoke their access. The [models guide](../../gitops/platform/models/README.md#operation-and-retirement) holds the steps.

## Consequences

- A demo cannot introduce a direct endpoint as a fallback.
- Document which provider processes prompts. Governed external inference still sends content outside the platform.
- A model can change independently of the shared services.

[Current decisions and approval process](../README.md)
