# Red Hat Demo Platform on AWS

Our primary test environment starts with a preinstalled, multi-node OpenShift cluster. Leave **Enable OpenShift Lightspeed** and **pre-created users** unchecked. [environment.yaml](environment.yaml) records the expected starting state and schedule. It does not provision infrastructure or trigger power operations.

## Handoff

| Responsibility | What to verify |
| --- | --- |
| RHDP supplies the cluster | Compare the three control-plane nodes and four `m5a.4xlarge` base workers with the request. Count project GPU workers separately. Check the actual release against [versions.yaml](../../../versions.yaml). |
| Platform provisions access and GPUs | Expect one supplied administrator with cluster-admin privileges. Verify the login name. It may differ from `kubeadmin`. Check the configured [identity providers](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-identity_provider_overview_2). Preserve admin access and let `platform-access` establish missing demo identities, groups and permissions. Confirm GPU capacity before provisioning separate workers. |
| AI Ops provisions Lightspeed | Expect no installation. [AI Ops](../../../gitops/05-ai-ops/README.md) owns it under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). If the Operator or an `OLSConfig` already exists, find out what installed it and agree a handoff before AI Ops writes anything. |

If the cluster differs from the request, record the discrepancy and pause the affected activity. For AI Ops, use the [Lightspeed integration guide](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_with_llms) for the installed release. The linked edition is a reference only. Verify that the provider supports the governed endpoint. After [model approval and publication](../../../gitops/01-enterprise-ai-platform/model-lifecycle/README.md), test a synthetic prompt and confirm MaaS attribution. Keep Lightspeed pending if compatibility or ownership is unclear.

## Preflight

Run the [preflight script](../../scripts/preflight.sh) before GitOps bootstrap, after every restart and on each replacement cluster. It only reads from the cluster and is safe to repeat.

```bash
./deployment/scripts/preflight.sh --environment rhdp-aws
```

It needs `oc`, `jq`, Ruby, `curl`, Git, this checkout’s `.env` and the supplied administrator login. It compares the cluster with [environment.yaml](environment.yaml) and [versions.yaml](../../../versions.yaml), and names the deployment activity each finding affects.

| Finding | Meaning | Exit code |
| --- | --- | --- |
| `PASS` | Verified against the cluster | 0 |
| `EXPECTED` | Absent now because this project provisions it later | 0 |
| `WARN`, `PENDING` | A discrepancy to review, or evidence that could not be collected | 2 |
| `FAIL` | Blocks the named activity | 1 |

The closing **Next step** line covers GitOps bootstrap alone. A finding can block a later component while bootstrap continues. GPU and AI Ops findings never block bootstrap. [bootstrap.sh](../../../gitops/bootstrap/README.md) runs preflight itself with `--for-bootstrap`, which keeps the full report but bases the exit code on that line.

### How existing installations are judged

