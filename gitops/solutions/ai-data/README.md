# Enterprise Data

Connect authorized enterprise content to models and agents. Own ingestion, processing, embeddings, vector storage, retrieval, reranking, customization and fine-tuning workflows. Own advanced evaluation: custom datasets, enterprise knowledge, RAG, red teaming, judge models and application guardrails. Use Platform’s MLflow and EvalHub for it, as [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation-and-promotion) describes. Return any new model to Platform for [qualification and approval](../../platform/models/README.md#model-lifecycle).

This solution builds on [Enterprise AI Platform](../../platform/README.md) and uses approved embedding, reranking and generation models through MaaS. It needs no other solution. Implementation is pending. See [Enterprise RAG](../../../demos/enterprise-rag/README.md) for the walkthrough.
