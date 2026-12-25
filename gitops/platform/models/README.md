# Models

Each model has its own component here. It names the exact artifact, its runtime settings and who may use it. The artifact must be registered in [`demo-registry`](../components/model-registry/README.md) first.

| Model | Purpose | Access |
| --- | --- | --- |
| [Qwen3.8 27B](qwen3-8-27b/README.md) | First private model | Administrators and automated checks, until Task 006 publishes it |

Task 006 adds two components beside them. `platform-model-publication` publishes approved private models through Models-as-a-Service (MaaS). `platform-external-models` adds approved external providers, which need an explicit review of what leaves the cluster. Follow the [component contract](../../../docs/decisions/0012-modular-component-and-deployment-contract.md) for a new model.

## Model lifecycle

Enterprise AI Platform owns the process for private models and external providers under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). The `openshift-ai-foundation` profile covers onboarding and a restricted deployment. `models-as-a-service` adds qualification and publication. Verify the [readiness gates](../ARCHITECTURE.md#readiness-gates) for each step. These are project gates. [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) separates this qualification from the advanced evaluation of Enterprise Data. Implementation, tooling, release-specific support checks and live evidence are pending.

| Stage | Required evidence |
| --- | --- |
| Onboarding | Identify source, license, model revision, intended use and data destination. Record the serving configuration, hardware profile or external provider, acceptance criteria and rollback target. State whether the intended use needs advanced evidence. |
| Evaluation | Restrict candidate access to evaluators through MaaS. Prove ordinary users cannot access it or bypass policy. Test task quality, safety and security with synthetic cases. |
| Benchmarking | Measure latency, throughput, concurrency and resource usage on a fixed workload. Document cost assumptions and any missing price data. Use the shared [benchmark definitions](../components/evalhub/README.md#architecture). |
| Optimization | Compare changes against the same workload. Recheck affected criteria after runtime, quantization, scaling or hardware changes. Record the final configuration and results. |
| Promotion | Link the evidence and human decision to the exact candidate and intended use, including any advanced evidence that it requires. Missing required evidence blocks promotion. Verify policies, credential rejection, throttling and usage attribution before allowing the approved audience through MaaS. |

Use shared MLflow for run evidence. Keep real credentials and sensitive payloads outside Git. A successful deployment alone cannot authorize promotion. Neither a catalog listing nor a registry entry grants access. Keep a failed or unreviewed candidate restricted. When a provider or material configuration changes, repeat the affected tests and obtain renewed approval before switching traffic.

## Operation and retirement

Monitor quality, errors, latency and usage after release. If a release fails, close access to it and restore a previously approved configuration when available. Recheck access and affected profiles. Before retiring a model, identify all consumers, migrate or revoke access and verify the replacement. Follow the [retention and removal procedure](../../../CONTRIBUTING.md#platform-lifecycle).
