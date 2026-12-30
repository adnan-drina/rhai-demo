---
name: review-module-boundaries
description: >
  Use when deciding where a capability belongs, reviewing dependencies between
  the Platform, solutions or demos, checking what a deployment profile pulls in, or changing
  which Argo CD Application owns a resource in rhai-demo.
metadata:
  author: rhai-demo
  version: 1.8.0
  skill-group: Architecture
---

# Review module boundaries

Review a proposal or change without editing files or contacting a cluster. Start from the reported [validation](../../../CONTRIBUTING.md#report-and-review) and concentrate on what no check covers. Read [AGENTS.md](../../../AGENTS.md), [docs/README.md](../../../docs/README.md) and the affected decision records. Use the README for demo context. State whether you are reviewing a design, a working tree or a Git revision. For design work, identify assumptions separately from findings about files.

## Check decision authority

Identify the current decision and the owner of the affected component. Classify the proposal with the [decision rights](../../../docs/README.md#who-decides), including indirect changes to dependencies or trust boundaries. Only a reserved decision needs explicit approval of the project owner for this exact change. If that is missing, flag the affected work as blocked. Present options, consequences and a recommendation to the owner. Never authorize a change through a review.

## Trace the smallest working deployment

1. **Find the consumer.** Name the user-visible outcome. Identify what must work for that outcome and which features are optional. Inspect the affected paths, including new files shown by `git status --short --untracked-files=all`.
2. **Choose the owner.** Use the scope of the Platform and the solutions in [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) and the shared resources in the [Platform architecture](../../../gitops/platform/ARCHITECTURE.md#shared-resource-ownership). Everything for model inference belongs to the Platform. Follow the component from its entry in `argocd/overlays/` to the directory that its `path` names. Check that demo-only components live under `demos/<scenario>/gitops/`. The component check proves unique ownership in Git. Look for what it cannot see: a workload or script that changes another component’s resource, a dedicated dependency split from its component, and a shared setting declared outside its owner.
3. **Follow dependencies.** Start with the stage that selects the component and compare it with the graph in the Platform architecture. No check does this. Trace prerequisites through manifests, configuration, scripts and readiness checks. Include implicit dependencies such as a required CRD, a model ID or a Secret produced elsewhere. Flag cycles, any dependency of the Platform on a solution or demo, and any dependency between solutions without owner approval.
4. **Try leaving things out.** Keep Platform and GPU infrastructure. Remove each unrelated capability from the proposed selection in turn. Identify the first failing reference and whether to declare a dependency, split a component or narrow a check. Then combine two solutions and verify they would reuse shared resources.
5. **Check the trust boundary.** Follow [ADR 0003](../../../docs/decisions/0003-governed-model-access.md) for models and [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#shared-tools-and-human-approval) for tools. Trace evaluation and consumer requests through MaaS. Check restricted candidate access, test evidence and human approval for the specific model revision and configuration. Platform decides about promotion, also when Enterprise Data supplies evidence. Identify which data could reach external providers, which identity accesses tools and what a human approves. Flag changes to existing controls or Argo CD ownership for explicit review.

## Two examples

- A RAG demo proposes its own MaaS gateway. Reuse Platform’s gateway, reuse its approved model and keep retrieval in Data. Check that the demo can run without AI Development or Agents.
- An AI Development Platform workspace checks for the Agent Sandbox API on every install. Trace which workflow needs that API. If only autonomous migration needs it, attach the prerequisite to that workflow. If a shared operator really needs it, declare that dependency explicitly.

## Report

Report the decision ID, whether owner approval is required and whether it is present. Lead with any blocking finding and its consequence. Cite the file and line or the proposal text. Give the smallest correction, the owner and the minimal deployment order. Name one check that proves independence and one that proves reuse. If a resource changes hands, identify the previous owner, proposed owner and pruning risk. Distinguish checks performed from checks still needed.
