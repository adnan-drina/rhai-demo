# OpenShift GitOps bootstrap

Bootstrap installs OpenShift GitOps on a new cluster and prepares its default Argo CD instance for this project. Every later component is then reconciled from Git. Bootstrap has [its own lifecycle](../../docs/decisions/0012-modular-component-and-deployment-contract.md) and depends on none of the Platform components.

> **Status, 2026-12-24** — Installed on the reference cluster. The first run took under two minutes, passed validation, and a rerun changed nothing. The functional test passed on `main` and with a pinned commit SHA. Restart, replacement and upgrade still need live evidence.

## Architecture

| Part | Desired state | Managed by |
| --- | --- | --- |
| Operator | [manifests/operator/](manifests/operator/) holds the namespace, OperatorGroup and Subscription | `bootstrap.sh` |
| Argo CD | [manifests/instance/](manifests/instance/) sets two fields on the default instance and adds the `rhai-demo` AppProject and a small controller role | `bootstrap.sh`. The Operator creates the instance and owns its other settings. |
| Web console | `gitops-plugin` in the console Operator’s list of enabled plugins | `bootstrap.sh` appends this one entry. Other Operators own theirs. |
| Components | One `application.yaml` in each [component directory](../README.md), registered directly | Argo CD |

Argo CD does not manage its own installation. A broken Application therefore cannot remove the controller that would repair it.

**Ownership** — Every bootstrap resource carries the label `app.kubernetes.io/managed-by: rhai-demo-bootstrap`. A rerun continues only with resources that are absent or carry this label. Anything else stops it before the first write. The one exception is the default Argo CD instance, which the Operator creates without the label. Bootstrap configures it only when our own Subscription exists and no other installation ID is set. Writes use server-side apply and never force a conflict.

## Deploy

Needs this checkout’s `.env`, the administrator login, `oc`, `jq` and Ruby. Start with a plan, which writes nothing.

```bash
./gitops/bootstrap/bootstrap.sh --environment rhdp-aws --plan
```

```bash
./gitops/bootstrap/bootstrap.sh --environment rhdp-aws
```

The first real run creates the Subscription and stops with exit code 2, because OLM waits for approval of its InstallPlan. After the owner approves the build, name it explicitly.

```bash
./gitops/bootstrap/bootstrap.sh --environment rhdp-aws --approve-install-plan openshift-gitops-operator.v1.23.1
```

The script approves only the InstallPlan that our own Subscription names, and only if it contains exactly this build and Git pins the same one. It leaves every other plan alone. If the evidence is missing or out of date, it waits. If it conflicts, it stops. It then waits for the Operator and the instance, applies the project settings and runs the validation. If the approved build is known in advance, start with this command and skip the second one.

| Exit code | Meaning |
| --- | --- |
| 0 | Ready |
| 1 | Failed or blocked. The message names the next action. |
| 2 | Waiting for approval, a preflight review or workloads that are still starting |

