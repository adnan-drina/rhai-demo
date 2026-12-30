# OpenShift Data Foundation

S3-compatible storage for MLflow artifacts, evaluation results and other shared data. It uses the Multicloud Object Gateway of OpenShift Data Foundation on its own, without Ceph.

> **Status, 2026-12-25** — Deployed on the reference cluster. Validation and the functional test pass. The same on a fresh cluster on 2026-12-28, where the architect also opened the console page.

## Architecture

[operator/](operator/) holds the `openshift-storage` namespace, an OperatorGroup and the Subscription. [instance/](instance/) holds one StorageCluster in `standalone` mode. Argo CD owns these four. The Operator creates the rest, including the gateway, its database, the default backing store and the bucket StorageClass. Leave those to the Operator.

- **Objects** go to the backing store that the Operator chooses, an AWS bucket or EBS volumes. Record which one after the first deployment on each cluster, because it decides what a teardown leaves behind. Observed on the reference cluster on 2026-12-25: OpenShift had no AWS root credential to create keys for a bucket, so the Operator chose three `gp3-csi` volumes of 50 GiB. The database has two more of 50 GiB. The Operator owns all five. The fresh cluster of 2026-12-28 chose three volumes again. Their class deletes a volume together with its claim.
- **Ordinary volumes** stay on `gp3-csi`. This component does not replace it.
- **Buckets** belong to their consumers. Each declares its own ObjectBucketClaim with the class `openshift-storage.noobaa.io`.
- **Access** is limited to the cluster. Routes and the AWS load balancer are off. Our clients use HTTPS. `denyHTTP` applies [to routes only](https://github.com/noobaa/noobaa-operator/blob/master/pkg/system/phase2_creating.go): on 2026-12-26 the service also answered plain HTTP inside the cluster, and refused a request without credentials.
- **Web console** — A [step of its own](../../../../deployment/lib/platform/services.sh) adds `odf-console` to the console’s list of plugins, because OpenShift owns that list. [Red Hat’s command](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/troubleshooting_openshift_data_foundation/enabling-the-red-hat-openshift-data-foundation-console-plugin-option-cli_rhodf) would replace the whole list and turn off the plugins of other Operators. On 2026-12-25 the step added the plugin, the six others stayed and the console restarted without errors. The owner opened **Storage → Data Foundation** the same day. **Block and File Resiliency** is unknown there and capacity is missing, because there is no Ceph. The bucket count includes `first.bucket`, which the gateway creates for itself.

## Dependencies

No other component. It needs three eligible worker nodes, `gp3-csi` with its snapshot class `csi-aws-vsc`, and about 3 CPU and 10 GiB of memory.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes. The stage also installs Node Feature Discovery, and the plan lists its build.

```bash
./deployment/deploy.sh plan operators-and-infrastructure
```

```bash
./deployment/deploy.sh apply operators-and-infrastructure
```

This Operator brings eleven others with it and [approves them itself](#approval-of-dependencies). [subscription.yaml](operator/subscription.yaml) lists the builds that may be part of the InstallPlan that we approve, and any other build stops the deployment. Argo CD creates the StorageCluster after the Operator runs.

## Verify

```bash
./deployment/deploy.sh validate --component platform-object-storage
```

The [shared validation](../../../../deployment/README.md#validate) checks that OLM reports the pinned build as `Succeeded`, that the StorageCluster is ready, which includes the object gateway, and that the console plugin is enabled. It does not check the builds of the dependencies one by one. The [functional test](../../../../deployment/tests/functional/platform-object-storage.sh) shows what no status can. It claims a bucket, stores an object, reads it back, checks that a request without credentials is refused and removes the bucket.

```bash
./deployment/deploy.sh test --component platform-object-storage
```

## Operations

- **Restart** — Run the verification. The gateway can need several minutes after the nodes return.
- **Expected alerts** — Three warnings stay on a healthy installation. `KubeStatefulSetReplicasMismatch` names `noobaa-core`, whose second pod waits as a standby and reports ready only when it takes over. `PodDisruptionBudgetAtLimit` names the primary of the gateway database, which has one pod by design. `CloudCredentialOperatorProvisioningFailed` comes from the missing AWS root credential [described above](#architecture).
- **Upgrade** — Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Keep the minor release equal to OpenShift’s. Change `startingCSV` and the accompanying builds together. Review the new builds of the dependencies before you approve, because [no second approval follows](#approval-of-dependencies).
- **Backup** — The Operator snapshots the gateway database daily at 12:00 UTC and keeps three. The database maps every object to its data, so objects are unreadable without it.

### Approval of dependencies

**Exception ODF-1, approved by the owner on 2026-12-25** — The revision that approves a build of `odf-operator` also approves the builds of its eleven dependencies. The Operator may approve their InstallPlans itself. This is an exception to [our rule](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md#deployment-and-lifecycle) that a deployment installs only builds that Git pins. It covers this product only.

1. **Before the approval** — Review the versions of the dependencies together with the parent build, and update the list in [subscription.yaml](operator/subscription.yaml).
2. **After every upgrade** — Compare what is installed with that list. Investigate every difference:

   ```bash
   oc get clusterserviceversions.operators.coreos.com -n openshift-storage
   ```

What we know about it:

- **OpenShift’s rule** — OLM applies one update policy to [all Operators of a namespace](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-olm_colocation_namespaces). If one is manual, all are. Our Subscription is manual, so every InstallPlan in `openshift-storage` waits for an approval, whatever the other Subscriptions say.
- **Seen on 2026-12-25** — OpenShift 5.0.5 with build 5.0.4. Ten Subscriptions that OLM generated say `Automatic`, and `odf-dependencies`, which the Operator creates, says nothing. Still both InstallPlans were manual. Our deployment approved the first, which held `odf-operator` alone. `odf-operator` approved the second, with all eleven dependencies, one second after it appeared.
- **Why** — By its [source for 5.0](https://github.com/red-hat-storage/odf-operator/blob/release-5.0/controllers/subscriptions.go), the Operator approves a waiting InstallPlan that contains a dependency build which it names and which is missing. It does not look at what else the plan contains. No Red Hat page describing this was found.
- **Limit** — While `odf-operator` stays at its build, it names only builds that are already installed, so it should not approve a newer one. Once we approve a newer `odf-operator`, its dependencies follow without another approval. If an installed dependency went missing, the Operator could also approve a waiting plan that holds more than that build.
- **What stays** — Our Subscription is manual, and OLM and the Operator own the other eleven. The list `rhai-demo/installs-with` checks every plan that our deployment approves. It cannot check a plan that the Operator approves. We add nothing that intercepts it.
- **Reconsider** when an upgrade installs a build that was not reviewed, when a dependency changes without an approval of `odf-operator`, when Red Hat documents this behavior differently or offers a separate approval, or when another product shares the namespace. No upgrade has been observed yet.

## Recovery and removal

An interrupted deployment continues with the same command. On the reference cluster and again on a fresh one on 2026-12-28, the first run stopped as pending, because the Operator waited ten minutes for AWS keys before it used volumes. The volumes were ready afterwards. The command now waits up to 30 minutes. On the second cluster the storage needed 14.5 minutes after the approval of its Operator, the longest wait of the stage. The [API for 5.0](https://github.com/red-hat-storage/ocs-operator/blob/release-5.0/api/v1/storagecluster_types.go) has no setting that shortens it, so the other Operators install meanwhile. Another cluster can behave differently, so check the backing store before you rerun. Restore the database from a snapshot through the StorageCluster’s `dbRecovery` setting, following Red Hat’s procedure for 5.0. The restore is untested. Snapshots live in the same AWS account and do not survive its removal.

Deleting an ObjectBucketClaim deletes the bucket and its objects. Argo CD never prunes the namespace or the StorageCluster. Removal needs owner approval and a decision about the data of every consumer. Also remove `odf-console` from `spec.plugins` of the console Operator configuration.

## Product alignment

**OpenShift Data Foundation 5.0 on AWS** · Documentation reviewed 2026-12-24

The owner selected the standalone gateway in Task 005. [platform-object-storage ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md)

**Target** — The project selects 5.0 on `stable-5.0`. On 2026-12-24 the reference cluster’s catalog offered 5.0.4. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0, full support until 2027-11-30 and maintenance until 2028-12-31. Git pins `odf-operator.v5.0.4-rhodf`, with manual approval of each build.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Installation | [§4.1 Operator installation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | Channel, namespace and Manual approval follow the guide, which describes the web console. At least three worker or infrastructure nodes. | Live, 2026-12-25. The pinned build runs, and validation passes. | Aligned |
| Updates | [Operators in one namespace](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-olm_colocation_namespaces) and [updating Data Foundation](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/updating_openshift_data_foundation/updating-zstream-odf_rhodf) | Manual approval for the whole namespace. **Exception ODF-1.** The Operator [approves its dependencies](#approval-of-dependencies). | Live, 2026-12-25, for the installation. Compare the InstallPlans and installed versions at the first upgrade. | Deviation |
| Gateway | [§4.2 Standalone gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | [storage-cluster.yaml](instance/storage-cluster.yaml) is the equivalent of the console steps. No page with the manifest was found, so the fields follow the [upstream API for 5.0](https://github.com/red-hat-storage/ocs-operator/blob/release-5.0/api/v1/storagecluster_types.go). | Live, 2026-12-25. The gateway is deployed, and the [functional test](#verify) used a bucket with its credentials. | Aligned |
| Database volume | [§4.2 prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/deploy-standalone-multicloud-object-gateway_rhodf) | The database uses `ReadWriteOncePod`, which the CSI driver has to support. | Live, on both clusters. The volumes are bound. | Aligned |
| Capacity | [§7.3.4 MCG only](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html-single/planning_your_deployment/index) | Core and database need 1 CPU and 4 GiB each, an endpoint 1 CPU and 2 GiB. | Live, on both clusters. The base workers carry it. | Aligned |
| Recovery | [§3.3 backup guidance](https://docs.redhat.com/en/documentation/red_hat_openshift_data_foundation/5.0/html/deploying_openshift_data_foundation_using_amazon_web_services/verifying-odf-deployment_cloud-storage) | Automatic backup is a documented option of the standalone setup. | Find a snapshot, then test a restore. | Pending |

## Limitations

- The database and the default backing store are single points of failure, which is acceptable for a demo.
- It offers buckets only. Without Ceph there is no storage class for volumes, so **Cluster storage** in OpenShift AI offers the classes of AWS.
- Dependency builds are installed [without an approval of their own](#approval-of-dependencies), under exception ODF-1.
