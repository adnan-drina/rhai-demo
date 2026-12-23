# Demo-specific GitOps components

Use `gitops/demos/<scenario>/` only for components deployed specifically for that scenario. Match the directory name in [demos/](../../demos/README.md), where the walkthrough, source code and fixtures live. Keep shared services in their [owning modules](../README.md#reusable-ai-modules).

For example, a future Enterprise RAG demo UI could use `gitops/demos/enterprise-rag/ui/manifests/`. Register its Application in [applications/](../applications/). No demo components are deployed yet.