Rerun the same command after an interruption. Each run checks the cluster and user guard, [preflight](../../deployment/environments/rhdp-aws/README.md#preflight) and ownership first. Preflight findings about GPUs or later components are ignored here.

## Verify

`validate.sh` is read-only. It checks the installation against Git, the installed build, tracking settings, the console plugin and controller permissions. The Operator’s Deployment and Argo CD’s application controller, repository server, API server and Redis must exist and run. If one is missing or scaled to zero, validation fails. If one is still starting, it reports exit code 2.

```bash
./gitops/bootstrap/validate.sh
```

`tests/functional.sh` proves reconciliation. It registers the harmless [bootstrap-smoke-test](tests/smoke-test/application.yaml) Application, which creates one namespace and one ConfigMap. It checks repository access, the reported commit and resource tracking, then edits the ConfigMap and waits for Argo CD to revert it. It reads the [test manifests](tests/smoke-test/manifests/) from `main` on GitHub, so publish changes to them before testing.

```bash
./gitops/bootstrap/tests/functional.sh
```

Pass `--revision <full commit SHA>` to test a release revision that the published `main` contains. The Application stays in place, so the test also shows that reconciliation resumes after a restart. Remove it and its two resources with `--remove`.

The offline tests simulate OLM, the Operator and Argo CD, and the [shared harness](../../.agents/README.md#local-checks-and-live-access) runs them too. They cover first install, reruns, interruptions, upgrades, unfamiliar installations and failures.

```bash
bash gitops/bootstrap/tests/test-bootstrap.sh
```

## Rules for component Applications

- Use `project: rhai-demo`, the source `https://github.com/adnan-drina/rhai-demo.git` and the destination `https://kubernetes.default.svc`.
- Set `targetRevision` to `refs/heads/main` for development or the approved commit SHA for a release, as described in [CONTRIBUTING](../../CONTRIBUTING.md#argo-cd-revisions).
- Set `automated: {prune: false, selfHeal: true}`. Removal is a separate, approved operation.
- Leave out the `resources-finalizer.argocd.argoproj.io` finalizer. With it, deleting an Application also deletes its resources. Only the smoke test uses it.
- Add no other setting. Validation compares the complete Application, because an extra field such as `automated.enabled: false` or `ignoreDifferences` can turn reconciliation off while the status still looks healthy.
- The AppProject allows only the cluster-scoped kinds in [app-project.yaml](manifests/instance/app-project.yaml). A component that needs another adds it there in the same reviewed change.
- If the controller lacks a permission, add a narrow rule to [controller-role.yaml](manifests/instance/controller-role.yaml), as [Red Hat describes](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/deploy-gitops_additional_permissions_for_cluster_config). It may create and update, but never delete. The [component check](../../deployment/scripts/validate-components.sh) names a missing permission. Validation fails if the controller has `cluster-admin`.
- If a later sync wave needs an API that an earlier resource brings, and Argo CD cannot tell when that resource is ready, add a health rule to [argocd.yaml](manifests/instance/argocd.yaml). `DataScienceCluster` has one.
- After any of these changes, rerun `bootstrap.sh` from the reviewed local commit **before you publish it**. An Application that already follows `main` reconciles as soon as the commit arrives and fails without the new permissions. The extra permissions change nothing by themselves.

## Operations

- **Restart** — Run preflight and then `validate.sh`. Exit code 2 usually means that pods are still starting. Bootstrap needs no rerun if validation passes.
- **Argo CD sign-in** — Argo CD gives its administrator role to the OpenShift groups `cluster-admins` and `system:cluster-admins`. An administrator without one of them sees no Applications. On a new cluster create the group with `oc adm groups new cluster-admins <your-user>`, then sign in to Argo CD again. The group stays out of Git because it names an account.
- **Drift** — Bootstrap resources do not heal themselves. `validate.sh` reports a difference and `bootstrap.sh` restores the state in Git. It cannot remove a setting that someone added to the AppProject, such as a sync window. Remove that yourself. It also enables the console plugin again if someone turned it off.
- **Upgrade** — Follow [ADR 0015](../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Change `startingCSV`, and for a new minor release also `channel` and [versions.yaml](../../versions.yaml). Review the release notes, then run `bootstrap.sh` with `--approve-install-plan` for the new build. Finish with both verification scripts.
- **Later builds** — `validate.sh` lists an available update as information. `startingCSV` selects the first build only. For upgrades OLM chooses the next build and may skip the pinned one. Bootstrap then approves nothing and reports what OLM offers.
- **Replacement cluster** — Repeat [Deploy](#deploy). No state is carried over. If the catalog no longer offers the pinned build, bootstrap times out and says so. Choose a new pin under ADR 0015.
- **Failed upgrade** — No Red Hat procedure for downgrading this Operator was found. Inspect the CSV and InstallPlan first. The fallback is to remove and reinstall it at an approved build. Managed workloads keep running without Argo CD, but nothing reconciles them.
- **Removal** — Needs owner approval. Remove the smoke test, then the remaining Applications without the finalizer so that their resources stay. Then follow [Red Hat’s order](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/install-uninstalling_openshift_gitops), which deletes the Argo CD instances first and the Operator second. Also remove `gitops-plugin` from `spec.plugins` of the console Operator configuration. There is no script for this.

## Product alignment

**OpenShift GitOps 1.23** · Documentation reviewed 2026-12-24 · [Release and evidence status](../01-enterprise-ai-platform/README.md#review-status)

[versions.yaml](../../versions.yaml) selects version 1.23 on `gitops-1.23`. Git pins `openshift-gitops-operator.v1.23.1`, the current build in the reference cluster’s catalog on 2026-12-24. The [support matrix](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/whats_new-compatibility_and_support_matrix) lists Argo CD 3.6.7 for this build. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-04-30 and maintenance until 2027-09-30.

“Live” means observed on the reference cluster after installation.

| Procedure or setting | Red Hat guidance | Project choice and Git path | Evidence, 2026-12-24 | Alignment |
| --- | --- | --- | --- | --- |
| Operator installation | [CLI installation](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/install-installing_gitops_operator_using_cli) in `openshift-gitops-operator`, with monitoring label | Same resources in [operator/](manifests/operator/) | Live. The build is `Succeeded` and its pods run in both namespaces. | Aligned |
| Channel | [Versioned channels](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/install-installing_openshift_gitops) for a specific release. The example uses `latest`. | `gitops-1.23` in [subscription.yaml](manifests/operator/subscription.yaml) | Live. Compared with `versions.yaml` on every run. | Aligned |
| Update approval | The example uses `Automatic`. OpenShift 5.0 also supports [manual approval](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-olm_approving_pending_upgrade_3) in the web console. | `Manual`, approved by the owner in Task 002 for controlled upgrades. The Operator has its own namespace, so an approval affects no other Operator. | Live. One InstallPlan, for the pinned build only, was approved. The script sets the same approval from the command line, as in a [current Red Hat example](https://docs.redhat.com/en/documentation/openshift_sandboxed_containers/1.14/upgrade-upgrade_osc_azure_workload_identity). | Aligned |
| Argo CD instance | [Default instance](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-con_setting_up_argocd_instance) in `openshift-gitops`, cluster-scoped | Used as created. No second instance. | Live. `Available`, with all seven workloads ready. | Aligned |
| Controller permissions | [Do not elevate](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/deploy-gitops_using_argo_cd_instance_to_manage_cluster_scoped_resources) without need. [Add rules](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/deploy-gitops_additional_permissions_for_cluster_config) for further resources. | The Operator’s own role, plus creating and updating the resource types of our components, listed in [controller-role.yaml](manifests/instance/controller-role.yaml). It cannot delete them. | Live for `GatewayClass`. The rules for the other types are written, but not applied yet. | Aligned |
| Project boundary | [Restrict the default AppProject](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-con_setting_up_argocd_instance) when people without admin rights create Applications | Separate `rhai-demo` project in [app-project.yaml](manifests/instance/app-project.yaml): one repository, this cluster, no GitOps namespaces. The default project is unchanged because only administrators create Applications. | Live. Repository access and one Application work through this project. Rejection of other repositories, kinds or namespaces is not tested. | Aligned |
| Resource tracking | [Annotation tracking and installation ID](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-con_enabling_annotation_based_resource_tracking_in_argo_cd) | `annotation` and `rhai-demo` in [argocd.yaml](manifests/instance/argocd.yaml) | Live. A managed ConfigMap carries the expected tracking and installation IDs. | Aligned |
| Health rule | [Custom health checks](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-con_setting_up_argocd_instance) in the Argo CD resource | One rule, for `DataScienceCluster`, in [argocd.yaml](manifests/instance/argocd.yaml) | Written, but not applied yet. | Pending |
| Console plugin | [Enabled by default](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-gitops_enable_console_plugin) after installation. The [OpenShift 5.0 CLI procedure](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/extend-proc_enabling_dynamic_plugin_using_cli) appends it to `spec.plugins`. | The CLI procedure, in [bootstrap.sh](bootstrap.sh). It is no manifest because several Operators share the list. | Live. After installation from the CLI the plugin was present but disabled. Now the console lists it as enabled and is healthy. Its pages were not opened. | Aligned |

There are no deviations.

## Limitations

- The Operator’s default controller role can change RBAC and impersonate service accounts. In practice it can reach cluster administration, so Red Hat warns against giving others access to `openshift-gitops`. The AppProject is the working boundary. Treat write access to `main` as administrator access to the cluster.
- The AppProject blocks namespaced resources in the two GitOps namespaces. It does not restrict which `Namespace` objects a component may define.
- Argo CD reads `main` from public GitHub over HTTPS. Without GitHub access, running components are unaffected but receive no changes.
- Red Hat’s documentation does not describe the format of the tracking annotation. Our checks expect the format in Argo CD’s own documentation. All 17 component resources matched it on 2026-12-24.
- No Red Hat page was found for the fields that link a Subscription to its InstallPlan. The approval check follows [OLM’s source](https://github.com/operator-framework/operator-lifecycle-manager/blob/master/pkg/controller/operators/catalog/operator.go), and the completed plans on the cluster match it. The check itself has not approved a live plan yet.
- The simulated tests rely on our reading of the products. Live runs matched them for installation, rerun and reconciliation. Interruption and upgrade are not confirmed live.
