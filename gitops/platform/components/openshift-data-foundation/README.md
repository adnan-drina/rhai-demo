# OpenShift Data Foundation

S3-compatible storage for MLflow artifacts, evaluation results and other shared data. It uses the Multicloud Object Gateway of OpenShift Data Foundation on its own, without Ceph.

> **Status, 2026-12-25** — Deployed on the reference cluster. Validation and the functional test pass.

## Architecture

[operator/](operator/) holds the `openshift-storage` namespace, an OperatorGroup and the Subscription. [instance/](instance/) holds one StorageCluster in `standalone` mode. Argo CD owns these four. The Operator creates the rest, including the gateway, its database, the default backing store and the bucket StorageClass. Leave those to the Operator.

- **Objects** go to the backing store that the Operator chooses, an AWS bucket or EBS volumes. Record which one after the first deployment on each cluster, because it decides what a teardown leaves behind. Observed on the reference cluster on 2026-12-25: OpenShift had no AWS root credential to create keys for a bucket, so the Operator chose three `gp3-csi` volumes of 50 GiB. The database has two more of 50 GiB. The Operator owns all five. Their class deletes a volume together with its claim.
- **Ordinary volumes** stay on `gp3-csi`. This component does not replace it.
- **Buckets** belong to their consumers. Each declares its own ObjectBucketClaim with the class `openshift-storage.noobaa.io`.
- **Access** is limited to the cluster and to HTTPS. Routes and the AWS load balancer are off.
- **Web console** — A [step of its own](../../../../deployment/lib/platform/services.sh) adds `odf-console` to the console’s list of plugins, because OpenShift owns that list. [Red Hat’s command](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/troubleshooting_openshift_data_foundation/enabling-the-red-hat-openshift-data-foundation-console-plugin-option-cli_rhodf) would replace the whole list and turn off the plugins of other Operators. On 2026-12-25 the step added the plugin, the six others stayed and the console restarted without errors. The owner opened **Storage → Data Foundation** the same day. **Block and File Resiliency** is unknown there and capacity is missing, because there is no Ceph. The bucket count includes `first.bucket`, which the gateway creates for itself.

## Dependencies

No other component. It needs three eligible worker nodes, `gp3-csi` with its snapshot class `csi-aws-vsc`, and about 3 CPU and 10 GiB of memory.

## Deploy

Review the plan, deploy, then approve the build. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes. The stage also installs Node Feature Discovery, and the plan lists its build.

```bash
./deployment/deploy.sh plan infrastructure
```

```bash
./deployment/deploy.sh apply infrastructure --approve-install-plan odf-operator.v5.0.4-rhodf
```

This Operator brings others with it. [subscription.yaml](operator/subscription.yaml) lists the builds that may be part of the InstallPlan, and any other build stops the deployment. Argo CD creates the StorageCluster after the Operator runs.

## Verify

```bash
./deployment/deploy.sh validate --component platform-object-storage
```

The [shared validation](../../../../deployment/README.md#validate) checks the Operator, its APIs and that the StorageCluster is ready, which includes the object gateway, and that the console plugin is enabled. The [functional test](../../../../deployment/tests/functional/platform-object-storage.sh) shows what no status can. It claims a bucket, stores an object, reads it back, checks that a request without credentials is refused and removes the bucket.

```bash
./deployment/deploy.sh test --component platform-object-storage
```

## Operations

- **Restart** — Run the verification. The gateway can need several minutes after the nodes return.
- **Expected alerts** — Three warnings stay on a healthy installation. `KubeStatefulSetReplicasMismatch` names `noobaa-core`, whose second pod waits as a standby and reports ready only when it takes over. `PodDisruptionBudgetAtLimit` names the primary of the gateway database, which has one pod by design. `CloudCredentialOperatorProvisioningFailed` comes from the missing AWS root credential [described above](#architecture).
- **Upgrade** — Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Keep the minor release equal to OpenShift’s. Change `startingCSV` and the accompanying builds together.
- **Backup** — The Operator snapshots the gateway database daily at 12:00 UTC and keeps three. The database maps every object to its data, so objects are unreadable without it.

## Recovery and removal

An interrupted deployment continues with the same command. On the reference cluster the first run stopped as pending, because the Operator waited ten minutes for AWS keys before it used volumes. The volumes were ready afterwards. Another cluster can behave differently, so check the backing store before you rerun. Restore the database from a snapshot through the StorageCluster’s `dbRecovery` setting, following Red Hat’s procedure for 5.0. The restore is untested. Snapshots live in the same AWS account and do not survive its removal.

Deleting an ObjectBucketClaim deletes the bucket and its objects. Argo CD never prunes the namespace or the StorageCluster. Removal needs owner approval and a decision about the data of every consumer. Also remove `odf-console` from `spec.plugins` of the console Operator configuration.

## Product alignment

**OpenShift Data Foundation 5.0 on AWS** · Documentation reviewed 2026-12-24 · [Release and evidence status](../../README.md#review-status)

The owner selected the standalone gateway in Task 005. [platform-object-storage ownership](../../ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

**Target** — [versions.yaml](../../../../versions.yaml) selects 5.0 on `stable-5.0`. On 2026-12-24 the reference cluster’s catalog offered 5.0.4. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0, full support until 2027-11-30 and maintenance until 2028-12-31. Git pins `odf-operator.v5.0.4-rhodf`, with manual approval of each build.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Installation | [§4.1 Operator installation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | Channel, namespace and Manual approval follow the guide, which describes the web console. At least three worker or infrastructure nodes. | Operator health after installation. | Pending |
| Gateway | [§4.2 Standalone gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | [storage-cluster.yaml](instance/storage-cluster.yaml) is the equivalent of the console steps. No page with the manifest was found, so the fields follow the [upstream API for 5.0](https://github.com/red-hat-storage/ocs-operator/blob/release-5.0/api/v1/storagecluster_types.go). | Compare with the installed API before the first sync. Test an authenticated bucket. | Pending |
| Database volume | [§4.2 prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | The database uses `ReadWriteOncePod`, which the CSI driver has to support. | Check the bound volume. | Pending |
| Capacity | [§7.3.4 MCG only](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html-single/planning_your_deployment/index) | Core and database need 1 CPU and 4 GiB each, an endpoint 1 CPU and 2 GiB. | Compare with free capacity before the rollout. | Pending |
| Recovery | [§3.3 backup guidance](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/verifying-odf-deployment_cloud-storage) | Automatic backup is a documented option of the standalone setup. | Find a snapshot, then test a restore. | Pending |

## Limitations

- The database and the default backing store are single points of failure, which is acceptable for a demo.
- It offers buckets only. Without Ceph there is no storage class for volumes, so **Cluster storage** in OpenShift AI offers the classes of AWS.
- The list of accompanying builds comes from the catalog. The first InstallPlan shows whether it is complete.
