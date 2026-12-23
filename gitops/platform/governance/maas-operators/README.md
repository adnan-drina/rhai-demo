# Connectivity Link and gateway

## Product alignment

**Connectivity Link 1.5 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

This component owns Connectivity Link, Kuadrant and gateway infrastructure. The startup order needs explicit verification on a clean cluster. [platform-maas-operators ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

[ADR 0014](../../../../docs/decisions/0014-platform-operator-and-readiness-order.md) distinguishes pre-Core installation from post-Core enforcement. Keep both checks with the same resource owner. See [validation still required](../../../../BACKLOG.md#platform-ordering).

**Target** — [versions.yaml](../../../../versions.yaml) selects Connectivity Link 1.5 on `stable-1.5`. On 2026-12-23 the reference cluster’s catalog offered 1.5.3, above the 1.5.1 minimum recommended for MaaS. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-08-31 and maintenance until 2027-12-31. Next support deadline 2027-08-31. Nothing is installed or pinned yet.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Compatibility | [Platform and Operator prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | For the 3.6 MaaS path check Connectivity Link 1.5.1 or later against the support matrix. The generic llm-d minimum alone is insufficient. | Verify installed CSV, channel, gateway provider and supported combination. | Pending |
| Installation | [Connectivity Link 1.5 checks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Before Core require a successful Operator installation and served APIs. Keep consumer access closed. | Check the CSV and API discovery independently of Kuadrant readiness. | Pending |
| Dependencies | [Verify installation](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_install_in_openshift_web_console) | After Core, check Authorino, Limitador and the gateway provider. Preserve `kuadrant.io/` labels. | For RHCL 1.5, verify bundled component readiness in `KuadrantControlPlane/default` and exactly one Kuadrant instance in `kuadrant-system`. | Pending |
| Fresh installation | [MaaS known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Red Hat confirmed cached `MissingDependency` on OpenShift AI 3.6.0 with RHCL 1.4.3 and 1.5.0. If detected after the gateway is programmed, stop access, confirm dependencies and follow the applicable approved recovery outside validation. | Block exposure until Kuadrant is Ready and each applicable policy reports `Enforced=True`. Retest after recovery. | Pending |
| Gateway and TLS | [Gateway and TLS requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Check the configured gateway, Authorino TLS and certificate trust for each affected gateway. | Verify listeners and end-to-end TLS using the documented trust chain. | Pending |
| Authentication order | [Configure llm-d authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configuring_authentication_for_llmd) | If OpenShift AI precedes Connectivity Link and Kuadrant, check the documented controller restart procedure. Distinguish it from the Connectivity Link startup issue. | Verify reconcilers and recheck policy enforcement after any approved recovery. | Pending |