- **Operators** — An Operator counts as absent only when it has no subscription and no installed version. For GitOps, GPUs and Lightspeed, its APIs must be gone too. Anything left behind needs review, as do several subscriptions for one package. A subscription must reference an original CSV in its own namespace and from its own package. Copies never count. If a component has only some of its Operators, preflight warns and names the missing ones. Leftover GitOps pauses bootstrap. Leftovers from other Operators affect only their own component.
- **GitOps** — A fresh cluster has no Argo CD, which is expected. An existing installation needs one subscription, one available Argo CD instance and Applications in that instance’s namespace that use this repository. Anything else needs review before bootstrap. An installation whose Subscription carries this project’s [bootstrap label](../../../gitops/bootstrap/README.md#architecture) may be unfinished, restarting or due for an upgrade. Those findings stay visible but do not block bootstrap, because a rerun resolves them. A failed Operator, a second Argo CD instance or unfamiliar Applications still do. Matching repository URLs alone never prove who owns the controller.
- **GPUs** — Workers without the NVIDIA GPU Operator are expected during provisioning. Once the Operator is installed, its `ClusterPolicy` must be `ready` and every GPU worker must offer allocatable GPUs. An unfinished rollout is a warning. A ready policy with missing capacity is a failure for GPU workloads. Capacity comes from the nodes, so unreadable MachineSets or an unclear Operator installation are reported separately and never hide that failure.
- **Lightspeed** — Absence is expected until AI Ops installs it. Preflight judges the Operator and `OLSConfig` separately, and keeps ownership apart from health. It does not test whether model calls go through MaaS.
  - **Owned by AI Ops** when the tracking annotation identifies the resource, the only available Argo CD instance runs the named Application, and that Application uses this repository inside `gitops/05-ai-ops/`, targets this cluster and lists the exact resource. No other Application on this cluster may list it.
  - **Warning** when nothing tracks the resource, when its Application uses another repository, module or cluster, or when several Applications claim it.
  - **Pending** when the Application, its controller, source or destination cluster cannot be established, or it does not list the resource. A tracking annotation alone proves nothing, because it can be copied.
- **Demo identities** — Users and groups are reported separately. A matching name shows only that the record exists. Test sign-in, membership and permissions with `platform-access`.
- **Missing evidence** — An unknown client release, region, provider or Operator status stays pending.

### Demo API access

Use the current `oc` login. [ADR 0019](../../../docs/decisions/0019-lightweight-demo-security.md) allows the configured RHDP demo API to use a self-signed certificate with verification skipped. No new login or CA setup is required. Preflight prints `INFO` and continues with the usual server URL and user checks. That message alone has no effect on the exit code or bootstrap.

Without certificate verification, an impersonator could intercept the login token. A successful check confirms the expected URL and user but cannot prove server identity. Console and sign-in probes still verify HTTPS and use a cluster-provided CA only when the API connection is verified.

### Red Hat references

| Check | Reference | How preflight uses it |
| --- | --- | --- |
| Nodes, certificate requests and cluster Operators | [Restarting a cluster](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/administer-graceful_restart) | Reports pending requests and cordoned nodes. An administrator approves or uncordons. |
| GPU workers | [Adding a GPU node on AWS](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-nvidia_gpu_aws_adding_a_gpu_node) | Recognizes GPU MachineSets and instance types. |
| GPU capacity | [Accelerator prerequisites, AI Inference 3.6](https://docs.redhat.com/en/documentation/red_hat_ai_inference/3.6/install-llmd_ai_accelerator_prerequisites_openshift) | Requires a `ClusterPolicy` and checks allocatable GPUs on each node. The `ready` state comes from a [sandboxed containers 1.14 example](https://docs.redhat.com/en/documentation/openshift_sandboxed_containers/1.14/install-osc_dgx_b200_metal_configure_gpus). |
| Operator subscriptions | [Subscription status](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-olm_status_viewing_cli) | Reads each subscription. Several for one package need review, which is a project rule. |
| Leftover Operators | [Deleting Operators](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-olm_deleting_operators_from_a_cluster_using_cli) and [copied CSVs](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-olm_operatorgroups_copied_csvs) | Removal deletes the subscription and then the installed version (CSV), so either can remain. Ignores the copies OLM makes in other namespaces. |
| Default storage | [Changing the default storage class](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/storage-dynamic_provisioning_change_default_class_2) | Expects exactly one default class. [OpenShift AI 3.6](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_the_openshift_ai_operator) needs one with dynamic provisioning. |
| Registry access | [Firewall rules](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/install-configuring_firewall_module_configure_firewall_rules_for_installation) | Looks for a catalog image pulled from `registry.redhat.io`. Other registries are not tested. |
| cert-manager | [Installing the Operator](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-cert_manager_install_cli) | Checks the Operator, its three workloads and cluster issuers. |
| GitOps | [Installing OpenShift GitOps 1.23](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/install-installing_gitops_operator_using_cli) | Checks administrator access and the approved channel. The guide’s example uses `latest`. This project uses the channel in `versions.yaml`. |
| Argo CD instances | [Instance deployment 1.23](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-con_setting_up_argocd_instance) | The Operator creates an instance in `openshift-gitops` unless an administrator disables it. A missing instance therefore needs an explanation. |
| Lightspeed | [Lightspeed 2.0 integration](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_with_llms) | Reads the `OLSConfig` status, provider type and recorded writers. |
| Argo CD tracking | [Annotation tracking 1.23](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-con_enabling_annotation_based_resource_tracking_in_argo_cd) and [1.19 release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.19/html/release_notes/gitops-release-notes) | Compares the installation ID with the Argo CD instance. The guide’s examples use `https://kubernetes.default.svc` for the local cluster. The release notes describe copied annotations that led to wrong ownership claims. The path and repository rules are this project’s own. |

### Limits

- Cluster state cannot show AWS GPU quota or capacity. Check the vCPU quota for the chosen instance family with AWS or RHDP.
- Console and sign-in checks run from the workstation. They do not prove outbound access from cluster workloads.
- A bound volume shows that the default class has worked before. Preflight creates no test claim.
- Resources that Argo CD tracks only by labels appear unowned.
- Preflight does not work out which of several Argo CD instances is responsible, or follow Applications outside the instance’s namespace. Both need review.
- GPU capacity counts `nvidia.com/gpu` only. Partitioned (MIG) or passthrough GPUs under other resource names appear missing.
- Installed Operators are matched by the package label or property that OLM records. No Red Hat page was found for either, so this relies on fields seen on the current cluster. Without them, preflight compares the CSV name with the builds pinned in Git, because some packages name their builds differently.
- Leftover APIs are checked for GitOps, GPUs and Lightspeed. Removing an Operator can leave its APIs behind, so this warning can also follow a clean removal.
- Full ownership checks cover Lightspeed only. For GPU MachineSets and other Operators, preflight reports whether Argo CD tracks them, not which Application or repository does.
- An Application’s destination counts as this cluster when it uses that address, the name `in-cluster`, or an API URL the cluster reports for itself. The name is Argo CD’s default and no Red Hat page was found for it. Any other name stays pending, because resolving it means reading cluster Secrets.
- Overlapping claims come from the resources each Application last reported. An Application that has not reconciled yet, or that runs in another cluster’s Argo CD, is not seen.
- The tracking annotation’s format is Argo CD behavior that no Red Hat page was found to describe. The [bootstrap smoke test](../../../gitops/bootstrap/README.md#verify) confirmed it for a namespaced resource on 2026-12-24. The deployed components confirm it for cluster-scoped ones too.
- No OpenShift 5.0 page was found for reading catalog status, for `oc` client version skew or for AWS vCPU quotas. Those checks rely on the observed API fields or stay pending.

The [offline tests](../../scripts/test-preflight.sh) cover fresh, ready, incomplete, conflicting, degraded and unreadable clusters with synthetic data. The [shared harness](../../../.agents/README.md#local-checks-and-live-access) runs them too. Run them alone with `bash deployment/scripts/test-preflight.sh`.

## Observed state

Read-only review of a fresh cluster on 2026-12-23, before any project deployment. Later changes are dated. The `oc` login found on this workstation that day skipped API certificate verification. A complete preflight run the same day confirmed the cluster, storage, Lightspeed and GitOps rows, and found cert-manager and the approved Operator channels ready. It reported no blocking findings, two warnings (missing Lightspeed and an older `oc` client on the workstation) and unverified GPU quota.

On 2026-12-24 the cluster had just restarted. The first run blocked bootstrap because default ingress was still unavailable. A second run within a minute, after the routers recovered, matched the previous day’s result. Expect to rerun preflight a few minutes after a restart.

| Area | Observation | Consequence |
| --- | --- | --- |
| Cluster | OpenShift 5.0.5 on `stable-5.0`. All cluster operators healthy. Node counts and base worker type match the request. Control-plane nodes also accept workloads. | Matches the approved target. |
| GPUs | No GPU nodes or MachineSets. | Verify regional AWS quota before provisioning workers. |
| Lightspeed | **Not installed**, although it was selected in the RHDP order. A second check the same day found no Operator, API or install attempt. | AI Ops now owns the installation. Confirm RHDP does not add one to this cluster. |
| cert-manager | Operator 1.21.1 on `stable-v1` with automatic updates and ready issuers, supplied by RHDP. | Meets the Kueue prerequisite here. Published life cycle data did not list 1.21, so confirm its support dates. |
| Identity | One OpenID provider backed by an in-cluster Keycloak with a single replica and database. One user with cluster-admin. `kubeadmin` is absent. | Administrator login depends on Keycloak. Check it first after a restart and preserve the provider when adding demo identities. |
| Certificates | Ingress uses a publicly trusted certificate renewed by cert-manager. The API uses a self-signed chain. | See [demo API access](#demo-api-access) for the accepted login settings. |
| Storage | `gp3-csi` is the default storage class. No object storage service. | Dynamic provisioning is available. |
| GitOps | None on the fresh cluster. [Bootstrap](../../../gitops/bootstrap/README.md) installed OpenShift GitOps 1.23.1 on 2026-12-24. | Expect it on this cluster and its absence on a replacement. |

## Lifecycle

- **Deploy** on a fresh cluster. Verify this checkout’s [cluster and user guard](../../../AGENTS.md#evidence-and-safety), run [preflight](#preflight), bootstrap GitOps and reconcile the selected profiles. Seed reproducible demo data from approved sources.
- **Resume** after RHDP restarts the same environment. For overnight and weekend stops, verify separately that added GPU instances actually stop and return. Rerun [preflight](#preflight), which rechecks the target and user guard, then verify [nodes and Operators](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/administer-graceful_restart), storage, GitOps, GPUs, core readiness, selected inference services, approved model publications, MaaS controls and any selected consumers in order. Preserve existing data. Diagnose failures before any targeted recovery.
- **Rebuild** typically monthly and within three months. Before destruction, agree which data to export and account for project-created AWS resources. Refresh local credentials and target settings, verify the replacement API and administrator, then repeat deployment from Git. Recreate fixtures and restore only approved retained data. Verify the same demo outcomes without relying on the old cluster.

[GitOps bootstrap](../../../gitops/bootstrap/README.md) is installed on the current cluster. The checks after it are planned. Record live evidence and unresolved items in the [backlog](../../../BACKLOG.md#rhdp-validation). See [ADR 0016](../../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md).
