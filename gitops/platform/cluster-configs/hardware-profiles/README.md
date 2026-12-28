# Hardware profiles and inference

Everything a private model needs before it can run: a serving runtime, a GPU hardware profile and an authenticated way in.

> **Status, 2026-12-25** — Deployed on the reference cluster. The gateway enforces authentication, and the first private model uses the GPU profile’s queue.

## Architecture

Argo CD owns the hardware profile in [instance/](instance/). The other parts have their own owners, and this component checks that they work together.

| Part | Source |
| --- | --- |
| Serving | OpenShift AI’s llm-d with its supported vLLM image, turned on in [Core](../../components/openshift-ai/README.md) |
| GPU | The profile `nvidia-rtx-pro-6000`, which sends models to the [GPU queue](../gpu-quotas/README.md) |
| Way in | The [internal gateway](../../components/redhat-connectivity-link/README.md#architecture) with OpenShift tokens |

Each [model](../../models/README.md) keeps its own runtime settings, so results can be reproduced. No settings are tuned here in advance.

## Dependencies

[GPU quotas](../gpu-quotas/README.md).

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan inference-and-evaluation
```

```bash
./deployment/deploy.sh apply inference-and-evaluation
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-inference-services
```

OpenShift AI creates the policy that protects the inference gateway, so no resource in Git reports on it. A [step of its own](../../../../deployment/lib/platform/gateway.sh) checks that it is enforced. It fails if the gateway serves a route without authentication. OpenShift AI adds the policy during the Core deployment, but [only a route can show that it is enforced](../../components/redhat-connectivity-link/README.md#architecture). Before the first model the deployment [creates a temporary one](../../components/redhat-connectivity-link/README.md#operations), and the model waits for the result.

## Operations

- **Restart** — Run the verification, then check each model.
- **Change the hardware profile** — It affects new deployments from the dashboard. Models in Git keep their own requests.
- **Upgrade** — A new OpenShift AI release brings a new vLLM image. Repeat the model checks afterwards.

## Recovery and removal

An interrupted deployment continues with the same command. Nothing here stores data. If the authentication check fails, pause the models first and look for the cause second. Removal needs owner approval and comes after every model.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-24

[platform-inference-services ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Serving | [Distributed inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) | llm-d from the start, so the same deployment continues into Task 006. | Live, 2026-12-25. The [first model](../../models/qwen3-8-27b/README.md#verify) runs on it. | Aligned |
| Authentication | [Authentication for llm-d](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configuring_authentication_for_llmd) | OpenShift AI manages the policy on the gateway. | Live, 2026-12-25. The policy is enforced. The [test of the model](../../models/qwen3-8-27b/README.md#verify) shows that calls without a token or permission are refused. | Aligned |
| Hardware profile | [Hardware profiles](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-header_set_up_hardware_profiles_and_accelerators) | A profile that names a queue cannot also set a node selector or toleration. The queue’s flavor does that. | Live, 2026-12-25. Kueue admitted the first model through the queue of the profile. | Aligned |
| Leader Worker Set | [Component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) | Not needed for one GPU. See [Core](../../components/openshift-ai/README.md#product-alignment). | None until a model spans several nodes. | Not used |

## Limitations

- With one GPU a model cannot scale out. An update stops the old copy before it starts the new one.
