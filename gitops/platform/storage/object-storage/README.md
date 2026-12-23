# Object storage

## Product alignment

**OpenShift Data Foundation 4.21 on AWS** · Documentation reviewed 2026-12-23 · [Release and evidence status](../../../../platform/README.md#review-status)

S3-compatible storage is mandatory. Standalone Multicloud Object Gateway is a candidate. Provider choice remains open. [platform-object-storage ownership](../../../../platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Placement | [§3.1 Operator installation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/4.21/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway) | For this option, check at least three eligible worker or infrastructure nodes and review ODF placement and channel. | Verify eligible capacity, then Operator health. | Pending |
| Database persistence | [§3.2 Standalone gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/4.21/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway) | Verify CSI support for `ReadWriteOncePod`. Review the documented `ReadWriteOnce` alternative before provisioning if needed. | Check the database volume mode and gateway health. Test authenticated bucket access separately. | Pending |
| Recovery | [Chapter 3 backup guidance](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/4.21/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway) | Plan regular NooBaa database PVC backups in addition to object retention. | Demonstrate metadata and object recovery before disruptive storage changes. | Pending |
