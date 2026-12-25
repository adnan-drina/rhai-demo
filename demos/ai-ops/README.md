# AI Ops with OCP5

**Planned walkthrough for cluster operators, platform owners and security teams.** Show how an assistant can shorten an investigation while a person decides what changes. Nothing here is deployed or validated yet.

The [OpenShift 5 First Look lab](https://github.com/rhpds/ocp5-first-look-lab) by Red Hat Demo Platform inspires this walkthrough. It provisions its own versions, gateway and supporting services. Treat it as a source of ideas. Design our exercises for this project’s Platform, approved models and selected releases.

## Outline

| Scene | What to show | Question for the audience | Planned capability |
| --- | --- | --- | --- |
| Ask | An operator asks Lightspeed about a synthetic failing workload. A user without access is denied. | Who can ask, and which model answered? | OpenShift Lightspeed |
| Investigate | An assistant relates an alert to metrics, logs and resource state. | Can the operator check the reasoning against the evidence? | Agentic troubleshooting |
| Limit the tools | A read succeeds through scoped cluster tools. A write is refused. | What can the assistant reach on the operator’s behalf? | OpenShift MCP Server |
| Govern access | Two test identities see different tools, and each call is attributed. | Can we withdraw one tool without disrupting the rest? | MCP Gateway and governed tool access |
| Decide | A person reviews the proposed fix, then approves or rejects it. The result is verified. | Who authorized the change, and how do we undo it? | Human-approved operational remediation |

Every scene needs an architecture review and a check of the Red Hat documentation for the selected release. Some may stay out if the capability is still a preview. See the [status of the solution](../../gitops/solutions/ai-ops/README.md#planned-capabilities).

**Data flow.** Route model calls through MaaS to an approved on-cluster model. Use a disposable namespace with synthetic faults, test identities and synthetic prompts. Lightspeed can send chats to Red Hat while cluster telemetry is on, so review that path before presenting.

This demo stands alone. It needs the solution [AI Ops](../../gitops/solutions/ai-ops/README.md) and none of the other demos.
