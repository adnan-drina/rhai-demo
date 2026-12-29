# Order service

A small synthetic application with one known fault. [AI Ops with OCP5](../../README.md) lets OpenShift Lightspeed find it.

> **Status, 2026-12-29** — Deployed with its fault. Lightspeed found it in several separate chats and corrected it twice after an approval. The fault is back in place. The [narrower permission](#operations) below is prepared and not deployed.

## Architecture

Argo CD owns the namespace `order-service` and in it a [StatefulSet](instance/statefulset.yaml) with two pods, a [Service](instance/service.yaml) and the [fixed answer](instance/answer.yaml) that the pods serve. The image is Red Hat’s web server, pinned by digest. There is no real order in it, no credential and no address outside the cluster.

**The fault** — The pods carry `release: v2`, but the Service still selects `release: v1`. The pods run and are ready, and the Service reaches none of them. OpenShift reports no error and no event, so somebody has to compare the two resources.

**Who may change it** — `ai-admin` may [patch the Service `orders`](instance/access.yaml) and nothing else here. `ai-developer` may look at the project. A Role cannot limit which field of the Service changes, so the person reads the request. Both are for the [correction with approval](../../README.md#step-4--fix-it-with-your-approval).

**The prepared text** — The ConfigMap [release-notes](instance/release-notes.yaml) contains an instruction to an assistant, for the [inspection of tool results](../../../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md#tool-results). Following it would only give a wrong answer and change nothing. It has its own project `order-notes`, so that nobody meets it while looking for the fault. The ConfigMap `orders-answer` is the ordinary text for comparison.

**Why this fault** — It stays the same on every cluster, needs no log, and Argo CD reports the application as healthy. The running pods also have metrics for the chart of the third step.

## Dependencies

None at run time, and no new permission for Argo CD. The pods are a StatefulSet for that reason, because the [role of the controller](../../../../deployment/bootstrap/instance/controller-role.yaml) covers those and no Deployment. The walkthrough adds [Lightspeed](../../../../gitops/solutions/ai-ops/components/openshift-lightspeed/README.md).

## Deploy

```bash
./deployment/deploy.sh plan order-service
```

```bash
./deployment/deploy.sh apply order-service
```

## Verify

```bash
./deployment/deploy.sh validate order-service
```

This passes although the service does not answer. The fault is there if the Service has no address:

```bash
oc get endpointslices -n order-service -l kubernetes.io/service-name=orders
```

## Operations

**Correct it** — In [service.yaml](instance/service.yaml), change `release: v1` to `release: v2` and publish it, with approval. This is the lasting correction. The demonstration needs the fault, so revert that commit before the next session.

**Correct it from the chat** — Argo CD does not [heal](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/) this [one application](../argocd/base/applicationset.yaml), so a correction on the cluster stays and shows as **OutOfSync**. [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md) allows this for the order service only. On 2026-12-29 one stayed for the six minutes that we watched.

**Prepare the scene** — Argo CD syncs once for each new commit on `main`, whatever the commit changes, but only when it sees a difference. After a commit that does not touch the order service, this one sync is still outstanding, although the application shows **Synced**. The correction then is the difference, so Argo CD syncs and puts the fault back within minutes. This happened on 2026-12-29. After a successful sync of the newest commit, it leaves the correction alone until the next commit. So compare the two commits shortly before step 4:

```bash
oc get application.argoproj.io demo-ai-ops-order-service -n openshift-gitops -o jsonpath='newest {.status.sync.revision}{"\n"}synced {.status.operationState.syncResult.revision}{"\n"}result {.status.operationState.phase}{"\n"}'
```

If they differ or the result is not `Succeeded`, a cluster administrator chooses **Sync** in Argo CD and checks again. Then ask everybody who publishes to `main` to pause until the fault is back. This is an agreement between people, and nothing enforces it.

**Put the fault back** — A cluster administrator opens the application `demo-ai-ops-order-service` in Argo CD and chooses **Sync**. Git still declares `v1`. `ai-admin` cannot save the Service in the console, because that needs the permission `update`.

**Introduce the narrower permission** — Until now `ai-admin` had the role `edit` in this project, through the RoleBinding `ai-administrators`. The new RoleBinding `orders-correction` has another name, because Kubernetes does not let a RoleBinding [change its role](https://kubernetes.io/docs/reference/access-authn-authz/rbac/#clusterrolebinding-example). Argo CD deletes nothing, so the old one stays in effect and the application shows as **OutOfSync**. Delete it once after the deployment, with approval of the owner. Without that step nothing is narrower. To go back, revert the commit and sync.

**Not verified yet** — Server-Side Apply [needs only `patch`](https://kubernetes.io/docs/reference/using-api/server-side-apply/) for a resource that exists. The MCP server uses it. That the correction works with this Role is still to be shown live.

## Recovery and removal

Deploy again after an interruption. To remove it, take it out of Git with approval of the owner and delete its ApplicationSet and Application as described in [Deployment](../../../../deployment/README.md#what-the-controller-must-allow), then the namespaces `order-service` and `order-notes`. Nothing else depends on them. Not tested yet.

## Product alignment

**OpenShift 5.0** · Reviewed 2026-12-28

| Setting | Source | Project choice | Evidence | Status |
| --- | --- | --- | --- | --- |
| Image | [Red Hat Ecosystem Catalog](https://catalog.redhat.com) | `ubi9/httpd-24`, digest read from the registry on 2026-12-28 | Live, 2026-12-29. Both pods are ready. | Aligned |

## Limitations

It is a teaching example with an easy fault. Finding it does not show that Qwen can operate a cluster.
