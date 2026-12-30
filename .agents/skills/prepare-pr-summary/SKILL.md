---
name: prepare-pr-summary
metadata:
  author: rhai-demo
  version: 1.0.2
  skill-group: Project
description: >
  Use when preparing a pull request description or summarizing a branch for human review, including risk, verification and recovery.
---

# Prepare a change for human review

Read [CONTRIBUTING.md](../../../CONTRIBUTING.md). Use the actual base branch. Inspect `git log <base>..HEAD --oneline`, `git diff <base>...HEAD` and `git status --short`. Distinguish uncommitted work. If the branch has no commits, describe the proposed changes as a working tree review.

Include these sections in order.

1. **Summary and why.** State the outcome, affected profiles and relevant ADRs. Name any [reserved decision](../../../docs/README.md#who-decides) still open.
2. **Changed files.** Group related changes by owner. Explain how each reaches the cluster, if applicable.
3. **Validation.** Give the result of the [light checks](../../../CONTRIBUTING.md#validation) and the documentation that the configuration follows. Separate this from evidence of the live environment, and say which revision that covers. Detail failures. Name what still has to be verified live.
4. **Risk.** Call out support changes, compatibility, data retention, model access, RBAC, external traffic, tool access and effects on other profiles where applicable.
5. **Recovery.** Describe the supported recovery procedure and what a Git revert would leave behind.
6. **AI assistance.** Disclose material assistance, tools used and whether a human reviewed the full diff. Mark unknown review status pending. Leave sign-off to the human.
