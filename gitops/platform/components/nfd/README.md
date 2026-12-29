# Node Feature Discovery

Labels each node with its hardware. The NVIDIA GPU Operator uses these labels to find the machines that need a driver.

> **Status, 2026-12-25** — Deployed on the reference cluster, and validation passes. It labeled the first GPU machine, which the NVIDIA GPU Operator then prepared.

## Architecture

[operator/](operator/) holds the `openshift-nfd` namespace, an OperatorGroup and the Subscription. [instance/](instance/) holds one `NodeFeatureDiscovery`. Argo CD owns all four and creates the instance after the Operator runs.

## Dependencies

No other component.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes. The stage also installs OpenShift Data Foundation, and the plan lists its build.

```bash
./deployment/deploy.sh plan operators-and-infrastructure
```

```bash
./deployment/deploy.sh apply operators-and-infrastructure
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-node-feature-discovery
```

The [shared validation](../../../../deployment/README.md#validate) checks that OLM reports the pinned build as `Succeeded` and that the instance of Node Feature Discovery is available. It does not look at the labels. The [GPU Operator](../gpu-operator-certified/README.md#verify) shows whether the labels are right, because it finds a GPU through them.

## Operations

- **Restart** — Labels stay on the nodes. New nodes get theirs within a few minutes.
- **Upgrade** — Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Keep the minor release equal to OpenShift’s.

## Recovery and removal

An interrupted deployment continues with the same command. Nothing here stores data. Remove the NVIDIA GPU Operator first, because it needs the labels. Removal needs owner approval.

## Product alignment

**OpenShift 5.0** · Documentation reviewed 2026-12-23

The Operator and the discovery instance serve different purposes. Both are needed to obtain hardware labels. [platform-node-feature-discovery ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

**Target** — The project selects 5.0 on `stable`. Git pins `nfd.5.0.0-202612201555`, with manual approval of each build. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists full support until 2027-11-30.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Operator | [NFD installation](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-psap_installing_node_feature_discovery_operator) | Review `openshift-nfd`, the monitoring label, OperatorGroup and Subscription. | Live, 2026-12-25. The pinned build runs, and validation passes. | Aligned |
| Operand | [Discovery instance](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-create_nodefeaturediscovery_custom_resource_con) | Create one `NodeFeatureDiscovery` instance to start worker discovery. | Live, 2026-12-25. It labeled the first GPU machine, and the NVIDIA GPU Operator used the label. | Aligned |
| 4.13 and later | [CLI operand image](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/configure-creating_nfd_cr_cli) | When specifying `spec.operand.image`, check the release-matched `-rhel9` image. | Verify the running worker image and label refresh after upgrade. | Pending |

## Limitations

- Nothing beyond the open checks above.
