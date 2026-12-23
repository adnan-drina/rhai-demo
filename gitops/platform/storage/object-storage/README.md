# Object storage

## Product alignment

**OpenShift Data Foundation 5.0 on AWS** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

S3-compatible storage is mandatory. Standalone Multicloud Object Gateway is a candidate. Provider choice remains open. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists 5.0 as the release for OpenShift 5.0. The 4.21 release does not support it. [platform-object-storage ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Placement | [§4.1 Operator installation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | For this option, check at least three eligible worker or infrastructure nodes and review ODF placement and channel. | Verify eligible capacity, then Operator health. | Pending |
| Database persistence | [§4.2 Standalone gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | Verify CSI support for `ReadWriteOncePod`. Review the documented `ReadWriteOnce` alternative before provisioning if needed. | Check the database volume mode and gateway health. Test authenticated bucket access separately. | Pending |
| Recovery | [§3.3 backup guidance](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/verifying-odf-deployment_cloud-storage) | Plan regular NooBaa database PVC backups in addition to object retention. | Demonstrate metadata and object recovery before disruptive storage changes. | Pending |
