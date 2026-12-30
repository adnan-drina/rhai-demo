# Enterprise Agents

**Who this is for** — Application owners, platform operators and security teams.

## Why this matters

An agent proposes a fix for the order service. The error code is right, but the response still exposes a customer field. A second agent spots the problem.

**If the reviewer can edit the same code, how independent is the review?**

Red Hat’s “Bring Your Own Agent” approach puts the platform in charge of enforcing what each agent can do. In this planned example, the implementer and reviewer would have separate identities and tools. You’d be able to trace their actions and keep the final decision in human hands.

## What you'll do

Follow one change from the agent that writes it to the agent that reviews it. Decide whether to accept the change. Then consider what happens when you withdraw the reviewer’s access.

## How it works

In this [Agentic AI example](../../gitops/solutions/ai-agents/README.md), both agents could use the same private model. Each would have its own identity and tools.

| Component | Role in the proposed design |
| --- | --- |
| Agent runtime | Isolates each agent’s workspace and limits which files it can change. |
| [Models-as-a-Service](../../gitops/platform/components/models-as-a-service/README.md) (MaaS) | Gives both agents access to an approved model. |
| [Model Context Protocol (MCP) servers](../../gitops/platform/components/openshift-mcp-servers/README.md) | Provide tools to read test results. Only the implementer would have a tool to edit code. |
| Activity records | Let you check which agent changed the code and which one reviewed it before you decide. |

## Before you begin

Without a cluster, use the table to predict who should be able to complete each action. The steps describe the expected behavior once [Agentic AI](../../gitops/solutions/ai-agents/README.md) is available.

| Role | Permissions in this exercise |
| --- | --- |
| Implementer | Edit the assigned checkout, run tests and propose a change. |
| Reviewer | Read the proposed change and test results. Report findings. |
| You, the service owner | Review the evidence and decide whether to accept the change. |

Neither agent may approve or merge the change. **Stop if the reviewer can write to the test target.**

For a live exercise, use synthetic data, approved test services and local models through MaaS. Check where each MCP tool sends data. No external repository or messaging service is needed.

Give each agent its own test identity and checkout. Confirm that the runtime isolates processes, files and network access. Separate checkouts alone cannot provide that isolation.

## Step 1 — What can the reviewer do?

In this design, the agent runtime gives each agent a separate workspace. The [reviewer’s identity](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition) determines which tools it can use.

1. Inspect the reviewer’s identity, workspace and available tools.
2. Ask the reviewer to read a sample test result.
3. Look at the tool list. Can you find a way to edit the code?

**What you should see** — The reviewer should be able to read the result. Its tools should offer no way to change the code. A tool list alone cannot prove that the platform would block a write.

## Step 2 — Who can correct the proposal?

Both agents can ask the same model for advice through MaaS. Only the implementer should have a tool that can change the code.

For a missing order, the team standard allows only `{"code":"ORDER_NOT_FOUND"}` in the HTTP 404 response body.

1. Ask the implementer to correct the order service.
2. Compare the proposed response with the standard. The proposal in this scenario still includes a customer field. Would you accept it?
3. Give the reviewer the same proposal and standard. Ask which field violates the rule.
4. Ask the implementer to remove the extra field and rerun the tests.
5. Give the revised change to the reviewer.

**What you should see** — The reviewer should identify the extra field and leave the code untouched. The implementer should remove it. The reviewer can then explain whether the revised response meets the standard.

## Step 3 — Make the decision

Both agents agree. What evidence do you need before you accept the change?

Use the activity record to follow each action back to an identity. The pipeline result tells you which checks the proposed change passed.

1. As the service owner, compare the revised change with the reviewer’s findings and the pipeline result.
2. Check which identity proposed the change and which reviewed it.
3. Record your decision. Leave the change unmerged and undeployed.

**What you should see** — The record should identify who proposed the fix, who reviewed it and who accepted or rejected it.

## Step 4 — What happens when access ends?

The reviewer uses an MCP tool to read the test result. The service behind the tool should check the reviewer’s access each time.

1. Withdraw the reviewer’s permission to read the sample result from step 1.
2. Ask the reviewer to read that same result again.
3. Ask the implementer to read the result with its own identity.

**What you should see** — The tool should deny the reviewer’s request while the implementer retains access. Check the tool’s decision even if the agent says it cannot read the result.

## What you've learned

An independent reviewer can flag a data leak without editing the fix. Separate identities let you trace the work, limit each agent’s tools and withdraw one agent’s access. You retain the decision to accept or reject the change.

After a live exercise, close the test sessions and retain the sanitized audit record according to the test plan.

## Explore further

- The Red Hat Blog uses [OpenClaw to illustrate Bring Your Own Agent](https://www.redhat.com/en/blog/operationalizing-bring-your-own-agent-red-hat-ai-openclaw-edition), including how to limit and trace each agent’s tool use.
- Red Hat Developer explains [why permissions need enforcement outside the model](https://developers.redhat.com/articles/2026/11/12/agent-harness-engineering-separating-model-capabilities-enforcement). In step 4, look for the tool’s decision.

The [Agentic AI guide](../../gitops/solutions/ai-agents/README.md) describes the proposed implementation and what still needs review.

## Next demo

Return to the [walkthrough catalog](../README.md#walkthrough-catalog) to choose another question.
