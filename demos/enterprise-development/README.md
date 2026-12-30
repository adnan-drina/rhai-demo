# Enterprise AI Development

**Audience** — Developers, platform engineers and the people who approve their tools.

**Status, 2026-12-30** — Demonstrated once, on 2026-12-29, all eight steps. That environment [no longer exists](../../gitops/solutions/ai-appdev/README.md), and the pictures and numbers come from it. In step 5 the quality gate first let the untested change pass. A [setting of SonarQube](../../gitops/solutions/ai-appdev/components/sonarqube/README.md#product-alignment) corrected that the same day. The project owner worked in Kilo Code and approved the change as `ai-admin`.

## Why this matters

“Add statistics to the inventory service, we need them today.” An assistant writes that in a minute. Is the code good enough to run, who decides that, and what did it cost to get there?

## What you'll do

Open a ready workspace in the browser, let a private model add an endpoint from a hurried request, and see the team’s own checks refuse it. Then correct the request, let a person approve the change and look at the tokens it used.

## Before you begin

| Steps | Starting state |
| --- | --- |
| 1–4, 8 | Stage `20-coding` of the [AI Development Platform](../../gitops/solutions/ai-appdev/README.md#stages) and stage `10-project` of [Coolstore](gitops/coolstore/README.md#deploy) pass their validation, and Qwen [runs](../../deployment/README.md#pause-and-resume-the-gpu) |
| 5–7 | Also `30-delivery` of the solution and `20-delivery` of Coolstore, with a successful first pipeline |

- **Identities** — `ai-developer` in every step. In step 7 also `ai-admin`, in a second browser profile.
- **Browser** — Use a regular window in a browser profile made for the demo, not **Incognito** or **Private**. There, panels of the editor such as Kilo Code [may not load](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/troubleshoot-con_troubleshooting_webview_loading_error). They also failed in the browser that is built into the Claude app, so use Chrome itself. Turn off browser extensions in this profile. A writing assistant, for example, can read what you type into Kilo Code and send it to its own service.
- **Key** — The first start of the workspace [creates it](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#operations) and restarts the workspace once.
- **First start** — Start the workspace once before the audience arrives, because a new machine downloads large images and the tests download their libraries.
- **Data** — The [inventory service](https://github.com/adnan-drina/coolstore-inventory-service) and its three items are synthetic. Kilo Code sends the prompts and the code only to Qwen on this cluster. The workspace downloads the extension and the libraries from the internet.
- **Budget** — If Kilo Code reports status 429, its [budget](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#limitations) for this minute is used up. It tries again by itself, so wait.

## Step 1 — Open the project in a workspace

You are a developer and have never worked on this service.

1. Sign in to GitLab with **OpenShift login** as `ai-developer` and open the project **coolstore / coolstore-inventory-service**. Copy the address under **Code → Clone with HTTPS**.
2. Open Dev Spaces. On **Create Workspace**, paste the address into **Git repo URL** and choose **Create & Open**. The workspace opens in a new tab. Confirm that you trust the authors. The first time, GitLab also asks whether Dev Spaces may use your repositories.

**What you should see** — An editor in the browser with the project open and the icon of Kilo Code at the side. Nobody installed anything on a laptop, and the browser never asked for a Git password. GitLab may show a banner that asks for a password or token. Dev Spaces makes both unnecessary.

If a panel **Chat** with **Build with Agent** opens on the right, close it. It belongs to the editor and is [not connected to our model](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#architecture). If the editor asks to make port 4096, 5005 or 8081 reachable, answer **no**.

![The editor in the browser with the project coolstore-inventory-service open. The icon of Kilo Code is in the bar at the left.](media/workspace.jpg)

## Step 2 — Run the service

1. Open the command palette, choose **Tasks: Run Task → devfile** and run **2. Start the application with live reload**. The first start takes about a minute.
2. When the terminal shows `Listening on`, open the endpoint **inventory** and follow the link to `/api/inventory`.

**What you should see** — Three items in Raleigh and Boston, one of them out of stock. This is the service that you change next, and it reloads by itself.

![The terminal of the editor shows that the inventory service listens on port 8080, with live reload.](media/running-service.jpg)

## Step 3 — Ask before you change

1. Open Kilo Code and look at the model picker.
2. Ask:

   > Which REST endpoints does this service have, and where does its data come from? Name the files. Change nothing.

**What you should see** — Only **Qwen3.8 27B** is on offer. The answer names three endpoints below `/api/inventory` and the class `InventoryRepository`, which keeps the data in memory. Compare it with the code. Stop if the picker shows any other model.

![Kilo Code with the question, its answer with three endpoints and the model Qwen3.8 27B below. The class InventoryResource is open beside it.](media/question-answered.jpg)

## Step 4 — Ask for a change in a hurry

This request is weak on purpose. It says what the code should do and nothing about how anybody will know that it works.

1. Ask:

   > Add the endpoint /api/inventory/stats. It returns the total number of items, the number of items for each location, and how many are in stock and out of stock. Read the data from InventoryRepository. We are in a hurry, so write no tests.

2. Kilo Code writes the files without asking, and asks before it compiles. Allow that once.
3. **Read the diff before you commit it.** That is your first review.
4. Open `/api/inventory/stats` in the tab of step 2.

**What you should see** — Three items, two in Raleigh and one in Boston, two in stock and one out of stock. It works, and it looks finished.

**Ask the team** — Would you merge this?

![Kilo Code asks for permission to compile the project. The diff beside it shows the new endpoint in green.](media/change-proposed.jpg)

## Step 5 — Submit the change

1. Create the branch `inventory-stats` in the editor, commit the change and push it.
2. In GitLab, create a merge request to `main`.
3. Open the pipeline of the merge request and its log.

**What you should see** — The existing tests pass, and the pipeline still fails. The log says `QUALITY GATE STATUS: FAILED` and nothing about the reason. GitLab blocks the merge. Nobody had to notice the gap, and the assistant could not skip the check.

**Explain the reason yourself** — The team’s rule covers new code only: tests must run at least 80% of the new lines that a test can reach. This change adds 12 such lines and no test, so it reaches 0%. The old code does not count. Only [SonarQube](../../gitops/solutions/ai-appdev/components/sonarqube/README.md#operations) shows these numbers, and developers have no sign-in there.

![GitLab shows the merge request of the AI developer with a failed pipeline and the text Merge blocked, one check failed.](media/merge-blocked.jpg)

## Step 6 — Correct the request

The model did what it was asked to do. Now ask for what the team needs.

1. Ask:

   > The quality gate refused our change, because the endpoint /api/inventory/stats has no tests. Add tests to InventoryResourceTest in the style of the existing ones. Check every number for the three items that InventoryRepository contains. Do not change the behavior of the service. Then run ./mvnw -ntp verify and show me the result.

2. Read the diff. Do the tests check the numbers, or only that there is an answer?
3. Commit and push to the same branch.

**What you should see** — The merge request starts a new pipeline by itself, and this one succeeds. If the gate refuses again, look up the reason in SonarQube and put it into the next request. That is the normal way of working.

![The same merge request with a second commit. The pipeline passed, and only members who can write to main may merge.](media/pipeline-passed.jpg)

## Step 7 — Let a person decide

1. As `ai-developer`, open the merge request. You cannot merge it, because GitLab reserves that for Maintainers.
2. In the other session, sign in to GitLab as `ai-admin`, read the change and merge it.
3. Open the address of the Route `coolstore-inventory-service` in the project **coolstore-dev** and add `/api/inventory/stats`.

**What you should see** — After the merge, a pipeline builds the image and writes its digest into the project **coolstore-gitops**. Argo CD deploys it, and the public address shows the statistics about five minutes after the merge. The way from the request to the running service is in Git, with the name of the person who merged it. GitLab’s own **Approve** button is optional in the free edition, so the second pair of eyes is a [rule of the team](gitops/coolstore/README.md#limitations).

![GitLab shows that ai-admin merged the change of the AI developer, and that the pipeline for main runs.](media/merged-by-admin.jpg)

## Step 8 — See what the change used

As `ai-developer`, open the [MaaS Portal](../../gitops/platform/components/openshift-ai/README.md#maas-portal) and **Observability → My Usage**. Choose the period of this session and the key `kilo-code`.

**What you should see** — The tokens and model requests of all your prompts, including the change that the quality gate refused. One prompt leads to several requests. They count for this developer and for **Coding assistants**, apart from the budget for chat.

On 2026-12-29 three prompts took 386,000 tokens in 16 model requests, and the rate limit refused none. The [guide of Kilo Code](../../gitops/solutions/ai-appdev/components/kilo-code/README.md#what-one-change-used) has the numbers of each prompt.

![My Usage of ai-developer over two hours, for the key kilo-code: 386K tokens, 16 requests, no refusal by the rate limit and a success rate of 100 percent.](media/my-usage.jpg)

## Wrap-up

Return to the question. The code was good enough after a second request, the check was the same for a person and an assistant, and a person decided. The tokens show the use. They are no price: the GPU also costs money while nobody asks, as the [showback of the Platform](../models-as-a-service/README.md#step-9--understand-usage-and-cost) explains.

One successful change does not prove that an assistant makes a team faster. That needs several comparable tasks and the time of the people who review them.

For the next session, [take Coolstore back to its start](gitops/coolstore/README.md#start-again-for-the-next-session). Revoke the key if nobody needs it.

## Optional scene — Start at the portal

With stage `40-portal` of the solution and `30-portal` of Coolstore, begin in [Red Hat Developer Hub](../../gitops/solutions/ai-appdev/components/developer-hub/README.md) instead of GitLab. **Coolstore inventory** in the catalog shows the source, and its menu **Deployment** shows the pipelines with their logs under **Tekton** and what runs under **Deployment Lifecycle**. Show the logs of a pipeline from the same session, because a restart of the cluster [removes older ones](../../gitops/solutions/ai-appdev/components/openshift-pipelines/README.md#limitations).

## References

- [AI Development Platform](../../gitops/solutions/ai-appdev/README.md) and [Coolstore](gitops/coolstore/README.md)
- [Create a workspace from a Git repository](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/get_started-proc_starting_a_workspace_from_a_git_repository_url), [Kilo Code](https://kilo.ai/docs) and [quality gates of SonarQube](https://docs.sonarsource.com/sonarqube-community-build/quality-standards-administration/managing-quality-gates/introduction-to-quality-gates/)
- The [reference project](https://github.com/adnan-drina/rhoai3-coding-demo), which showed this story first with an earlier release

## Next demo

Return to [Models-as-a-Service](../models-as-a-service/README.md) to see how the model and its budgets are approved, or choose another [walkthrough](../README.md).
