# 0017 · Git workflow and demo releases

**Status** — Accepted by the project owner on 2026-12-23.

**Last amended** — 2026-12-28. The owner approved that a task covers the merge and the push that it names, and allowed fast-forwards. The same day the owner approved worktrees for parallel development, with one shared governance baseline. On 2026-12-24 the owner approved pinning all Applications of a module together, and temporary pins for a migration or a recovery.

## Context

One maintainer works with multiple agents, some of them at the same time. Development needs a single source of desired state. A [fresh demo environment](0016-demo-environment-ownership-and-lifecycle.md) must also be able to reproduce the Git state of a validated release as development continues.

## Decision

- Keep `main` as the only long-lived branch. Small isolated changes may land directly. Squash short-lived branches for larger changes, upgrades or parallel work, or fast-forward one whose commits are clean. Pull requests are optional.
- Agents may make validated local commits within approved scope. Only the owner authorizes merges into `main` and pushes. An approved task covers the merge and the push that it names, once the checks have passed. The creation and publication of release tags always need an approval of their own. [Architecture approval](0007-architectural-authority.md) remains separate.
- Agents develop in parallel in native Git worktrees, each with its own short-lived branch. The primary checkout stays on `main` for integration, publication and live deployment. Only one integration or deployment runs at a time.
- All worktrees share the accepted [governance baseline](../../PROJECT.md#changing-a-decision). Only the owner accepts changes to it, in the primary checkout.
- Derive immutable annotated tags from the OpenShift and OpenShift AI releases that the [validated commit declares](0015-product-version-management-and-controlled-upgrades.md). Use `rhocp-<ocp>-rhoai-<ai>-r<N>` with a revision sequence per pair. Require successful live validation of that exact commit.
- Argo CD tracks `main` for development. For a release, resolve the approved tag to one commit and pin the ApplicationSet of every selected module to it, which pins all of its Applications. Mixed revisions are never a release. Preserve [single ownership](0012-modular-component-and-deployment-contract.md#ownership) and [readiness gates](0012-modular-component-and-deployment-contract.md#dependencies-and-readiness).

### Temporary pins

A migration or a recovery may pin Argo CD to a commit without a release tag. The owner approves each one before it is applied. The approval names:

1. **Purpose** — the one operation that needs it
2. **Commit** — reviewed and published on `main`
3. **Scope** — the Applications that it covers
4. **Recovery** — how to go back if the operation fails
5. **End** — the condition that returns everything to `main`

A temporary pin is not a release and not a validated state, however healthy the cluster is. The scripts label it that way.

## Consequences

Treat a push to `main` as a potential deployment. Correct published changes with a new commit. Never force-push, rewrite published history or move a release tag. A tag identifies Git state. Product compatibility, data recovery and the [release checks](../../CONTRIBUTING.md#demo-releases) still apply.

[Current decisions and approval process](../../PROJECT.md)
