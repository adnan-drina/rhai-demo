# Model publication

Decides which private models people reach through Models-as-a-Service (MaaS), who may call them and how much they may use. It deploys no model.

> **Status, 2026-12-28** — Deployed on the reference cluster on 2026-12-26 in [stage 10](../../ARCHITECTURE.md#deployment-stages), at commit `d997623`. Corrections after an architecture review followed on the same day: exact paths in the route, narrower rights for Argo CD and stricter checks. The functional test passed with them at `cdaf2d3`. The owner accepted the restricted stage on that day. On 2026-12-28 the owner [approved the promotion](../qwen3-8-27b/README.md#promotion-decision) of Qwen, which adds [developers](#developer-access). Their policy and subscription are active since that day at `a356eb3`, and the functional tests of the publication and of MaaS passed again. At `5ef3faf`, `ai-developer` used Qwen in the [Demo sandbox Playground](../../../../demos/models-as-a-service/README.md#step-6--explore-the-approved-model). At `0772e99`, the same user [called Qwen, reached the limit, recovered and revoked the key](../../../../demos/models-as-a-service/README.md#profile-acceptance). Published again on a [fresh cluster](../../../../demos/models-as-a-service/README.md#fresh-environment) the same day at `ec16f9c`, where both functional tests passed and `ai-developer` repeated these steps.

## Architecture

Argo CD owns nine resources in [instance/](instance/):

| Resource | What it says |
| --- | --- |
| [MaaSModelRef](instance/qwen3-8-27b.yaml) `qwen3-8-27b` | Qwen is available through MaaS. This grants nobody access. |
| [MaaSAuthPolicy](instance/restricted-access.yaml) `qwen3-8-27b-restricted` | `rhods-admins` and the accounts `model-evaluator` and `model-checks` may call Qwen |
| [MaaSAuthPolicy](instance/developers-access.yaml) `qwen3-8-27b-developers` | `ai-developers` may call Qwen |
| [MaaSSubscription](instance/developers-subscription.yaml) `developers` | 6,000 tokens a minute for each developer |
| [MaaSSubscription](instance/coding-assistants-subscription.yaml) `coding-assistants` | 200,000 tokens a minute for each developer, for a [coding assistant in an IDE](#coding-assistants) |
| [MaaSSubscription](instance/evaluators-subscription.yaml) `evaluators` | 1,000,000 tokens a minute for `rhods-admins` and the account of the [automated qualification](../../components/evalhub/README.md#architecture), more than one GPU delivers, so no limit distorts a benchmark |
| [MaaSAuthPolicy](instance/lightspeed-access.yaml) `qwen3-8-27b-lightspeed` | The service account of [OpenShift Lightspeed](#openshift-lightspeed) may call Qwen |
| [MaaSSubscription](instance/lightspeed-subscription.yaml) `lightspeed` | 200,000 tokens a minute for that account, a [provisional number](#openshift-lightspeed) |
| [MaaSSubscription](instance/platform-checks-subscription.yaml) `platform-checks` | 3,000 tokens a minute for `model-checks`, so a test can reach the limit with one request |

A caller needs both: a policy that allows the model and a subscription with a budget for it. Without them the gateway [refuses every request](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies). OpenShift AI turns these resources into the policies that Connectivity Link enforces.

**The move of the model** — The same stage changes two other components. [Qwen](../qwen3-8-27b/README.md#access-through-models-as-a-service) moves to the gateway of MaaS, and its project gets the [label](../../cluster-configs/users-and-projects/overlays/maas-publication/private-models.yaml) that lets it attach a route there. They belong together, because without this component nobody could call the model after the move.

**The gateway comes first.** Before the stage writes anything, the deployment checks that the gateway already enforces authentication and refuses every model without a limit. After that the order does not matter. Argo CD deploys the three at the same time. If the model arrives first, the gateway refuses everyone. If the policies arrive first, they have no route yet.

**Promotion** added the policy and the subscription for `ai-developers` in a change of its own. The rules of the evaluators and checks and the deployment of the model stayed as they were.

### Developer access

The owner approved this design and then the [promotion](../qwen3-8-27b/README.md#promotion-decision) on 2026-12-28.

| Setting | Agreed value |
| --- | --- |
| Name and display name | `developers`, **Developers** |
| OpenShift group | `ai-developers` |
| Model | Qwen3.8 27B |
| Token limit | 6,000 tokens a minute, no daily limit |
| Subscription priority | 5 |
| Inference priority | 100 |
| External models | No access |
| Project `private-models` | No access |
| API keys | Self-service, short-lived by agreement |

- **No limit on simultaneous requests** — MaaS offers none for each developer. The owner accepts this for the small audience of the demonstration. See the [limitation](#limitations).
- **Lifetime of keys** — The person who creates a key chooses it, and the product accepts [up to 90 days](#limitations). The [walkthrough](../../../../demos/models-as-a-service/README.md#step-7--discover-and-consume-ai-as-a-service) uses the shortest.
- **Uncounted output** — The [exception of ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage) stays. Endpoints that count nothing stay [closed](../qwen3-8-27b/README.md#limitations).

### Coding assistants

> **Status, 2026-12-29** — Active, and Kilo Code uses it. The limit of 200,000 tokens a minute is deployed at `577ed49`, and the gateway enforces it.

The owner approved this subscription and the [use in an IDE](../qwen3-8-27b/README.md#promotion-decision) on 2026-12-28, and the higher limit on 2026-12-29. It adds to **Developers** and changes nothing there.

| Setting | Agreed value |
| --- | --- |
| Name and display name | `coding-assistants`, **Coding assistants** |
| OpenShift group | `ai-developers`, whose [policy](instance/developers-access.yaml) already allows Qwen |
| Token limit | 200,000 tokens a minute for each developer, from the [measurement](#measured-use) of 2026-12-29 |
| Inference priority | 75 |
| Subscription priority | 3, below **Developers**, so that a key without a named subscription keeps the small budget |

- **Choose it when creating the key** — A developer has two budgets now. The key of the assistant belongs to **Coding assistants**, everything else to **Developers**.
- **Streaming that counts** — The assistant must not send `continuous_usage_stats`, because its output would then [not be counted](../../components/models-as-a-service/README.md#limitations). That is a condition of the [exception](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#exceptions-for-uncounted-usage). Compare the counted tokens once with an answer of the assistant.
- **One GPU for everyone** — The budget [reserves nothing](#limitations). Several assistants at once can fill the model, and requests then wait or are refused. The higher limit makes this more likely.

#### Measured use

AI Development measured one small code change with Kilo Code on 2026-12-29, under the limit of 60,000 tokens a minute.

| Requests | Tokens | Duration | Most within 60 seconds | Refused with HTTP 429 |
| --- | --- | --- | --- | --- |
| 11 | 173,163 | 136 seconds | 86,023 | 8, in two bursts of about half a minute |

Kilo Code waited and finished by itself. Without the waits it would need roughly 130,000 tokens a minute. That is an estimate. The new limit leaves room for a larger change.

Under the new limit of 200,000 tokens a minute, AI Development measured a complete task on the same day: a question about the code, a change and its tests.

| Requests | Tokens | Most within 60 seconds | Refused with HTTP 429 |
| --- | --- | --- | --- |
| 15 | 385,254 | 81,409 | None |

The numbers come from Kilo Code. **My Usage** showed 386K tokens, 16 requests and no refusal for the same key over two hours, so MaaS counts what the assistant reports. The limit is enough for one developer.

### OpenShift Lightspeed

> **Status, 2026-12-28** — Deployed at `cb58fa9`. The policy and the subscription are Active, and Lightspeed uses them since `eb572d7`.

The solution AI Ops connects OpenShift Lightspeed to Qwen. It calls the model with a service account of its own, `lightspeed-model-access` in the project `openshift-lightspeed`, and an API key that AI Ops creates.

- **One identity for all questions** — MaaS sees the account and not the person who asks. The usage pages therefore show what Lightspeed uses in total. Who may ask is decided in OpenShift and belongs to AI Ops.
- **The number is provisional** — One question causes several requests, each with the whole conversation, the instructions and the results of tools. With a context of up to 65,536 tokens a single question can use more than 200,000. AI Ops measured three questions on 2026-12-28: 2,367 tokens for one about the cluster, 5,676 with long reasoning, and 21,782 with a search in the documentation. MaaS and vLLM counted the same, and no call was refused. Questions that use cluster tools decide about the budget. Their [first measurements](../../../solutions/ai-ops/components/openshift-lightspeed/README.md#measured-tokens) cover one person.
- **It can wait** — Its inference priority of 75 is below that of a developer in a chat and above a benchmark.
- **It works without the MCP servers** — Those add tools. The connection to the model does not depend on them.

### Two kinds of priority

A subscription has two fields with similar names. They have nothing to do with each other.

| Field | Question that it answers | Here |
| --- | --- | --- |
| `priority` | Which subscription does a new key get if its owner names none? | **Evaluators** 10, **Developers** 5, **Coding assistants** 3, **OpenShift Lightspeed** 2, **Platform checks** 1 |
| `inferencePriority` | Which waiting request does the model answer first? | **Developers** 100, **Coding assistants** and **OpenShift Lightspeed** 75, **Evaluators** 50, **Platform checks** unset, which counts as 0 |

[Inference priority](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard) is a Technology Preview that the owner approved. A higher number goes first, and a negative one goes last. It orders only requests that have to wait. It reserves no capacity, promises no speed and changes no token budget. OpenShift AI writes it into an `InferenceObjective` for the scheduler of the model. That alone changes nothing, because the scheduler lets requests wait only with [flow control](../qwen3-8-27b/README.md#access-through-models-as-a-service), which is off by default.

- **Developers** — They have the highest value, so that people at work go before a benchmark. Their coding assistants come next.
- **External models** — They have no scheduler here. Their status says `NotApplicable`.
- **In effect since 2026-12-28** — At `ea7e8a9` the **Evaluators** report `ObjectiveReconciled` and the **Platform checks** `PriorityUnset`. The scheduler counted their requests with the priorities 50 and 0. That a higher priority goes first under load is not shown.

## Dependencies

[MaaS](../../components/openshift-ai/README.md#models-as-a-service) with its [database](../../components/models-as-a-service/README.md), its [gateway](../../components/redhat-connectivity-link/README.md#architecture) and [Qwen](../qwen3-8-27b/README.md).

## Deploy

Argo CD needs the right to create these three kinds. Two Roles grant it, for the [references](instance/argocd-model-references.yaml) in `private-models` and for the [policies and subscriptions](instance/argocd-access.yaml) in `models-as-a-service`. They allow no deletion. They come with this component and not with bootstrap, because OpenShift AI creates `models-as-a-service` only in stage 08.

Publish the commit, review the plan and deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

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

The [shared validation](../../../../deployment/README.md#validate) checks that the resources are active. A [step of its own](../../../../deployment/lib/platform/models.sh) adds what they do not say: whether the gateway enforces the resulting policies, and whether anyone added a policy or subscription outside Git. An administrator can do that in the dashboard, and Argo CD would not notice.

The [functional test](../../../../deployment/tests/functional/platform-model-publication.sh) calls the public address, as a client does. It proves that the check account finds the model and reaches it under its published name, that an account outside the audience gets a valid list without the model and no answer, that no endpoint without counted tokens can be reached, and that the former gateway serves nobody. The test of [MaaS](../../components/models-as-a-service/README.md#verify) covers keys, limits and usage.

```bash
./deployment/deploy.sh test --component platform-model-publication
```

## Operations

- **Qualify the model** — Run [`deploy.sh qualify`](../../../../deployment/README.md#qualify-a-model), which needs no key from a person.
- **Use it as an evaluator** — Sign in as `ai-admin`, open **Gen AI studio → API keys** and create a key for the subscription **Evaluators** with a short expiry.
- **Check the inference priority** — Three separate questions. The first two need a running Qwen, and the third also needs approval.

  1. *Is it configured?* Expect `ObjectiveReconciled` for **Developers**, **Coding assistants**, **OpenShift Lightspeed** and **Evaluators**, and `PriorityUnset` for **Platform checks**. While the GPU is paused all say `PoolPending`. This says nothing about requests.

     ```bash
     oc get maassubscriptions -n models-as-a-service -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.inferencePriority}{"\t"}{.status.flowControlStatuses[*].reason}{"\n"}{end}'
     ```

  2. *Does the scheduler use it?* Send one request with each subscription. Then look at `/metrics` of the scheduler for `llm_d_epp_flow_control_request_queue_duration_seconds` with the label `priority`. Expect the values 100, 75, 50 and 0. [Red Hat names this metric](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-configure_flow_control) as the sign that requests are classified and queued. `llm_d_epp_flow_control_requests_total` alone is not enough, because it only counts outcomes.
  3. *Does it change the order?* **Not proven.** Requests have to wait for this. Send lasting load with both priorities until `vllm:num_requests_waiting` stays above zero, and compare how long each priority waits. Our gateway [passes too few requests](../qwen3-8-27b/README.md#limitations) for that, so it needs a demonstration that the owner approves.

- **Change a limit or an audience** — Change it in Git. Argo CD reverts a change of these resources in the dashboard. More people or another model need the approval of the owner.
- **Add a model** — Give it a `MaaSModelRef`, a restricted policy and a budget here, then follow the [model lifecycle](../README.md#model-lifecycle).

## Recovery and removal

An interrupted deployment continues with the same command. While the GPU is paused, the model, its reference and the subscriptions that offer nothing else may be not ready. The policies of the gateway must be enforced all the same.

**Removing a file from Git revokes nothing.** Argo CD applies changes, but [never prunes](../../../../deployment/README.md). The resource stays on the cluster and keeps working. Publishing, going back and deleting each need the approval of the owner.

**Take access from someone** — Remove the group or account from the policy and the subscription in Git and publish the change. Argo CD applies it.

**In an emergency** — `./deployment/deploy.sh gpu pause` stops the model for everyone. The access itself stays, so close it before anyone resumes the GPU. To close only one audience, take only its policy:

1. Remove the policies of the [developers](instance/developers-access.yaml), of [Lightspeed](instance/lightspeed-access.yaml) and of the [evaluators and checks](instance/restricted-access.yaml) from Git and publish the change. Otherwise Argo CD creates them again.
2. When the Application is at that commit, an administrator deletes them.

   ```bash
   oc delete maasauthpolicy qwen3-8-27b-developers qwen3-8-27b-lightspeed qwen3-8-27b-restricted -n models-as-a-service
   ```

3. Confirm that no policy for Qwen is left. Those of the [external models](../external-models/README.md) and of a [candidate](../README.md) may remain.

   ```bash
   oc get maasauthpolicies -A
   ```

4. Resume the GPU. *Expect* 403 for a request with a key that worked before. Only then restore access, with a corrected policy.

**Go back to the inference gateway**

1. Remove the entry `patches` from [overlays/maas](../qwen3-8-27b/overlays/maas/kustomization.yaml) of Qwen and publish the change. The model has one route, and it moves as a whole.
2. Check that no way through MaaS is left. *Expect* only `openshift-ai-inference`, and `Failed` for the reference.

   ```bash
   oc get httproute -n private-models -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.parentRefs[*].name}{"\n"}{end}'
   ```

   ```bash
   oc get maasmodelref qwen3-8-27b -n private-models -o jsonpath='{.status.phase}{"\n"}'
   ```

3. Check that the access of the Foundation is back. The test follows the gateway of the model.

   ```bash
   ./deployment/deploy.sh test --component platform-model-qwen3-8-27b
   ```

4. As an evaluator, send one request with an existing key to the MaaS address. *Expect* 404.

The policies, the subscriptions and the reference stay behind. They reach nothing without the route, but they work again as soon as it returns. If the model should not come back, remove them as well.

**Return to MaaS** — First check the gateway, because Argo CD moves the model as soon as the commit arrives. *Expect* `True` for `maas-gateway-auth` and `gateway-default-deny`. Then restore the entry `patches`, publish it and run the test above.

```bash
oc get authpolicy,tokenratelimitpolicy -n openshift-ingress -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.conditions[?(@.type=="Enforced")].status}{"\n"}{end}'
```

Both moves were tested live on 2026-12-26, with `c112f27` back and `198acb2` forward again. Argo CD needed three to four minutes each time. After the move back, the Qwen test passed on the inference gateway and MaaS answered 404. After the return, all seven functional tests of the Platform passed at `198acb2`.

**Remove the publication** — Not tested yet. Go back first, as above. Then:

1. Remove the policies, the subscriptions and the reference from [instance/](instance/) and publish the change. Otherwise Argo CD creates them again.
2. When the Application is at that commit, an administrator deletes them by name. Deleting a subscription also revokes its API keys.

   ```bash
   oc delete maassubscription coding-assistants developers evaluators lightspeed platform-checks -n models-as-a-service
   ```

   ```bash
   oc delete maasauthpolicy qwen3-8-27b-developers qwen3-8-27b-lightspeed qwen3-8-27b-restricted -n models-as-a-service
   ```

   ```bash
   oc delete maasmodelref qwen3-8-27b -n private-models
   ```

3. Confirm that access is closed. *Expect* nothing that names `qwen3-8-27b`, and 404 or 403 for a request with a former key. The external models and a candidate keep their own entries. Do not delete those.

   ```bash
   oc get maassubscriptions,maasauthpolicies,maasmodelrefs -A
   ```

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-25

[platform-model-publication ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0003](../../../../docs/decisions/0003-governed-model-access.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Access | [Authorization policies](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_authorization_policies) | One policy per audience and model | Live, 2026-12-28 at `a356eb3`. The check account gets an answer. An account outside every audience gets 403 and does not see the model. At `5ef3faf`, `ai-developer` received a Playground answer without seeing Private models in Projects. | Aligned |
| Budgets | [Subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard) | Set in Git instead of the dashboard, because the project [declares](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md) its configuration | Live, 2026-12-28 at `a356eb3`. All three are active, and **Developers** reports `ObjectiveReconciled`. At `5ef3faf`, the Portal showed 6,000 tokens per minute. One Playground call charged 349 tokens to Developers. The [MaaS test](../../components/models-as-a-service/README.md#product-alignment) proves throttling for Platform checks only. | Aligned |
| Calls | [API calls to models](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-make_api_calls_to_maas_models) and [API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) | The tests use temporary keys of 10 minutes and revoke them | Live, 2026-12-26, through the public address | Aligned |
| Endpoints | [Usage reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_usage_reference) | Limits count on `/v1/chat/completions` only. [MAAS-1](../qwen3-8-27b/README.md#limitations) closes the rest. | Live, 2026-12-26 at `cdaf2d3`. Seven other endpoints cannot be reached, each under three addresses. The health of the model can be read, its metrics cannot. | Deviation |

## Limitations

- The gateway remembers a key and a subscription for up to a minute. A revoked key or a removed member can work that long.
- A key can live for up to 90 days, which is the setting `API_KEY_MAX_EXPIRATION_DAYS` that OpenShift AI gives `maas-api`, read on 2026-12-28. A shorter lifetime is the choice of its owner.
- An API key keeps the groups that its owner had when it was created. Revoke the key when someone leaves a group.
- Red Hat calculates limits after each answer. One long answer can therefore exceed the budget, and the next request is refused.
- **While the GPU is paused** — OpenShift AI removes the route of a stopped model. All subscriptions for Qwen then report **Failed**, the model reference is not ready, and every call gets 404. Without a route nobody can reach the model, so it has no token limits either. `validate` reports this as pending. With `--deployed` it is accepted, but only while nobody requests a GPU worker, only for the reasons that [MaaS itself gives](https://github.com/red-hat-data-services/models-as-a-service/tree/rhoai-3.6/maas-controller/pkg/controller/maas) for a missing route, and never for the policies of the gateway. A degraded status, or one that does not describe the present configuration, stays a finding. The effect was seen on 2026-12-26. The reasons come from the source, and the stopped FP8 candidate reported exactly these on 2026-12-29. On the same day `validate --deployed` accepted the paused candidate, and `validate` without it stayed pending. The check for degraded and outdated status came after that, so repeat both during the next pause. Validate after `gpu resume` before anyone uses the model.
- **A token budget reserves nothing.** It limits how many tokens one person uses in a time window. It does not limit how many requests run at once, and it keeps no part of the GPU free for others. One person can occupy the model with a few long requests and stay within the budget. Several people within their budgets can fill it too. Requests then wait, or the gateway [refuses them](../../components/redhat-connectivity-link/README.md#limitations). [Inference priority](#two-kinds-of-priority) orders the waiting ones between subscriptions, not between the people of one subscription.
- One kind of streaming request [counts only its input](../../components/models-as-a-service/README.md#limitations).
