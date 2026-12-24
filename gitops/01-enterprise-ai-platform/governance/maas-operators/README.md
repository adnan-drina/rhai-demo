# Connectivity Link and gateway

Connectivity Link applies authentication, rate limits and token limits to the gateway in front of the models. This component installs its Operator, starts Kuadrant and provides an internal gateway for restricted model checks.

> **Status, 2026-12-24** — The Operator runs on the reference cluster since the first rollout. Kuadrant, the inference gateway and TLS for Authorino are written and checked offline, but not deployed. Restart and upgrade still need live evidence.

## Architecture

[manifests/](manifests/) holds two GatewayClasses, one Subscription in `openshift-operators`, the Kuadrant instance in `kuadrant-system` and the inference gateway in `openshift-ingress`. [Argo CD](application.yaml) owns them and creates Kuadrant and the gateway after the Operator runs. The namespace `openshift-operators` and its OperatorGroup come with OpenShift and stay outside Git.

**Inference gateway** — `openshift-ai-inference` lets administrators and automated checks reach a model before Models-as-a-Service exists. It has a cluster-internal address only: no load balancer, no route and no public name. Only projects labelled `inference-gateway-access=true` can attach a model. OpenShift AI adds the authentication when the first model uses it. Task 006 adds the separate gateway for consumers.

**Authorino** — The gateway sends each caller’s token to Authorino, so that connection needs TLS. The Kuadrant Operator creates Authorino, so [configure.sh](configure.sh) asks OpenShift for a certificate and sets its TLS fields.

In release 1.5 this is a single Operator. It deploys Authorino, Limitador and its other parts itself, without separate Subscriptions.

**Istio** — The Operator exits at startup with `no matches for kind "EnvoyFilter"` if the cluster has no Istio APIs. [Red Hat’s prerequisites](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/plan-con_install_getting_ready) therefore require the GatewayClass `openshift-default`. When it exists, the [Ingress Operator installs Istio](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/networking-enable_gateway_api_ingress_operator) in `openshift-ingress` and manages its version. The class creates no gateway and opens no route.

**Web console** — [configure.sh](configure.sh) enables `kuadrant-console-plugin` after the Operator is ready, as [Red Hat describes](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_enable_openshift_dynamic_plugin). It adds a Connectivity Link section for gateways and policies. Several Operators share the list of enabled plugins, so the script appends this one entry and Argo CD does not own the list.

## Dependencies

No other component. Bootstrap needs the permissions for Kuadrant and gateways from the same commit, so rerun it before an update.

## Deploy

Review the plan, deploy, then approve the build. [Deployment](../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-maas-operators --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-maas-operators --approve-install-plan rhcl-operator.v1.5.3
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-maas-operators
```

[validate.sh](validate.sh) checks Istio, the pinned build, its APIs, Kuadrant, TLS for Authorino, the gateway and the console plugin. It fails if the gateway is reachable from outside the cluster. This is the readiness that Core needs. It says nothing about policy enforcement, which [inference services](../../inference-services/README.md) checks once a model exists.

## Operations

- **Restart** — Run the verification. Exit code 2 usually means that pods are still starting.
- **Upgrade** — Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Change `startingCSV` in [subscription.yaml](manifests/subscription.yaml), publish it, then deploy with approval for the new build.
- **Shared namespace** — OLM can combine updates for all Operators in `openshift-operators` into one InstallPlan. `deploy.sh` refuses such a plan. Do not add other Operators to this namespace.

## Recovery and removal

An interrupted deployment continues with the same command. If the build fails, inspect its CSV and InstallPlan before changing anything. When Istio was added after a failed start, the Operator recovered by itself in under two minutes. `deploy.sh` reports the failure until then.

Removal needs owner approval and must follow the removal of MaaS, the gateway policies and Kuadrant. Also remove `kuadrant-console-plugin` from `spec.plugins` of the console Operator configuration. Deleting the Application leaves the Operator running, because Applications have no finalizer. No removal procedure for release 1.5 was found in Red Hat’s documentation, so review one before the first removal.

## Product alignment

**Connectivity Link 1.5 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../README.md#review-status)

This component owns Connectivity Link, Kuadrant and gateway infrastructure. The startup order needs explicit verification on a clean cluster. [platform-maas-operators ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

[ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md) distinguishes pre-Core installation from post-Core enforcement. Keep both checks with the same resource owner. See [validation still required](../../../../BACKLOG.md#platform-ordering).

**Target** — [versions.yaml](../../../../versions.yaml) selects Connectivity Link 1.5 on `stable-1.5`. On 2026-12-23 the reference cluster’s catalog offered 1.5.3, above the 1.5.1 minimum recommended for MaaS. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-08-31 and maintenance until 2027-12-31. Next support deadline 2027-08-31. Git pins `rhcl-operator.v1.5.3`, with manual approval of each build. The reference cluster runs that build.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Compatibility | [Platform and Operator prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | For the 3.6 MaaS path check Connectivity Link 1.5.1 or later against the support matrix. The generic llm-d minimum alone is insufficient. | Verify installed CSV, channel, gateway provider and supported combination. | Pending |
| Namespace | [MaaS prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) name `openshift-operators` for the Operator and `kuadrant-system` for Kuadrant. The [Connectivity Link guide](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_install_on_openshift_cli_cio) leaves the choice open and shows `kuadrant-system`. | The OpenShift AI requirement, because MaaS is the consumer. See [subscription.yaml](manifests/subscription.yaml). | Live, 2026-12-24. The build runs in `openshift-operators`. | Aligned |
| Installation | [Connectivity Link 1.5 checks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Before Core require a successful Operator installation and served APIs. Keep consumer access closed. | Live, 2026-12-24. The CSV succeeded, all seven workloads run and the APIs are served. No Kuadrant instance or MaaS gateway exists. | Aligned |
| Dependencies | [Verify installation](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_install_in_openshift_web_console) | After Core, check Authorino, Limitador and the gateway provider. Preserve `kuadrant.io/` labels. | For RHCL 1.5, verify bundled component readiness in `KuadrantControlPlane/default` and exactly one Kuadrant instance in `kuadrant-system`. | Pending |
| Fresh installation | [MaaS known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Red Hat confirmed cached `MissingDependency` on OpenShift AI 3.6.0 with RHCL 1.4.3 and 1.5.0. If detected after the gateway is programmed, stop access, confirm dependencies and follow the applicable approved recovery outside validation. | Block exposure until Kuadrant is Ready and each applicable policy reports `Enforced=True`. Retest after recovery. | Pending |
| Gateway and TLS | [Gateway and TLS requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Check the configured gateway, Authorino TLS and certificate trust for each affected gateway. | Verify listeners and end-to-end TLS using the documented trust chain. | Pending |
| Authentication order | [Configure llm-d authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configuring_authentication_for_llmd) | If OpenShift AI precedes Connectivity Link and Kuadrant, check the documented controller restart procedure. Distinguish it from the Connectivity Link startup issue. | Verify reconcilers and recheck policy enforcement after any approved recovery. | Pending |

## Limitations

- Kuadrant can start before its dependencies are ready and then report `MissingDependency`, a known issue. The validation shows it. See the open [ordering checks](../../../../BACKLOG.md#platform-ordering).
- The gateway uses OpenShift’s default resources. Its policy filter ran out of memory at 1 GiB in an earlier project under Models-as-a-Service. Task 006 decides on limits with a measurement.
