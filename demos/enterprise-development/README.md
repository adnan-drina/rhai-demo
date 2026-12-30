# Enterprise AI Development

**Who this is for** — Developers, platform engineers and the people who approve their tools.

## Why this matters

“We need the inventory numbers today.” Your team needs to count the items at each Coolstore location and find out how many are out of stock.

**Can you use a coding assistant without sending source code to an external model or skipping the team’s checks?**

A new endpoint can return the right numbers and still fail your team’s checks. The maintainer needs to see both the code and the test results.

## What you'll do

Ask Qwen to add an endpoint in your browser workspace. Follow the change through a pipeline, a human review and deployment. Then check how many tokens you used.

## How it works

Follow the code from your browser to the running Coolstore service.

| Component | What it does for you |
| --- | --- |
| [Red Hat OpenShift Dev Spaces](../../gitops/solutions/ai-appdev/components/openshift-dev-spaces/README.md) and [Kilo Code](../../gitops/solutions/ai-appdev/components/kilo-code/README.md) | Dev Spaces opens your workspace. Kilo Code sends your request and relevant code to private Qwen through Models-as-a-Service (MaaS). |
| [GitLab](../../gitops/solutions/ai-appdev/components/gitlab/README.md) | You submit a merge request. A maintainer reviews the change and decides whether to merge it. |
| [OpenShift Pipelines](../../gitops/solutions/ai-appdev/components/openshift-pipelines/README.md) and [SonarQube](../../gitops/solutions/ai-appdev/components/sonarqube/README.md) | The pipeline runs tests and checks code quality with SonarQube. GitLab shows whether the checks passed. |
| [OpenShift GitOps](gitops/coolstore/README.md) | After the merge, the pipeline records the new image in Git. Argo CD deploys that image. |

## Before you begin

