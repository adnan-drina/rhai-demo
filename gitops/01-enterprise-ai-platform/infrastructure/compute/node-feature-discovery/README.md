# Node Feature Discovery

Labels each node with its hardware. The NVIDIA GPU Operator uses these labels to find the machines that need a driver.

> **Status, 2026-12-24** — Written and checked offline. Not deployed. No live evidence yet.

## Architecture

[manifests/](manifests/) holds the `openshift-nfd` namespace, an OperatorGroup, the Subscription and one `NodeFeatureDiscovery` instance. [Argo CD](application.yaml) owns all four and creates the instance after the Operator runs.

## Dependencies

No other component.

## Deploy

Review the plan, then deploy, then approve the build. [Deployment](../../../../../deployment/README.md#deploy-a-component) explains the commands and exit codes.

```bash
./deployment/scripts/deploy.sh --component platform-node-feature-discovery --plan
```

```bash
./deployment/scripts/deploy.sh --component platform-node-feature-discovery --approve-install-plan nfd.5.0.0-202612201555
```

## Verify

```bash
./deployment/scripts/validate.sh --component platform-node-feature-discovery
```

[validate.sh](validate.sh) checks the Operator, its API and that every worker has hardware labels. GPU discovery stays unproven until a GPU worker runs.

## Operations

- **Restart** — Labels stay on the nodes. New nodes get theirs within a few minutes.
- **Upgrade** — Follow [ADR 0015](../../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Keep the minor release equal to OpenShift’s.

## Recovery and removal

An interrupted deployment continues with the same command. Nothing here stores data. Remove the NVIDIA GPU Operator first, because it needs the labels. Removal needs owner approval.

## Product alignment

**OpenShift 5.0** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../README.md#review-status)

The Operator and the discovery instance serve different purposes. Both are needed to obtain hardware labels. [platform-node-feature-discovery ownership](../../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

**Target** — [versions.yaml](../../../../../versions.yaml) selects 5.0 on `stable`. Git pins `nfd.5.0.0-202612201555`, with manual approval of each build. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists full support until 2027-11-30.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Operator | [NFD installation](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-psap_installing_node_feature_discovery_operator) | Review `openshift-nfd`, the monitoring label, OperatorGroup and Subscription. | Verify the installed CSV and controller. | Pending |
| Operand | [Discovery instance](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-create_nodefeaturediscovery_custom_resource_con) | Create one `NodeFeatureDiscovery` instance to start worker discovery. | Check worker coverage and the labels used for GPU discovery. | Pending |
| 4.13 and later | [CLI operand image](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-creating_nfd_cr_cli) | When specifying `spec.operand.image`, check the release-matched `-rhel9` image. | Verify the running worker image and label refresh after upgrade. | Pending |

## Limitations

- Nothing beyond the open checks above.
