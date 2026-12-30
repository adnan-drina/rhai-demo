# 0017 · Git workflow and demo releases

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-30. The owner approved fast-forward as the preferred integration and cleanup as part of every change. Git holds the earlier amendments.

## Context

Several changes can be in progress at the same time. Development needs a single source of desired state. A [fresh demo environment](0016-demo-environment-ownership-and-lifecycle.md) must also be able to reproduce the Git state of a validated release as development continues.

## Decision

- Keep `main` as the only long-lived branch. Small isolated changes may land directly. Pull requests are optional.
- Every change follows the same workflow, whether a person or an AI assistant makes it: **Implement → Validate → Integrate → Verify → Clean up**.
- Prefer to fast-forward `main` to a short-lived branch with clean, logical commits. Squash only a fragmented or experimental history.
- Whoever completes the integration coordinates the cleanup with the original contributor. After successful integration and verification, remove the completed worktree and its temporary branch. Preserve unintegrated work and active worktrees.
- Contributors commit validated changes locally. [Who may publish](#who-may-publish) depends on the change.
- Parallel changes are developed in native Git worktrees, each with its own short-lived branch. The primary checkout stays on `main` for integration, publication and live deployment. Only one integration or deployment runs at a time.
- All worktrees share the accepted [governance baseline](../README.md#changing-a-decision). Only the owner accepts changes to it, in the primary checkout.
- Derive immutable annotated tags from the OpenShift and OpenShift AI releases that the [validated commit declares](0015-product-version-management-and-controlled-upgrades.md). Use `rhocp-<ocp>-rhoai-<ai>-r<N>` with a revision sequence per pair. Require successful live validation of that exact commit.
- Argo CD tracks `main` for development. For a release, resolve the approved tag to one commit and pin the ApplicationSet of every selected module to it, which pins all of its Applications. Mixed revisions are never a release. Preserve [single ownership](0012-modular-component-and-deployment-contract.md#ownership) and [readiness gates](0012-modular-component-and-deployment-contract.md#dependencies-and-readiness).

### Who may publish

| Change | Authorization to merge into `main` and push |
| --- | --- |
| Routine documentation, walkthroughs, evidence and backlog, none of it protected | Standing, within the scope of the work |
| Implementation | The assignment, including corrections on the way |
| Protected files | The owner’s review and [acceptance](../README.md#changing-a-decision) of the baseline first |
| Release tags | Always an approval of their own |

Every publication meets four conditions:

1. The existing checks pass.
2. It contains only authorized changes. That includes every other commit that the push would publish.
3. It changes no architectural decision and no protected behavior, unless the owner approved exactly that.
4. It disturbs no deployment or demonstration that is running in the [shared environment](0016-demo-environment-ownership-and-lifecycle.md#shared-environment).

### Temporary pins

A migration or a recovery may pin Argo CD to a commit without a release tag. The owner approves each one before it is applied, by itself or as part of an assignment. The approval names:

1. **Purpose** — the one operation that needs it
2. **Commit** — reviewed and published on `main`
3. **Scope** — the Applications that it covers
4. **Recovery** — how to go back if the operation fails
5. **End** — the condition that returns everything to `main`

A temporary pin is not a release and not a validated state, however healthy the cluster is. The scripts label it that way.

## Consequences

Treat a push to `main` as a potential deployment. Correct published changes with a new commit. Never force-push, rewrite published history or move a release tag. A tag identifies Git state. Product compatibility, data recovery and the [release checks](../../CONTRIBUTING.md#demo-releases) still apply.

[Current decisions and approval process](../README.md)
