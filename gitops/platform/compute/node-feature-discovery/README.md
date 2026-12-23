# Node Feature Discovery

## Product alignment

**OpenShift 5.0** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

The Operator and the discovery instance serve different purposes. Both are needed to obtain hardware labels. [platform-node-feature-discovery ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Operator | [NFD installation](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-psap_installing_node_feature_discovery_operator) | Review `openshift-nfd`, the monitoring label, OperatorGroup and Subscription. | Verify the installed CSV and controller. | Pending |
| Operand | [Discovery instance](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-create_nodefeaturediscovery_custom_resource_con) | Create one `NodeFeatureDiscovery` instance to start worker discovery. | Check worker coverage and the labels used for GPU discovery. | Pending |
| 4.13 and later | [CLI operand image](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-creating_nfd_cr_cli) | When specifying `spec.operand.image`, check the release-matched `-rhel9` image. | Verify the running worker image and label refresh after upgrade. | Pending |
