# OpenShift GitOps bootstrap

## Product alignment

**OpenShift GitOps 1.23** · Documentation reviewed 2026-12-23 · [Release and evidence status](../01-enterprise-ai-platform/README.md#review-status)

Bootstrap establishes the reconciler before any managed Application. [Bootstrap scope](../01-enterprise-ai-platform/ARCHITECTURE.md#mandatory-components) · [ADR 0012](../../docs/decisions/0012-modular-component-and-deployment-contract.md)

**Target** — [versions.yaml](../../versions.yaml) selects OpenShift GitOps 1.23 on `gitops-1.23`. On 2026-12-23 the reference cluster’s catalog offered 1.23.1. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-04-30 and maintenance until 2027-09-30. Next support deadline 2027-04-30. Nothing is installed or pinned yet.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Operator | [CLI installation](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/install-installing_gitops_operator_using_cli) | Check the OperatorGroup and Subscription in `openshift-gitops-operator`. The documented example uses `latest`. Use the selected channel and record the approval mode. | Check Operator and instance pods separately. | Pending |
| Controller | [User-defined instance](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/configure-gitops_argo_cd_installation) | Decide whether the default instance suffices before creating another controller. | Identify the instance, its namespace and the single controller responsible for these Applications. | Pending |
| Scope | [Cluster-scoped resources](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/deploy-gitops_using_argo_cd_instance_to_manage_cluster_scoped_resources) | Justify cluster scope from the managed resources and review instance permissions. | Verify repository access, AppProject destinations, permitted kinds and resource tracking. | Pending |
