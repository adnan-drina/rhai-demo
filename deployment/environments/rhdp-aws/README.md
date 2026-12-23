# Red Hat Demo Platform on AWS

Our primary test environment starts with a preinstalled, multi-node OpenShift cluster. Request **Enable OpenShift Lightspeed** and leave **pre-created users** unchecked. [environment.yaml](environment.yaml) records the expected starting state and schedule. It does not provision infrastructure or trigger power operations.

## Handoff

| Responsibility | What to verify |
| --- | --- |
| RHDP supplies the cluster | Compare the three control-plane nodes and four `m5a.4xlarge` base workers with the request. Count project GPU workers separately. Check the actual release against [versions.yaml](../../../versions.yaml). |
| Platform provisions access and GPUs | Expect one supplied administrator with cluster-admin privileges. Verify the login name. It may differ from `kubeadmin`. Check the configured [identity providers](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-identity_provider_overview_2). Preserve admin access and let `platform-access` establish missing demo identities, groups and permissions. Confirm GPU capacity before provisioning separate workers. |
| Platform adopts Lightspeed | Discover the Operator, installed release, existing `OLSConfig`, provider references and current writer. Review ownership, rollback and supported configuration before handoff. Preserve the installation and avoid a second controller or configuration owner. |

If the cluster differs from the request, record the discrepancy and pause the affected handoff. Use the [Lightspeed integration guide](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_with_llms) for the installed release. The linked edition is a reference only. Verify that the provider supports the governed endpoint. After [model approval and publication](../../../gitops/01-enterprise-ai-platform/model-lifecycle/README.md), test a synthetic prompt and confirm MaaS attribution. Keep Lightspeed pending if compatibility or ownership is unclear.

## Observed state

Read-only review of a fresh cluster on 2026-12-23, before any project deployment.

| Area | Observation | Consequence |
| --- | --- | --- |
| Cluster | OpenShift 5.0.5 on `stable-5.0`. All cluster operators healthy. Node counts and base worker type match the request. Control-plane nodes also accept workloads. | Matches the approved target. |
| GPUs | No GPU nodes or MachineSets. | Verify regional AWS quota before provisioning workers. |
| Lightspeed | **Not installed**, although the owner confirmed it was selected in the RHDP order. A second check the same day found no Operator, API or install attempt. | Raise it with RHDP or order a replacement. The handoff stays paused. |
| cert-manager | Operator 1.21.1 on `stable-v1` with automatic updates and ready issuers, supplied by RHDP. | Meets the Kueue prerequisite here. Published life cycle data did not list 1.21, so confirm its support dates. |
| Identity | One OpenID provider backed by an in-cluster Keycloak with a single replica and database. One user with cluster-admin. `kubeadmin` is absent. | Administrator login depends on Keycloak. Check it first after a restart and preserve the provider when adding demo identities. |
| Certificates | Ingress uses a publicly trusted certificate renewed by cert-manager. The API uses a self-signed chain. | Verify the API with its CA under [ADR 0019](../../../docs/decisions/0019-lightweight-demo-security.md). |
| Storage | `gp3-csi` is the default storage class. No object storage service. | Dynamic provisioning is available. |
| GitOps | No OpenShift GitOps or Argo CD resources. | Bootstrap has no existing owner to reconcile with. |

## Lifecycle

- **Deploy** on a fresh cluster. Verify this checkout’s [cluster and user guard](../../../AGENTS.md#evidence-and-safety), run [preflight](../../../gitops/01-enterprise-ai-platform/README.md#before-the-first-application), bootstrap GitOps and reconcile the selected profiles. Seed reproducible demo data from approved sources.
- **Resume** after RHDP restarts the same environment. For overnight and weekend stops, verify separately that added GPU instances actually stop and return. Recheck the target and user guard, then verify [nodes and Operators](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/administer-graceful_restart), storage, GitOps, GPUs, core readiness, selected inference services, approved model publications, MaaS controls and Lightspeed in order. Preserve existing data. Diagnose failures before any targeted recovery.
- **Rebuild** typically monthly and within three months. Before destruction, agree which data to export and account for project-created AWS resources. Refresh local credentials and target settings, verify the replacement API and administrator, then repeat deployment from Git. Recreate fixtures and restore only approved retained data. Verify the same demo outcomes without relying on the old cluster.

These are planned checks. Record live evidence and unresolved items in the [backlog](../../../BACKLOG.md#rhdp-validation). See [ADR 0016](../../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md).
