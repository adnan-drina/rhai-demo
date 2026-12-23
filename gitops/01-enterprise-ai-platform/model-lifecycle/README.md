# Model lifecycle

Enterprise AI Platform owns the process for private models and external providers under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). The `platform-model-lifecycle` profile depends on both `platform-core` for storage, MLflow and MaaS and `platform-inference` for serving capabilities. Verify both [readiness gates](../ARCHITECTURE.md#readiness-gates) before deploying a candidate. These are project gates. Implementation, tooling, release-specific support checks and live evidence are pending.

| Stage | Required evidence |
| --- | --- |
| [Onboarding](onboarding/) | Identify source, license, model revision, intended use and data destination. Record the serving configuration, hardware profile or external provider, acceptance criteria and rollback target. |
| [Evaluation](evaluation/) | Restrict candidate access to evaluators through MaaS. Prove ordinary users cannot access it or bypass policy. Test task quality, safety and security with synthetic cases. |
| [Benchmarking](benchmarking/) | Measure latency, throughput, concurrency and resource usage on a fixed workload. Document cost assumptions and any missing price data. |
| [Optimization](optimization/) | Compare changes against the same workload. Recheck affected criteria after runtime, quantization, scaling or hardware changes. Record the final configuration and results. |
| [Promotion](promotion/) | Link the evidence and human decision to the exact candidate and intended use. Verify policies, credential rejection, throttling and usage attribution before allowing the approved audience through MaaS. |

Use shared MLflow for run evidence. Keep real credentials and sensitive payloads outside Git. A successful deployment alone cannot authorize promotion. Keep a failed or unreviewed candidate restricted. When a provider or material configuration changes, repeat the affected tests and obtain renewed approval before switching traffic.

## Operation and retirement

Monitor quality, errors, latency and usage after release. If a release fails, close access to it and restore a previously approved configuration when available. Recheck access and affected profiles. Before retiring a model, identify all consumers, migrate or revoke access and verify the replacement. Follow the [retention and removal procedure](../../../CONTRIBUTING.md#platform-lifecycle).

[Models](../models/README.md) holds individual deployments. These stage directories organize reusable work. No stage is automatically an Argo CD Application.
