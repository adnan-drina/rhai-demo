# Red Hat Demo Platform on AWS

Our primary test environment starts with a preinstalled, multi-node OpenShift cluster. Leave **Enable OpenShift Lightspeed** and **pre-created users** unchecked. [environment.yaml](environment.yaml) records the expected OpenShift release, starting state and schedule. It does not provision infrastructure or trigger power operations.

## Handoff

| Responsibility | What to verify |
| --- | --- |
| RHDP supplies the cluster | Compare the three control-plane nodes and four `m5a.4xlarge` base workers with the request. Count project GPU workers separately. Check the actual release against [environment.yaml](environment.yaml). |
| Platform provisions access and GPUs | Expect one supplied administrator with cluster-admin privileges. Verify the login name. It may differ from `kubeadmin`. Check the configured [identity providers](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-identity_provider_overview_2). Preserve admin access and let `platform-access` establish missing demo identities, groups and permissions. Confirm GPU capacity before provisioning separate workers. |
| AI Ops provisions Lightspeed | Expect no installation. [AI Ops](../../../gitops/solutions/ai-ops/README.md) owns it under [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). If the Operator or an `OLSConfig` already exists, find out what installed it and agree a handoff before AI Ops writes anything. |

If the cluster differs from the request, record the discrepancy and pause the affected activity. For AI Ops, use the [Lightspeed integration guide](https://docs.redhat.com/en/documentation/red_hat_openshift_lightspeed/2.0/integrate-con_integrate_with_llms) for the installed release. The linked edition is a reference only. Verify that the provider supports the governed endpoint. After [model approval and publication](../../../gitops/platform/models/README.md#model-lifecycle), test a synthetic prompt and confirm MaaS attribution. Keep Lightspeed pending if compatibility or ownership is unclear.

## Preflight

Run the [preflight](../../commands/preflight.sh) before GitOps bootstrap, after every restart and on each replacement cluster. It only reads from the cluster and is safe to repeat.

```bash
./deployment/deploy.sh preflight
```

It needs `oc`, `jq`, Ruby, `curl`, Git, `openssl`, this checkout’s `.env` and the supplied administrator login. It compares the cluster with [environment.yaml](environment.yaml):

- The configured server and user match, and the user is a cluster administrator.
- OpenShift is the expected release, all cluster Operators have settled, and the ordered nodes are Ready.
- One default storage class exists, and the Red Hat and certified catalogs are ready. They still offer every build that Git pins.
- No Argo CD or OpenShift AI is installed that this project did not install. It adopts nothing.

Exit code 0 means that the environment is suitable, 1 that something failed, and 2 that something is still starting or cannot be read. [Bootstrap](../../bootstrap/README.md) runs the same preflight and continues only with 0. What a single product needs, such as cert-manager for Kueue, is checked with its stage.

**Check these yourself**, because the cluster cannot show them or a permanent check costs more than it saves:

- the date and time when RHDP stops and destroys the environment. Both must be well after the planned run, because a stop interrupts it
- the AWS vCPU quota and regional capacity for the chosen GPU instances, with AWS or RHDP
- after a restart, that you can sign in to the console. The provider is a single Keycloak on the cluster.
- that the `oc` client is close to the cluster release, with `oc version`
- certificate requests that wait for approval, if nodes stay NotReady after a restart

GPU readiness belongs to [`gpu status`](../../README.md#pause-and-resume-the-gpu) and to the validation of its components, not to the environment.

### Demo API access

Use the current `oc` login. [ADR 0019](../../../docs/decisions/0019-lightweight-demo-security.md) allows the configured RHDP demo API to use a self-signed certificate with verification skipped. No new login or CA setup is required. Preflight prints `INFO` and continues with the usual server URL and user checks. That message alone has no effect on the exit code or bootstrap.

Without certificate verification, an impersonator could intercept the login token. A successful check confirms the expected URL and user but cannot prove server identity.

### Red Hat references

| Check | Reference |
| --- | --- |
| Nodes, certificate requests and cluster Operators | [Restarting a cluster](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/administer-graceful_restart). An administrator approves requests and uncordons nodes. |
| Default storage | [Changing the default storage class](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/storage-dynamic_provisioning_change_default_class_2). [OpenShift AI 3.6](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_the_openshift_ai_operator) needs one with dynamic provisioning. |
| cert-manager | [Installing the Operator](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-cert_manager_install_cli) |
| GitOps | [Installing OpenShift GitOps 1.23](https://docs.redhat.com/en/documentation/red_hat_openshift_gitops/1.23/install-installing_gitops_operator_using_cli) |

## Observed state

What RHDP supplied on 2026-12-23, before any project deployment. Expect to rerun preflight a few minutes after a restart, because default ingress can still be unavailable.

| Area | Observation | Consequence |
| --- | --- | --- |
| Cluster | OpenShift 5.0.5 on `stable-5.0`. All cluster operators healthy. Node counts and base worker type match the request. Control-plane nodes also accept workloads. | Matches the expected release. |
| cert-manager | Operator 1.21.1 on `stable-v1` with automatic updates and ready issuers, supplied by RHDP. | Meets the Kueue prerequisite here. Published life cycle data did not list 1.21, so confirm its support dates. |
| Identity | One OpenID provider backed by an in-cluster Keycloak with a single replica and database. One user with cluster-admin. `kubeadmin` is absent. | Administrator login depends on Keycloak. Check it first after a restart and preserve the provider when adding demo identities. |
| Certificates | Ingress uses a publicly trusted certificate renewed by cert-manager. The API uses a self-signed chain. | See [demo API access](#demo-api-access) for the accepted login settings. |
| Storage | `gp3-csi` is the default storage class. No object storage service. | Dynamic provisioning is available. |

## Lifecycle

If you [share the environment](../../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#shared-environment), coordinate each step. Watch the end date and keep the evidence before you retire it. The [deployment guide](../../README.md) holds the commands.

- **Deploy** on a fresh cluster. Follow [Start on a new cluster](../../README.md#start-on-a-new-cluster). Seed reproducible demo data from approved sources.
- **Resume** after RHDP restarts the same environment. For overnight and weekend stops, verify separately that added GPU instances actually stop and return. Rerun [preflight](#preflight), which rechecks the target and user guard, then verify [nodes and Operators](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/administer-graceful_restart), storage, GitOps, GPUs, core readiness, selected inference services, approved model publications, MaaS controls and any selected consumers in order. Preserve existing data. Diagnose failures before any targeted recovery.
- **Rebuild** typically monthly and within three months. Before destruction, agree which data to export and account for project-created AWS resources. Refresh local credentials and target settings, verify the replacement API and administrator, then repeat deployment from Git. Recreate demo data and restore only approved retained data. Verify the same demo outcomes without relying on the old cluster.

The README of the [GitOps bootstrap](../../bootstrap/README.md) holds the evidence of all clusters so far. The first two no longer exist. The bootstrap and all stages passed their validation after the unplanned restart of 2026-12-30 and on the [new cluster of that day](../../README.md#what-happens-on-the-way). An upgrade is still open. Record live evidence and unresolved items in the [backlog](../../../docs/BACKLOG.md#rhdp-validation). See [ADR 0016](../../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md).
