# Rehearse the move to the ApplicationSet

This proves on the live cluster what the [migration](../../README.md#move-to-the-applicationset) relies on: that an ApplicationSet adopts an existing Application, lets it go again and never touches its resources. Red Hat does not document the adoption, so nothing real moves before this has worked.

Everything here is disposable and called `applicationset-rehearsal`: one [Application](application.yaml), one [ApplicationSet](applicationset.yaml) and one namespace with one ConfigMap. They share nothing with the Platform or with `bootstrap-smoke-test`. The ApplicationSet has [the settings of the real one](../../../gitops/platform/argocd/base/applicationset.yaml), and an offline test compares them.

**The rehearsal needs its own owner approval.** It writes to the cluster and approves neither the pin nor the migration. Run it before the new structure is published, because it uses the test manifests of the published one.

## Prepare

The five Platform Applications and `bootstrap-smoke-test` are `Synced` and `Healthy`, and this passes, including the [controller policy](../../README.md#what-the-controller-must-allow):

```bash
./deployment/deploy.sh validate bootstrap
```

Then define the helpers in Bash, in the root of this checkout. Every live command checks the cluster and user guard first and does nothing if that fails. `verify_revision` accepts only a full commit SHA that the published `main` contains. Without one, nothing is registered, adopted or restored. Releasing and removing stay possible.

```bash
source deployment/lib/guard.sh
app=applicationset-rehearsal repo=https://github.com/adnan-drina/rhai-demo.git
sha=$(git ls-remote "$repo" refs/heads/main | cut -f1)
verify_revision() {
  [[ $sha =~ ^[0-9a-f]{40}$ ]] && git fetch --quiet "$repo" refs/heads/main && git merge-base --is-ancestor "$sha" FETCH_HEAD && return
  echo "Stop: '$sha' could not be verified as a full commit SHA of the published main." >&2; return 1
}
register() { verify_revision && load_env && check_oc_logged_in && sed "s|refs/heads/main|$sha|" deployment/tests/rehearsal/application.yaml | oc apply --server-side --field-manager=rhai-demo -f -; }
observe() {
  load_env && check_oc_logged_in || return
  oc get applications.argoproj.io "$app" -n openshift-gitops -o json | jq -c '{uid: .metadata.uid, owner: [.metadata.ownerReferences[]?.name], finalizers: (.metadata.finalizers // []),
    follows: .spec.source.targetRevision, at: .status.sync.revision, sync: .status.sync.status, health: .status.health.status}'
  oc get "namespace/$app" configmap/bootstrap-smoke-test -n "$app" -o json |
    jq -c '.items[] | {kind, uid: .metadata.uid, created: .metadata.creationTimestamp, tracked: .metadata.annotations["argocd.argoproj.io/tracking-id"], message: .data.message}'
}
absent() {
  local found
  load_env && check_oc_logged_in && found=$(oc get application,applicationset "$app" -n openshift-gitops --ignore-not-found -o name && oc get namespace "$app" --ignore-not-found -o name) || return
  [[ -z $found ]] && echo "Nothing named $app exists" || { echo "Stop: $found" >&2; return 1; }
}
```

Both of these must succeed. The first confirms the commit, the second that nothing named `applicationset-rehearsal` exists yet.

```bash
verify_revision && echo "Pinned to $sha"
```

```bash
absent
```

## Run

Run `observe` after each step and wait until it shows the expected result, for up to five minutes. Keep its output. **Every `uid` and `created` stays the same from step 1 to step 5.**

1. **Register directly**, as the earlier command did, pinned to the published commit. Expected: `owner` is empty, `follows` is the SHA, `Synced` and `Healthy`.

   ```bash
   register
   ```

2. **Adopt.** Expected: `owner` is `applicationset-rehearsal`, `follows` is `refs/heads/main`, `finalizers` is empty.

   ```bash
   verify_revision && load_env && check_oc_logged_in && oc apply --server-side --field-manager=rhai-demo -f deployment/tests/rehearsal/applicationset.yaml
   ```

3. **Reconcile while adopted.** Change the ConfigMap. Expected: `message` returns to `Reconciled from Git`.

   ```bash
   load_env && check_oc_logged_in && oc patch configmap bootstrap-smoke-test -n applicationset-rehearsal --type=merge -p '{"data":{"message":"changed"}}'
   ```

4. **Release**, exactly as the rollback does. Expected: the ApplicationSet is gone, the Application stays and `owner` is empty. Kubernetes deletes dependents in the background, so observe again after five minutes.

   ```bash
   load_env && check_oc_logged_in && oc delete applicationset applicationset-rehearsal -n openshift-gitops --cascade=background
   ```

5. **Restore the earlier management.** Patch the revision, then register again. Expected: `register` reports no conflict, `follows` is the SHA, `owner` is empty, `Synced` and `Healthy`. Repeat step 3. The ConfigMap must return again.

   ```bash
   verify_revision && load_env && check_oc_logged_in && oc patch applications.argoproj.io applicationset-rehearsal -n openshift-gitops --type=merge -p "{\"spec\":{\"source\":{\"targetRevision\":\"$sha\"}}}"
   ```

   ```bash
   register
   ```

6. **Remove the disposable resources.** The Application has no finalizer, so its namespace goes separately.

   ```bash
   load_env && check_oc_logged_in && oc delete applications.argoproj.io applicationset-rehearsal -n openshift-gitops && oc delete namespace applicationset-rehearsal
   ```

## Decide

**Any other result means no migration.** A new `uid`, a lost Application or resource, an owner that stays, a conflict in step 5 or a ConfigMap that does not return each disproves something that the migration relies on. Stop, keep the output and review the procedure with the owner. Step 6 cleans up from every state. If the ApplicationSet still exists, delete it first as in step 4.

If everything matches, record the date, the Argo CD version and the result in the [backlog](../../../BACKLOG.md#component-deployment). Leave out cluster addresses.

The rehearsal changes the revision of an Application, not its directory. The first move with a new directory is `bootstrap-smoke-test` in the migration.