- **Reading along?** Follow the screenshots to see which change GitLab blocked and why. You don’t need a cluster.
- **Trying it yourself?** Use the [AI Development Platform](../../gitops/solutions/ai-appdev/README.md#deploy) with [Coolstore](gitops/coolstore/README.md#deploy) and a successful first pipeline. Steps 3, 4 and 6 need [Qwen running](../../deployment/README.md#pause-and-resume-the-gpu).
- Sign in as `ai-developer` in a dedicated Chrome profile with browser extensions disabled. Use a regular window because Kilo Code [may not load in private browsing](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/troubleshoot-con_troubleshooting_webview_loading_error). Use a separate profile for `ai-admin` in step 7.
- Use only the [sample inventory](https://github.com/adnan-drina/coolstore-inventory-service) and prompts below. Kilo Code sends code and prompts to Qwen on this cluster. The workspace downloads the extension and libraries from the internet. Keep keys and private addresses confidential.

## Step 1 — Open the project in a workspace

It’s your first day on the inventory team. Can you run the service without installing its tools on your laptop?

[OpenShift Dev Spaces](https://developers.redhat.com/articles/2026/01/28/guide-ai-code-assistants-red-hat-openshift-dev-spaces) reads a file called a *devfile* from the GitLab repository. It uses that file to set up your editor and tools on the cluster.

Reopen your Coolstore workspace if you have one. Otherwise, start from GitLab.

1. Sign in to GitLab as `ai-developer` with **OpenShift login**.
2. Open **coolstore / coolstore-inventory-service**. Copy the address under **Code → Clone with HTTPS**.
3. In Dev Spaces, open **Create Workspace**. Paste the address into **Git repo URL**.
4. Choose **Create & Open**. If GitLab asks for repository access, check that this is the demo project. Confirm that you trust its authors.

On first use, the workspace downloads the tools, [creates your personal model key](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#operations) and restarts once.

If **Chat → Build with Agent** opens, close it. That panel [cannot reach Qwen](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#architecture). Decline requests to expose ports 4096, 5005 or 8081.

**What you should see** — Your repository opens in the browser editor. Look for the Kilo Code icon on the left. You don’t need to enter a Git password or token, even if GitLab displays a banner.

![The editor in the browser with the project coolstore-inventory-service open. The icon of Kilo Code is in the bar at the left.](media/workspace.jpg)

**Using [Red Hat Developer Hub](../../gitops/solutions/ai-appdev/components/developer-hub/README.md)?** Open **Coolstore inventory** in the catalog to find the source. Under **Deployment**, **Tekton** lists [recent pipeline logs](../../gitops/solutions/ai-appdev/components/openshift-pipelines/README.md#limitations) and **Deployment Lifecycle** shows the running application.

## Step 2 — Run the service

Before asking Qwen to change anything, check the inventory yourself.

1. Open the command palette. Choose **Tasks: Run Task → devfile**.
2. Run **2. Start the application with live reload**. The first start takes about a minute.
3. When you see `Listening on`, open the **inventory** endpoint. Follow the link to `/api/inventory`.

**What you should see** — The terminal shows the running service. The browser lists three items across Raleigh and Boston. One is out of stock.

![The terminal of the editor shows that the inventory service listens on port 8080, with live reload.](media/running-service.jpg)

## Step 3 — Ask before you change

Where do those three items come from? Kilo Code can read files in your workspace and ask Qwen to explain them. Check the answer against the source.

1. Open Kilo Code. **If the model picker shows anything other than Qwen3.8 27B, stop before sending a prompt.**
2. Ask Qwen to locate the data.

   > Which REST endpoints does this service have, and where does its data come from? Name the files. Change nothing.

**What you should see** — Qwen identifies three endpoints under `/api/inventory`. Open `InventoryRepository` to check its answer. The class keeps the data in memory.

![Kilo Code with the question, its answer with three endpoints and the model Qwen3.8 27B below. The class InventoryResource is open beside it.](media/question-answered.jpg)

If Kilo Code reports HTTP 429, wait for the [minute’s budget](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#limitations) to reset. Kilo Code retries automatically.

## Step 4 — Ask for a change in a hurry

The deadline is close. What would happen if you asked Qwen to skip tests?

1. Send this request to Qwen.

   > Add the endpoint /api/inventory/stats. It returns the total number of items, the number of items for each location, and how many are in stock and out of stock. Read the data from InventoryRepository. We are in a hurry, so write no tests.

2. Kilo Code edits files directly. If it asks to compile, check the command and allow that compile once.
3. Review the diff. Did Qwen change only what you asked for?
4. Open `/api/inventory/stats` in the tab from step 2.

**What you should see** — The endpoint reports three items. Two are in Raleigh and one is in Boston. Two are in stock and one is out of stock.

![Kilo Code asks for permission to compile the project. The diff beside it shows the new endpoint in green.](media/change-proposed.jpg)

The numbers look right. Would you merge this change?

## Step 5 — Submit the change

A GitLab merge request asks a maintainer to review your change. OpenShift Pipelines runs the tests. SonarQube checks how much of the new code those tests cover. Can the tests pass while the merge stays blocked?

1. As `ai-developer`, create the branch `inventory-stats` in the editor.
2. Review the diff again. If it contains only the intended change, commit it and push the branch.
3. In GitLab, open a merge request to `main`.
4. Open the pipeline log. Look for `QUALITY GATE STATUS: FAILED`.

**What you should see** — In the recorded run, the existing tests passed. GitLab still displayed **Merge blocked**. Which part of the request explains that result?

![GitLab shows the merge request of the AI developer with a failed pipeline and the text Merge blocked, one check failed.](media/merge-blocked.jpg)

The team requires tests to cover at least 80% of new executable lines. The first change added 12 lines and covered none. As a developer, you can see the failure in the pipeline log. Only the administrator can inspect the coverage figures in [SonarQube](../../gitops/solutions/ai-appdev/components/sonarqube/README.md#operations).

If your result differs, inspect the generated code and the pipeline log before continuing. A model can produce a different change from the same prompt.

## Step 6 — Correct the request

If a later change swapped the counts for Raleigh and Boston, which test would catch it?

1. As `ai-developer`, send this request in Kilo Code.

   > The quality gate refused our change, because the endpoint /api/inventory/stats has no tests. Add tests to InventoryResourceTest in the style of the existing ones. Check every number for the three items that InventoryRepository contains. Do not change the behavior of the service. Then run ./mvnw -ntp verify and show me the result.

2. Read the diff. Do the tests check every number or just that the endpoint responds?
3. Check that the service behavior is unchanged. Commit the tests and push to the same branch.

**What you should see** — GitLab starts another pipeline for the same merge request. The pipeline passes.

![The same merge request with a second commit. The pipeline passed, and only members who can write to main may merge.](media/pipeline-passed.jpg)

If the gate fails again, ask the SonarQube administrator for the reason. Use it to refine the next request.

## Step 7 — Let a person decide

As `ai-developer`, open the merge request. Can you merge now? The pipeline passed, but only a Maintainer can merge into `main`.

**Switch to the maintainer’s account**

1. In the other profile, sign in to GitLab as `ai-admin`.
2. Review the code and tests. Merge only if the pipeline passes and you accept the change.
3. In the OpenShift console, select **coolstore-dev**. Open the Route `coolstore-inventory-service`.
4. Add `/api/inventory/stats` to its address. Compare the deployed counts with the ones from step 4.

**What you should see** — GitLab names the person who merged the change. The pipeline builds an image and records its identifier in **coolstore-gitops**. Argo CD, part of [OpenShift GitOps](../../deployment/bootstrap/README.md), reads that change and deploys the new image. In the [recorded run](../../gitops/solutions/ai-appdev/README.md#evidence), the statistics appeared about five minutes after the merge.

![GitLab shows that ai-admin merged the change of the AI developer, and that the pipeline for main runs.](media/merged-by-admin.jpg)

A second review is a [team rule](gitops/coolstore/README.md#limitations). GitLab’s free edition makes the **Approve** button optional.

## Step 8 — What did three prompts use?

The MaaS Portal groups usage by API key. Find the key Dev Spaces created for Kilo Code. Did the first attempt count even though the quality gate blocked the merge?

1. Return to the `ai-developer` profile. In the [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal), open **Observability → My Usage**.
2. Select the time range for this session and the key `kilo-code`.

**What you should see** — The developer’s **Coding assistants** usage includes the first attempt. Chat has a separate budget. One prompt can trigger several requests.

![My Usage of ai-developer over two hours, for the key kilo-code: 386K tokens, 16 requests, no refusal by the rate limit and a success rate of 100 percent.](media/my-usage.jpg)

In the [recorded run](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#what-one-change-used), three prompts used 386,000 tokens across 16 requests. None hit the rate limit. Your totals can differ.

## What you've learned

Qwen helped you change Coolstore inside Dev Spaces. In this workspace, the assistant sent the source to the private model. The pipeline caught a gap that a quick browser check missed. The maintainer decided whether to merge.

What would you ask for in the first prompt next time? Specifying the expected counts and tests up front could save a review cycle.

The Portal measures token use. [GPU charges](../models-as-a-service/README.md#step-9--understand-usage-and-cost) continue while the worker is idle. To assess time saved, compare several tasks and include review time.

If you merged the sample change, follow the [Coolstore reset procedure](gitops/coolstore/README.md#start-again-for-the-next-session). If you no longer need your `kilo-code` key, revoke it. Sign out of any accounts you used.

## Explore further

- [AI Development Platform](../../gitops/solutions/ai-appdev/README.md) and [Coolstore](gitops/coolstore/README.md)
- [Create a workspace from a Git repository](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/get_started-proc_starting_a_workspace_from_a_git_repository_url), [Kilo Code](https://kilo.ai/docs) and [quality gates of SonarQube](https://docs.sonarsource.com/sonarqube-community-build/quality-standards-administration/managing-quality-gates/introduction-to-quality-gates/)
- Red Hat Developer’s [guide to AI code assistants in OpenShift Dev Spaces](https://developers.redhat.com/articles/2026/01/28/guide-ai-code-assistants-red-hat-openshift-dev-spaces) explains how model hosting affects where the assistant sends your code.
- [The uncomfortable truth about vibe coding](https://developers.redhat.com/articles/2026/02/17/uncomfortable-truth-about-vibe-coding) explains why it helps to turn requirements into tests.
- The [reference project](https://github.com/adnan-drina/rhoai3-coding-demo), which showed this story first with an earlier release

## Next demo

What would you check first if customers couldn’t reach a service after a release? In [AI Ops with OCP5](../ai-ops/README.md), investigate an outage with OpenShift Lightspeed and decide whether to approve the fix.
