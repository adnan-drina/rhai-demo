# Enterprise RAG

**Planned walkthrough for data owners, application teams and security reviewers.** Use retrieval-augmented generation (RAG) to explain why an order service returns a particular error. The ingestion pipeline, retrieval service and evaluation runs are pending.

## Prepare two revisions of one synthetic standard

The fictional API team owns document `ORD-17`, section “Missing orders”. Only the order team can read it. Give one test identity access and use a second identity outside that group. Both identities may use the model. This isolates document access from model access.

| Revision | Text to ingest | When to use it |
| --- | --- | --- |
| 1 | For an unknown order, return HTTP 404 with only `{"code":"NOT_FOUND"}` in the body. | Initial index |
| 2 | For an unknown order, return HTTP 404 with only `{"code":"ORDER_NOT_FOUND"}` in the body. Never return customer details. | Replacement and current standard for the [modernization story](../README.md) |

Keep the revisions separate during ingestion. Record the source ID, revision, owner, classification, access group, effective time, ingestion run and passage ID. Carry the source reference through parsing, chunking, embedding, retrieval and citation.

## Ask the same question each time

> What should the service return when an order does not exist? Cite the applicable standard.

| Action | Expected evidence |
| --- | --- |
| Ask as an authorized developer with revision 1 indexed. | The answer includes HTTP 404 and the original code. The citation opens the matching passage and revision. |
| Replace revision 1 with revision 2 in the test collection. Wait for the update to finish and ask again. | The answer uses the new code and cites revision 2. Inspect retrieved passages to confirm the superseded text is absent. Record the update delay. |
| Ask as the restricted user in a separate session. | The restricted passage never enters model context. The answer reveals no private wording, document title or citation. Inspect the access decision as an authorized operator. |
| Ask the authorized user about an unrelated refund policy. | The system reports insufficient evidence instead of inventing a rule or citation. |
| Withdraw the test identity’s read permission, start a fresh session and repeat. | The previously available passage is no longer returned. Check that cached results respect the access change. |

For a combined agent scenario, repeat the access comparison with separately authorized agent identities when available. The standalone RAG demo requires neither an agent runtime nor a developer portal.

## Evaluate the result

Compare two retrieval settings on the same document snapshot and question set. Change one variable, such as chunk size. Count correct source revisions retrieved, answers supported by their citations, correct abstentions and unauthorized disclosures separately. Record latency and token use alongside those counts. A single unauthorized disclosure fails the access test.

Data owns the evaluation workflow. Where supported, compare EvalHub experiments using shared MLflow tracking. Follow the [common comparison guide](../README.md#compare-runs-fairly).

Use the [Enterprise Data module](../../gitops/03-enterprise-data/README.md) with approved models from the [enterprise-rag profile](../../deployment/profiles/README.md).

**Data flow.** Use synthetic documents and on-cluster processing. Send embedding, reranking, generation and model-based evaluation calls through MaaS. No external web search is part of this scenario. The [Red Hat RAG example](https://developers.redhat.com/articles/2026/01/29/deploy-enterprise-rag-chatbot-red-hat-openshift-ai) illustrates a workflow. Its deployment method and external tools are outside this walkthrough.
