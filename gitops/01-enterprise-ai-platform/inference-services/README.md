# Inference services

After `platform-core` is ready, `platform-inference` prepares serving runtimes, model hardware profiles, scaling and tuning capabilities for vLLM and llm-d. Check [inference readiness](../ARCHITECTURE.md#readiness-gates) without deploying a model. The [model lifecycle](../model-lifecycle/README.md) evaluates each model with its chosen settings. Keep shared controller configuration with [OpenShift AI Core](../infrastructure/openshift-ai/core/README.md). Record the selected runtime settings with each [model](../models/README.md) so results can be reproduced.

Before enabling a topology, resolve the [Leader Worker Set prerequisite](../../../BACKLOG.md#platform-ordering) and verify release support. No runtime configuration or hardware profile has been deployed.
