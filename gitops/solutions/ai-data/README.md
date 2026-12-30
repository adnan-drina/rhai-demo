# Enterprise Data

Connect authorized enterprise content to models and agents. Own ingestion, processing, embeddings, vector storage, retrieval, reranking, customization and fine-tuning workflows. Own advanced evaluation: custom datasets, enterprise knowledge, RAG, red teaming, judge models and application guardrails. Use Platform’s MLflow and EvalHub for it, as [ADR 0021](../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#model-evaluation) describes. Return any new model to Platform for [qualification and approval](../../platform/models/README.md#model-lifecycle).

This solution builds on [Enterprise AI Platform](../../platform/README.md) and uses approved embedding, reranking and generation models through MaaS. It needs no other solution. Implementation is pending. See the [AI Security](../../../demos/ai-security/README.md) and [Enterprise RAG](../../../demos/enterprise-rag/README.md) walkthroughs.

## Planned checks for AI Security

Use one OpenShift AI pipeline to compare the same private Qwen deployment with and without NeMo Guardrails. Keep MaaS authentication and limits on both paths. Isolate the comparison from user traffic.

The reference project `rhoai3-coding-demo` ran AVID Security (`avid_security`) separately. Its qualification pipeline used a context-aware scan (`intents`) for the paired comparison. For this demo, first confirm that the installed [EvalHub](../../platform/components/evalhub/README.md#verify) release offers a Garak provider that can run AVID Security on both paths. Verify that both runs use the same test cases before comparing them. The current [provider list](../../platform/components/evalhub/instance/evalhub.yaml) omits Garak.

- Record the model and policy revisions, generation settings, probe set and detector versions with the paired runs in MLflow. Change only the guardrails.
- Compare findings by probe and report the number of completed attempts. Check valid requests separately for false refusals. Treat timeouts, errors and truncated replies as inconclusive. Keep raw prompts and replies private.
- Review the differences with the application team. The pipeline does not change model access or promotion.

## Planned checks for Enterprise RAG

For the [two revisions of ORD-17](../../../demos/enterprise-rag/README.md#step-1--find-the-original-rule), verify ingestion, retrieval and evaluation. A single unauthorized disclosure fails the access test.

- **Source** — Keep the revisions separate. Record the source ID, revision, owner, classification, access group, effective time, ingestion run and passage ID. Trace the reference through parsing, chunking, embedding, retrieval and citation.
- **Update** — Measure the update delay. Confirm that retrieved passages exclude the old revision.
- **Missing evidence** — Ask as the authorized developer about an unrelated refund policy. Expect the assistant to say that it lacks evidence.
- **Access** — As an authorized operator, inspect the access decision. Confirm that no restricted passage entered the colleague’s model context. Withdraw the developer’s read permission. Repeat the question in a fresh session and check cached results.
- **Quality** — Compare two retrieval settings on the same document snapshot and questions. Change only one variable, such as chunk size. Count correct revisions, supported answers, correct abstentions and disclosures separately. Compare latency and token use.

Where supported, compare EvalHub experiments in MLflow. Report access failures separately from retrieval scores. For a combined demo, repeat the access checks with separate agent identities. The standalone demo requires neither an agent runtime nor a developer portal.
