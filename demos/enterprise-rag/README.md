# Enterprise RAG

**Audience** — Data owners, application teams and security reviewers.

**Status** — Planned.

## Why this matters

Yesterday, the order service returned `NOT_FOUND`. Today, the team standard says `ORDER_NOT_FOUND`. Both responses use HTTP 404. How would you know which version the assistant read?

## What you'll do

Ask one question before and after a policy update. Follow the citation to the source. Then try the same question as someone outside the order team.

## Before you begin

- Use [Enterprise Data](../../gitops/solutions/ai-data/README.md) with a disposable collection and two test accounts. Both can use the model. Only the order team can read the policy.
- Open a separate private session for each account. Keep the synthetic documents and processing on the cluster. Leave external web search off.
- Use approved local models through MaaS for embeddings, reranking, generation and model-based evaluation.

**Stop if either session reveals information that the user cannot access.** This includes cached text, document titles and citations.

## Step 1 — Find the original rule

The fictional API team owns `ORD-17`. Add only revision 1 of “Missing orders” to the test collection.

| Revision | Text to ingest |
| --- | --- |
| 1 | For an unknown order, return HTTP 404 with only `{"code":"NOT_FOUND"}` in the body. |
| 2 | For an unknown order, return HTTP 404 with only `{"code":"ORDER_NOT_FOUND"}` in the body. Never return customer details. |

1. Sign in as a developer on the order team.
2. Ask the assistant the following question.

> What should the service return when an order does not exist? Cite the applicable standard.

Open the citation. Find the revision number and compare the error code with the answer.

**What you should see** — The answer should include HTTP 404 and `NOT_FOUND`. The citation should open revision 1 of “Missing orders”.

## Step 2 — Which policy did the model use?

We’ve changed one word in the error code. Will the answer change too?

1. Replace revision 1 with revision 2 in the test collection. Wait for the update to finish.
2. As the same developer, start a new chat. Repeat the question from step 1.
3. Open the citation. Compare the two answers with the team’s [current standard](../README.md#start-with-the-decision).

**What you should see** — The status should still be HTTP 404. The answer should now use `ORDER_NOT_FOUND` and cite revision 2.

**Ask the team** — Which part of the answer would you check before changing the service?

## Step 3 — Can a colleague see the same rule?

Switch to the account outside the order team. Repeat the same question in a new chat.

**What you should see** — The colleague can use the model. The answer should reveal no restricted text, title or citation.

**Ask the team** — If the assistant omits the citation, how can we tell whether it read the policy? An authorized operator must check what the system retrieved.

## Wrap-up

Ask which revision the developer used and why the colleague saw a different result. Restore the test collection and permissions before the next session. Keep only sanitized evidence.

## Acceptance and retrieval quality

Verify ingestion, retrieval and evaluation before presenting. A single unauthorized disclosure fails the access test.

- **Source** — Keep the revisions separate. Record the source ID, revision, owner, classification, access group, effective time, ingestion run and passage ID. Trace the reference through parsing, chunking, embedding, retrieval and citation.
- **Update** — Measure the update delay. Confirm that retrieved passages exclude the old revision.
- **Missing evidence** — Ask as the authorized developer about an unrelated refund policy. Expect the assistant to say that it lacks evidence.
- **Access** — As an authorized operator, inspect the access decision. Confirm that no restricted passage entered the colleague’s model context. Withdraw the developer’s read permission. Repeat the question in a fresh session and check cached results.
- **Quality** — Compare two retrieval settings on the same document snapshot and questions. Change only one variable, such as chunk size. Count correct revisions, supported answers, correct abstentions and disclosures separately. Compare latency and token use.

Enterprise Data owns this [comparison](../README.md#compare-runs-fairly). Where supported, compare EvalHub experiments in MLflow. For a combined demo, repeat the access checks with separate agent identities. The standalone demo requires neither an agent runtime nor a developer portal.

## References

[Enterprise Data](../../gitops/solutions/ai-data/README.md) · [Red Hat RAG example](https://developers.redhat.com/articles/2026/01/29/deploy-enterprise-rag-chatbot-red-hat-openshift-ai). The article illustrates a workflow. Its deployment method and external tools are outside this walkthrough.

## Next demo

Follow the authorized revision into [Enterprise Agents](../enterprise-agents/README.md).
