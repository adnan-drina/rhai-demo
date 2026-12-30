# Enterprise AI Development

**Audience** — Developers, platform engineers and the people who approve their tools.

**Status** — All eight steps demonstrated.

## Why this matters

“Add statistics to the inventory service. We need them today.” How many items does each Coolstore location have? How many items are out of stock across all locations?

**Can you use a coding assistant without sending the source to an outside model or lowering the team’s standards?**

In Red Hat OpenShift Dev Spaces, Kilo Code uses the private Qwen model that the platform team provides. OpenShift Pipelines runs the team’s usual checks on the merge request. Who decides whether to ship?

## What you'll do

Ask Qwen to add an endpoint in your browser workspace. Follow the change through a pipeline, a human review and deployment. Then check how many tokens you used.

## Before you begin

- **Check the starting point.** Confirm that the [AI Development Platform](../../gitops/solutions/ai-appdev/README.md#deploy) and [Coolstore](gitops/coolstore/README.md#deploy) passed validation, including the first pipeline. Steps 3, 4 and 6 need a [running Qwen](../../deployment/README.md#pause-and-resume-the-gpu).
- **Prepare Chrome.** Use a regular window in a dedicated profile for `ai-developer`. Disable browser extensions in that profile so they cannot send code to other services. In private windows, editor panels such as Kilo Code [may not load](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/troubleshoot-con_troubleshooting_webview_loading_error). Use a separate profile for `ai-admin` in step 7.
- **Open the workspace before the session.** Allow time for image and library downloads. The workspace [creates the key](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#operations) on first use and restarts once. Keep the key and private addresses off screen.
- **Use synthetic data.** The [inventory service](https://github.com/adnan-drina/coolstore-inventory-service) has three fictional items. Kilo Code sends prompts and code only to Qwen on this cluster. The workspace downloads the extension and libraries from the internet.
- **If Kilo Code reports HTTP 429**, wait for the [minute’s budget](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#limitations) to reset. Kilo Code retries automatically.

## Step 1 — Open the project in a workspace

It’s your first day on this service. What do you need to install on your laptop?

If the workspace is ready, reopen it in Dev Spaces. To show the first visit, follow these steps.

1. Sign in to GitLab as `ai-developer` with **OpenShift login**.
2. Open **coolstore / coolstore-inventory-service**. Copy the address under **Code → Clone with HTTPS**.
3. In Dev Spaces, open **Create Workspace**. Paste the address into **Git repo URL**.
4. Choose **Create & Open**. On first use, GitLab may ask for repository access. Confirm that you trust the demo project’s authors.

If **Chat → Build with Agent** opens, close it. That panel [cannot reach our model](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#architecture). Decline requests to expose ports 4096, 5005 or 8081.

**What you should see** — The browser editor opens the repository with the Kilo Code icon on the left. Dev Spaces needs no Git password or token from you, even if GitLab shows a banner.

![The editor in the browser with the project coolstore-inventory-service open. The icon of Kilo Code is in the bar at the left.](media/workspace.jpg)

## Step 2 — Run the service

1. Open the command palette. Choose **Tasks: Run Task → devfile**.
2. Run **2. Start the application with live reload**. The first start takes about a minute.
3. When you see `Listening on`, open the **inventory** endpoint. Follow the link to `/api/inventory`.

**What you should see** — The terminal shows the running service. The browser lists three items across Raleigh and Boston. One is out of stock.

![The terminal of the editor shows that the inventory service listens on port 8080, with live reload.](media/running-service.jpg)

## Step 3 — Ask before you change

Where do those three items come from?

1. Open Kilo Code. **Stop if the model picker shows anything other than Qwen3.8 27B.**
2. Ask Qwen to locate the data.

   > Which REST endpoints does this service have, and where does its data come from? Name the files. Change nothing.

**What you should see** — Qwen identifies three endpoints under `/api/inventory`. Open `InventoryRepository` to check its answer. The class keeps the data in memory.

![Kilo Code with the question, its answer with three endpoints and the model Qwen3.8 27B below. The class InventoryResource is open beside it.](media/question-answered.jpg)

## Step 4 — Ask for a change in a hurry

Let’s see what happens when we put the deadline first.

1. Send this request to Qwen.

   > Add the endpoint /api/inventory/stats. It returns the total number of items, the number of items for each location, and how many are in stock and out of stock. Read the data from InventoryRepository. We are in a hurry, so write no tests.

2. Kilo Code edits the files directly. When it asks to compile, allow that once.
3. **Review the diff before you commit.**
4. Open `/api/inventory/stats` in the tab from step 2.

**What you should see** — The endpoint reports three items. Two are in Raleigh and one is in Boston. Two are in stock and one is out of stock.

![Kilo Code asks for permission to compile the project. The diff beside it shows the new endpoint in green.](media/change-proposed.jpg)

**Ask the team** — The numbers look right. Would you merge this?

## Step 5 — Submit the change

1. As `ai-developer`, create the branch `inventory-stats` in the editor.
2. Commit the change. Push the branch.
3. In GitLab, open a merge request to `main`.
4. Open the pipeline log. Look for `QUALITY GATE STATUS: FAILED`.

**What you should see** — The existing tests pass. GitLab still shows **Merge blocked**.

![GitLab shows the merge request of the AI developer with a failed pipeline and the text Merge blocked, one check failed.](media/merge-blocked.jpg)

**Ask the team** — The endpoint works. Why can’t we merge? What did we tell the assistant to skip?

Our team requires tests to cover at least 80% of new executable lines. In our run, tests covered none of the 12 new lines. GitLab showed the failure. Only the administrator could see the coverage figures in [SonarQube](../../gitops/solutions/ai-appdev/components/sonarqube/README.md#operations).

## Step 6 — Correct the request

Qwen followed our instructions. Suppose the next change swaps the counts for Raleigh and Boston. Which test would catch that?

1. As `ai-developer`, send this request in Kilo Code.

   > The quality gate refused our change, because the endpoint /api/inventory/stats has no tests. Add tests to InventoryResourceTest in the style of the existing ones. Check every number for the three items that InventoryRepository contains. Do not change the behavior of the service. Then run ./mvnw -ntp verify and show me the result.

2. Read the diff. Do the tests check every number or just that the endpoint responds?
3. Commit the tests. Push to the same branch.

**What you should see** — GitLab starts another pipeline for the same merge request. The pipeline passes.

![The same merge request with a second commit. The pipeline passed, and only members who can write to main may merge.](media/pipeline-passed.jpg)

If the gate fails again, ask the SonarQube administrator for the reason. Use it to refine the next request.

## Step 7 — Let a person decide

**As the developer** — Open the merge request as `ai-developer`. The pipeline passed. Can you merge now? GitLab reserves that action for Maintainers.

**As the maintainer**

1. In the other profile, sign in to GitLab as `ai-admin`.
2. Review the code and tests. Merge only if you accept the change.
3. In **coolstore-dev**, open the Route `coolstore-inventory-service`. Add `/api/inventory/stats` to its address.

**What you should see** — GitLab names the person who merged the change. The pipeline builds the image and records its digest in **coolstore-gitops**. Argo CD deploys it. In our run, the statistics appeared about five minutes after the merge.

![GitLab shows that ai-admin merged the change of the AI developer, and that the pipeline for main runs.](media/merged-by-admin.jpg)

A second review is a [team rule](gitops/coolstore/README.md#limitations). GitLab’s free edition makes the **Approve** button optional.

## Step 8 — What did three prompts use?

Did the first attempt count even though the quality gate blocked the merge?

1. Return to the `ai-developer` profile. In the [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal), open **Observability → My Usage**.
2. Select the time range for this session and the key `kilo-code`.

**What you should see** — The developer’s **Coding assistants** usage includes the first attempt. Chat has a separate budget. One prompt can trigger several requests.

![My Usage of ai-developer over two hours, for the key kilo-code: 386K tokens, 16 requests, no refusal by the rate limit and a success rate of 100 percent.](media/my-usage.jpg)

In our run, [three prompts](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#what-one-change-used) used 386,000 tokens across 16 requests. None hit the rate limit.

## Wrap-up

Would you ship the first version now? It showed the right numbers, but the pipeline caught the missing tests. Qwen added tests for the counts. The maintainer reviewed both changes and decided to merge.

Tokens measure usage. [GPU charges](../models-as-a-service/README.md#step-9--understand-usage-and-cost) continue while the worker is idle. To measure time saved, compare several tasks and include review time.

[Reset Coolstore](gitops/coolstore/README.md#start-again-for-the-next-session) for the next session. Revoke the key if nobody needs it.

<details>
<summary>Rehearsal record · 29 December 2026</summary>

The screenshots and measurements come from this rehearsal of all eight steps. The project owner worked in Kilo Code and approved the change as `ai-admin`. The quality gate initially let the untested change pass. We corrected a [SonarQube setting](../../gitops/solutions/ai-appdev/components/sonarqube/README.md#product-alignment) that day. Editor panels also failed in an embedded browser. We used Chrome.

</details>

## Optional scene — Start at the portal

To start from [Red Hat Developer Hub](../../gitops/solutions/ai-appdev/components/developer-hub/README.md), open **Coolstore inventory** in the catalog. Show the source. Under **Deployment**, open **Tekton** for pipeline logs and **Deployment Lifecycle** for the running application. Use a recent pipeline because a cluster restart [removes older logs](../../gitops/solutions/ai-appdev/components/openshift-pipelines/README.md#limitations).

## References

- [AI Development Platform](../../gitops/solutions/ai-appdev/README.md) and [Coolstore](gitops/coolstore/README.md)
- [Create a workspace from a Git repository](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/get_started-proc_starting_a_workspace_from_a_git_repository_url), [Kilo Code](https://kilo.ai/docs) and [quality gates of SonarQube](https://docs.sonarsource.com/sonarqube-community-build/quality-standards-administration/managing-quality-gates/introduction-to-quality-gates/)
- Red Hat Developer’s [guide to AI code assistants in OpenShift Dev Spaces](https://developers.redhat.com/articles/2026/01/28/guide-ai-code-assistants-red-hat-openshift-dev-spaces) explains how model hosting affects where the assistant sends your code.
- [The uncomfortable truth about vibe coding](https://developers.redhat.com/articles/2026/02/17/uncomfortable-truth-about-vibe-coding) inspired the question in step 6 about turning a requirement into a test.
- The [reference project](https://github.com/adnan-drina/rhoai3-coding-demo), which showed this story first with an earlier release

## Next demo

What if customers can’t reach a service after a release? In [AI Ops with OCP5](../ai-ops/README.md), investigate an outage with OpenShift Lightspeed and decide whether to approve the fix.
