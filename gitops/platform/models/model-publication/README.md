# Model publication

Decides which private models people reach through Models-as-a-Service (MaaS), who may call them and how much they may use. It deploys no model.

> **Status, 2026-12-26** — Deployed on the reference cluster on 2026-12-26 in [stage 11](../../ARCHITECTURE.md#deployment-stages), at commit `d997623`. The functional test passes. Access is restricted to evaluators and the automated checks. Developers get access only after the owner [approves the promotion](../README.md#model-lifecycle).

## Architecture

Argo CD owns four resources in [instance/](instance/):

| Resource | What it says |
| --- | --- |
| [MaaSModelRef](instance/qwen3-8-27b.yaml) `qwen3-8-27b` | Qwen is available through MaaS. This grants nobody access. |
| [MaaSAuthPolicy](instance/restricted-access.yaml) `qwen3-8-27b-restricted` | `rhods-admins` and the account `model-checks` may call Qwen |
| [MaaSSubscription](instance/evaluators-subscription.yaml) `evaluators` | 1,000,000 tokens a minute for `rhods-admins`, more than one GPU delivers, so no limit distorts a benchmark |
| [MaaSSubscription](instance/platform-checks-subscription.yaml) `platform-checks` | 3,000 tokens a minute for `model-checks`, so a test can reach the limit with one request |

A caller needs both: a policy that allows the model and a subscription with a budget for it. Without them the gateway [refuses every request](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies). OpenShift AI turns these resources into the policies that Connectivity Link enforces.

**The move of the model** — The same stage changes two other components. [Qwen](../qwen3-8-27b/README.md#access-through-models-as-a-service) moves to the gateway of MaaS, and its project gets the [label](../../cluster-configs/users-and-projects/overlays/maas-publication/private-models.yaml) that lets it attach a route there. They belong together, because without this component nobody could call the model after the move.

**The order does not matter for security.** Argo CD deploys the three at the same time. If the model arrives first, the gateway refuses everyone. If the policies arrive first, they have no route yet.

**Promotion** adds a policy and a subscription for `ai-developers`, in a change of its own. The restricted policy and the model stay as they are.

## Dependencies

[MaaS](../../components/openshift-ai/README.md#models-as-a-service) with its [database](../../components/models-as-a-service/README.md), its [gateway](../../components/redhat-connectivity-link/README.md#architecture) and [Qwen](../qwen3-8-27b/README.md).

## Deploy

Argo CD needs the right to create these three kinds. [Bootstrap](../../../../deployment/bootstrap/README.md#rules-for-component-applications) grants it, so run it again from the reviewed commit **before** you publish that commit.

```bash
./deployment/deploy.sh bootstrap
```

Then publish the commit, review the plan and deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan models-as-a-service
```

```bash
./deployment/deploy.sh apply models-as-a-service
```

Only the route of Qwen changes. On 2026-12-26 its pod kept running through three moves. Expect requests to fail for a short time while the route moves. A Playground that someone made with the former address stops working. Create it again and choose a subscription.

## Verify

```bash
./deployment/deploy.sh validate --component platform-model-publication
```

The [shared validation](../../../../deployment/README.md#validate) checks that the four resources are active. A [step of its own](../../../../deployment/lib/platform/models.sh) adds what they do not say: whether the gateway enforces the resulting policies, and whether anyone added a policy or subscription outside Git. An administrator can do that in the dashboard, and Argo CD would not notice.

The [functional test](../../../../deployment/tests/functional/platform-model-publication.sh) calls the public address, as a client does. It proves that the check account finds the model and gets an answer, that an account outside the audience gets neither, that no endpoint without counted tokens can be reached, and that the former gateway serves nobody. The test of [MaaS](../../components/models-as-a-service/README.md#verify) covers keys, limits and usage.

```bash
./deployment/deploy.sh test --component platform-model-publication
```

## Operations

- **Use it as an evaluator** — Sign in as `ai-admin`, open **Gen AI studio → API keys** and create a key for the subscription **Evaluators** with a short expiry.
- **Change a limit or an audience** — Change it in Git. Argo CD reverts a change of these four resources in the dashboard. More people or another model need the approval of the owner.
- **Add a model** — Give it a `MaaSModelRef`, a restricted policy and a budget here, then follow the [model lifecycle](../README.md#model-lifecycle).

## Recovery and removal

An interrupted deployment continues with the same command.

**Go back to the inference gateway** — Remove the entry `patches` from [overlays/maas](../qwen3-8-27b/overlays/maas/kustomization.yaml) of Qwen and publish the change. The model returns to the access of the Foundation, and MaaS no longer reaches it. This component then reports that its model is not ready. Restore the entry to come back. No stage changes, so the deployment still knows where the cluster stands.

Tested live on 2026-12-26, with `c112f27` back and `198acb2` forward again. Argo CD needed three to four minutes each time. After the move back, the Qwen test passed on the inference gateway and MaaS answered 404. After the return, all seven functional tests of the Platform passed at `198acb2`.

**Close access at once** — `./deployment/deploy.sh gpu pause` stops the model for everyone. Then remove the policy in Git.

Argo CD never prunes. Removal needs owner approval: move the model back first, then delete the subscriptions, the policy and the model reference. Deleting a subscription also revokes its API keys.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-25 · [Release and evidence status](../../README.md#review-status)

[platform-model-publication ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Access | [Authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) | One policy per audience and model | Live, 2026-12-26. The check account gets an answer. An account outside the audience gets 403 and does not see the model. | Aligned |
| Budgets | [Subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard) | Set in Git instead of the dashboard, because the project [declares](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md) its configuration | Live, 2026-12-26. Both are active. The [test of MaaS](../../components/models-as-a-service/README.md#product-alignment) proves the limit. | Aligned |
| Calls | [API calls to models](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) | The tests use temporary keys of 10 minutes and revoke them | Live, 2026-12-26, through the public address | Aligned |
| Endpoints | [Usage reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) | Limits count on `/v1/chat/completions` only. [MAAS-1](../qwen3-8-27b/README.md#limitations) closes the rest. | Live, 2026-12-26. Seven other endpoints cannot be reached, each under three addresses. | Deviation |

## Limitations

- The gateway remembers a key and a subscription for up to a minute. A revoked key or a removed member can work that long.
- An API key keeps the groups that its owner had when it was created. Revoke the key when someone leaves a group.
- Red Hat calculates limits after each answer. One long answer can therefore exceed the budget, and the next request is refused.
