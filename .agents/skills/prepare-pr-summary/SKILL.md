---
name: prepare-pr-summary
metadata:
  author: rhai-demo
  version: 1.0.1
  skill-group: Project
description: >
  Use when preparing a pull request description or summarizing a branch for human review, including risk, verification and recovery.
---

# Prepare a change for human review

Read [CONTRIBUTING.md](../../../CONTRIBUTING.md). Use the actual base branch. Inspect `git log <base>..HEAD --oneline`, `git diff <base>...HEAD` and `git status --short`. Distinguish uncommitted work. If the branch has no commits, describe the proposed changes as a working tree review.

Include these sections in order.

1. **Summary and why.** State the outcome, affected profiles and relevant ADRs. Identify any approval still needed.
2. **Changed files.** Group related changes by owner. Explain how each reaches the cluster, if applicable.
3. **Validation.** Name the [level](../../../CONTRIBUTING.md#validation-levels) and its result on this revision, one line per passing suite. Reuse evidence that still applies and say which revision it covers. Detail failures. Separate static evidence from guarded live checks. Identify pending checks.
4. **Risk.** Call out support changes, compatibility, data retention, model access, RBAC, external traffic, tool access and effects on other profiles where applicable.
5. **Recovery.** Describe the supported recovery procedure and what a Git revert would leave behind.
6. **AI assistance.** Disclose material assistance, tools used and whether a human reviewed the full diff. Mark unknown review status pending. Leave sign-off to the human.
