# Models

Each model has its own component here. It names the exact artifact, its runtime settings and who may use it. The artifact must be registered in [`demo-registry`](../components/model-registry/README.md) first.

| Model | Purpose | Access |
| --- | --- | --- |
| [Qwen3.8 27B](qwen3-8-27b/README.md) | First private model | Evaluators, automated checks and, since the [promotion](qwen3-8-27b/README.md#promotion-decision), the developers of the demonstration |
| [Qwen3.8 27B FP8](qwen3-8-27b-fp8/README.md) | Compared with the first model and [not promoted](qwen3-8-27b-fp8/README.md#decision-2026-12-30). Its guide holds the results, and Git no longer deploys it. | Nobody |
| [GPT-6 Luna, Claude Sonnet 5.5 and Nemotron 3.5 Super VL](external-models/README.md) | External models of OpenAI, Anthropic and NVIDIA, in an optional stage | Evaluators |

[Model publication](model-publication/README.md) offers private models through Models-as-a-Service (MaaS). A new one goes to evaluators first. [External models](external-models/README.md) adds approved providers outside the cluster, which need an explicit review of what leaves it. Follow the [component contract](../../../docs/decisions/0012-modular-component-and-deployment-contract.md) for a new model.

## Model lifecycle

Enterprise AI Platform owns the process for private models and external providers under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). The `openshift-ai-foundation` profile covers onboarding and a restricted deployment. `models-as-a-service` adds qualification and publication. The [readiness gates](../ARCHITECTURE.md#readiness-gates) say when the Platform can serve a model. They qualify none. [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) makes qualification proportional to the intended use and leaves advanced security evaluation to later solution work.

**Model Catalog → Model Registry → private deployment → restricted MaaS access → qualification → evidence in MLflow → human approval → governed publication**

| Stage | Required evidence |
| --- | --- |
| Onboarding | Identify source, license, model revision, intended use and data destination. Record the serving configuration, hardware profile or external provider, and rollback target. Name the evidence that this use needs. |
| Restricted access | Restrict the candidate to evaluators through MaaS. Prove that ordinary users cannot reach it, bypass policy or start an evaluation with the credential of an evaluator. |
| Performance | Measure latency, throughput, concurrency and resource usage on a fixed workload. Use the shared [benchmark definitions](../components/evalhub/README.md#architecture). |
| Capability | Measure the intended task with a standard benchmark. A person also reviews one practical example, except for the first [Qwen qualification](qwen3-8-27b/README.md#qualification). |
| Cost | Estimate the GPU cost from the measured throughput. State the price and every assumption. |
| Promotion | Agree on the criteria before the decision. Link the evidence and the human decision to the exact model revision, serving configuration and intended use. Missing required evidence blocks promotion. Verify policies, credential rejection, throttling and usage attribution before allowing the approved audience through MaaS. |

[Qwen](qwen3-8-27b/README.md#qualification) was the first to go through it. Optimization is separate work: compare each change with the baseline on the same workload.

MLflow holds the evidence, including the decision. No result promotes a model by itself. Keep real credentials and sensitive payloads outside Git. A successful deployment alone cannot authorize promotion. Neither a catalog listing nor a registry entry grants access. Keep a failed or unreviewed candidate restricted. Its rejection does not make the Platform less ready. When a provider, a model revision or a material part of the configuration changes, repeat the affected tests and obtain renewed approval before switching traffic. An approved revision may be deployed again with its approved consumer access, for example on a fresh environment, without a new qualification.

## Operation and retirement

Monitor quality, errors, latency and usage after release. If a release fails, close access to it and restore a previously approved configuration when available. Recheck access and affected profiles. Before retiring a model, identify all consumers, migrate or revoke access and verify the replacement. Follow the [retention and removal procedure](../../../CONTRIBUTING.md#platform-lifecycle).
