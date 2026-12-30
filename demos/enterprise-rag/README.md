# Enterprise RAG

**Who this is for** — Data owners, application teams and security reviewers.

## Why this matters

A developer asks how to handle a missing order. Yesterday’s team standard specified `NOT_FOUND`. Today’s revision says `ORDER_NOT_FOUND`. Both specify HTTP 404.

**The assistant cites the right document. Did it use the right revision?**

Retrieval-augmented generation (RAG) lets a model use passages from your organization’s documents. In this planned OpenShift AI example, you’ll trace the answer to a specific passage and check whether someone outside the order team can retrieve it.

## What you'll do

Compare the answers to one question before and after a policy update. Decide which response to implement. Then consider what a colleague outside the order team should be able to learn.

## How it works

In this [Enterprise Data example](../../gitops/solutions/ai-data/README.md#planned-checks-for-enterprise-rag), two people could ask the same question. Their document permissions would determine which passages reach the model.

| Component | Role in the proposed design |
| --- | --- |
| Embedding model | Represents your question and each policy passage as a list of numbers called a vector. |
| Vector store | Compares the vectors to find relevant passages, even when you use different words. |
| Retrieval service | Checks which passages you may read and sends only those passages with your question. |
| [Models-as-a-Service](../../gitops/platform/components/models-as-a-service/README.md) (MaaS) | Gives the application access to the private model that answers your question using the selected passages. |

## Before you begin

Without a cluster, compare the two revisions in step 1 and predict the answer for each user. The steps describe the expected behavior once [Enterprise Data](../../gitops/solutions/ai-data/README.md) is available.

- Use a disposable collection and two test accounts in separate browser profiles. Both accounts can use the model. Only the order team can read the policy.
- Keep the synthetic documents and processing on the cluster. Leave external web search off. Use approved local models through MaaS for embeddings, reranking, generation and model-based evaluation.
- **Stop if either account sees information that the user has no permission to read.** This includes cached text, document titles and citations.

## Step 1 — Find the original rule

The fictional API team owns the standard `ORD-17`, “Missing orders”. Which part of the response changes between these revisions?

| Revision | Text to ingest |
| --- | --- |
| 1 | For an unknown order, return HTTP 404 with only `{"code":"NOT_FOUND"}` in the body. |
| 2 | For an unknown order, return HTTP 404 with only `{"code":"ORDER_NOT_FOUND"}` in the body. Never return customer details. |

When you add a policy, the [retrieval system](https://developers.redhat.com/articles/2026/01/29/deploy-enterprise-rag-chatbot-red-hat-openshift-ai) indexes its passages for search. The vector store can match your question about a missing order to a passage about an “unknown order”.

1. Have the data owner add only revision 1 to the test collection.
2. As a developer on the order team, start a chat. Ask the assistant this question.

> What should the service return when an order does not exist? Cite the applicable standard.

Open the citation. Compare the revision number and error code with the table.

**What you should see** — The answer should specify HTTP 404 and `NOT_FOUND`. The citation should open revision 1 of “Missing orders”.

## Step 2 — Which policy did the model use?

The search index determines which revision the assistant can find. You can update the policy without retraining the model.

1. Have the data owner replace revision 1 with revision 2. Wait for the update to finish.
2. As the same developer, start a new chat. Repeat the [question from step 1](#step-1--find-the-original-rule).
3. Open the citation. Which revision does it identify? Compare the response body with the cited passage.

**What you should see** — The answer should still specify HTTP 404. It should now use `ORDER_NOT_FOUND`, omit customer details and cite revision 2. Checking the status code alone would miss the change.

## Step 3 — Can a colleague see the same rule?

The retrieval service should check your colleague’s permissions before it sends any passage to the model. What can the assistant answer without the order team’s policy?

Switch to the account outside the order team. Start a new chat and ask the same question.

**What you should see** — Your colleague should be able to ask the model a question without seeing the restricted passage, its title or a citation to it.

If the answer has no citation, does that prove the assistant never retrieved the policy? An authorized operator would need to inspect which passages reached the model.

## What you've learned

For the order service, both revisions point to HTTP 404. Only the current revision gives you the right response body. Follow the citation to that revision before you change the code.

Permission to ask a model a question and permission to read the source are separate decisions. The retrieval system must enforce the second one before it sends a passage to the model.

After a live exercise, restore the test collection and permissions. Keep only sanitized evidence.

## Explore further

- [Enterprise Data](../../gitops/solutions/ai-data/README.md) describes the planned solution.
- Red Hat Developer’s [enterprise RAG chatbot](https://developers.redhat.com/articles/2026/01/29/deploy-enterprise-rag-chatbot-red-hat-openshift-ai) draws on separate documents for each department. Its deployment method and external tools are outside this walkthrough.
- The Red Hat Blog explains [how a convincing answer can come from an outdated source](https://www.redhat.com/en/blog/planning-design-your-production-grade-rag-system). Steps 2 and 3 explore document updates and access rights.

## Next demo

Who can act on the policy you found? Explore the planned [Enterprise Agents](../enterprise-agents/README.md) walkthrough.
