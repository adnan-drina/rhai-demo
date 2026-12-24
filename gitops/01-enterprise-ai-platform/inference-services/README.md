# Inference services

Everything a private model needs before it can run: a serving runtime, a GPU hardware profile and an authenticated way in.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[Argo CD](application.yaml) owns the hardware profile in [manifests/](manifests/). The other parts have their own owners, and this component checks that they work together.

| Part | Source |
| --- | --- |
| Serving | OpenShift AI’s llm-d with its supported vLLM image, turned on in [Core](../infrastructure/openshift-ai/core/README.md) |
| GPU | The profile `nvidia-rtx-pro-6000`, which sends models to the [GPU queue](../infrastructure/compute/gpu-quotas/README.md) |
| Way in | The [internal gateway](../governance/maas-operators/README.md#architecture) with OpenShift tokens |

Each [model](../models/README.md) keeps its own runtime settings, so results can be reproduced. No settings are tuned here in advance.

## Dependencies

[GPU quotas](../infrastructure/compute/gpu-quotas/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-inference-services --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-inference-services
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-inference-services
```

[validate.sh](validate.sh) checks the hardware profile, the serving controllers, the presets and the gateway. It fails if a model is reachable through the gateway without authentication. OpenShift AI adds that authentication when the first model uses the gateway.

## Operations

- **Restart** — Run the verification, then check each model.
- **Change the hardware profile** — It affects new deployments from the dashboard. Models in Git keep their own requests.
- **Upgrade** — A new OpenShift AI release brings a new vLLM image. Repeat the model checks afterwards.

## Recovery and removal

An interrupted deployment continues with the same command. Nothing here stores data. If the authentication check fails, pause the models first and look for the cause second. Removal needs owner approval and comes after every model.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-24 · [Release and evidence status](../README.md#review-status)

[platform-inference-services ownership](../ARCHITECTURE.md#mandatory-components) · [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Serving | [Distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) | llm-d from the start, so the same deployment continues into Task 006. | Run the first model. | Pending |
| Authentication | [Authentication for llm-d](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configuring_authentication_for_llmd) | OpenShift AI manages the policy on the gateway. | Check that calls without a token or permission are refused. | Pending |
| Hardware profile | [Hardware profiles](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-header_set_up_hardware_profiles_and_accelerators) | A profile that names a queue cannot also set a node selector or toleration. The queue’s flavor does that. | Deploy through the queue. | Pending |
| Leader Worker Set | [Component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) | Not needed for one GPU. See [Core](../infrastructure/openshift-ai/core/README.md#product-alignment). | None until a model spans several nodes. | Pending |

## Limitations

- With one GPU a model cannot scale out. An update stops the old copy before it starts the new one.
