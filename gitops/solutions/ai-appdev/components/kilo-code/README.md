# Kilo Code

A coding assistant in the editor of every workspace. It explains code, changes files and runs commands, and it offers only the approved private model.

> **Status** — Passed validation on the [second cluster](../../README.md#evidence) on 2026-12-30 at `57f6836`. On the first cluster, a new workspace of `ai-developer` installed version 7.4.8 and created its key by itself. In Chrome, Kilo Code answered a question about the code, added a working endpoint and later its test, all with Qwen.

## Architecture

[Kilo Code](https://kilo.ai/docs) is an open source extension for the editor. Nothing of it runs outside a workspace. Two parts bring it there:

- **This solution provides the shared settings.** They reach every workspace.
- **Each project turns the assistant on.** Its devfile installs the extension and gets the personal key. A project without these two commands has the settings and no assistant.

[instance/](instance/) holds the shared settings, three ConfigMaps that Dev Spaces applies to each workspace.

| ConfigMap | What it does |
| --- | --- |
| [kilo-settings](instance/kilo-settings.yaml) | The only model is Qwen, through Models-as-a-Service. It is mounted at `/etc/kilo`, which Kilo Code reads last, so no project or personal setting replaces it. |
| [service-certificates](instance/service-certificates.yaml) | Lets workspaces trust the certificates of services inside the cluster. OpenShift fills it. |
| [vscode-editor-configurations](instance/editor-settings.yaml) | Selects Qwen in the editor and turns off completion while typing, which would use a model outside the platform. Hides the button of the editor’s own chat, which is not connected to our model. Kilo Code’s own usage reports are off as well. |

- **The address of the model** is that of the MaaS gateway inside the cluster. It is the same on every cluster, so nothing runs at deployment. Keys, limits and usage work as they do on the public address.
- **The key** belongs to each developer, so that usage and limits count for the right person. MaaS gives a key only to the person who asks, and [administrators cannot create one for others](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_admin_api_keys). So no step of the deployment can do it. The devfile lets the workspace ask with the login of its owner, and stores the answer as a Secret in their own project. It asks only after it has confirmed that this Secret does not exist. If it cannot store the key, it revokes it at once, because MaaS shows a key only once.
- **The extension** itself comes with the devfile of a project, as in [Coolstore](../../../../../demos/enterprise-development/repositories/coolstore-inventory-service/devfile.yaml). It downloads one reviewed build and checks it before the editor installs it.

### If more projects need the assistant

Copying the two commands into every devfile is fine for one project. Dev Spaces 3.32 can also provide the extension centrally. We tested none of these ways.

| Way | Result |
| --- | --- |
| An [init container for every workspace](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_configuring_a_recommended_ai_agent_configuration) in the `CheCluster`, with a shared [`DEFAULT_EXTENSIONS`](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_configuring_default_extensions) | The best candidate. It needs neither a devfile nor an image of our own. Red Hat shows the init container for another assistant setup, which is a Technology Preview. |
| An [editor image with the extension](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_configuring_default_extensions) | Documented and supported, but we would have to build and update the editor. |
| [Recommended extensions](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/develop-proc_automating_installation_of_vscode_extensions) in the repository | Still one file for each project, and it fixes neither the version nor a checksum. |
| The [registry of AI providers](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_configuring_ai_providers) | A Technology Preview for tools in the terminal. Developers paste their key by hand. |

The personal key stays a step of the workspace in each case. Dev Spaces mounts a Secret, but no function of it asks MaaS for a key.

## Dependencies

[OpenShift Dev Spaces](../openshift-dev-spaces/README.md). The Platform provides the [approved model](../../../../platform/models/qwen3-8-27b/README.md) and the budget [Coding assistants](../../../../platform/models/model-publication/README.md) for the group `ai-developers`.

## Deploy

[Deploy the stage](../../README.md#deploy) `20-coding`.

## Verify

```bash
./deployment/deploy.sh validate ai-appdev/coding
```

The [validation of the stage](../../../../../deployment/README.md#validate) shows only that the settings are on the cluster. Kilo Code has no Operator and reports nothing, because it runs inside a workspace.

**Accepted** — Open Coolstore in a workspace as `ai-developer`, select the Kilo Code icon and ask which endpoints the service has. **My Usage** in OpenShift AI then counts the request.

## Operations

- **The key** — When a developer opens Coolstore for the first time, the workspace creates the key and restarts once. Nobody copies it. If Kilo Code has no key afterwards, read `/tmp/get-model-key.log` in the workspace.
- **An unused key** — If the workspace stops between the two steps, or the revocation fails too, a key `kilo-code` remains that nobody can use. The same log names a key that could not be revoked, without its value. Its owner can revoke it in the Portal, and it ends after 90 days.
- **Replace a key** — A key ends after 90 days, the default maximum of MaaS. Delete the Secret `coding-model-key` in your own project, restart the workspace and revoke the old key in the Portal.
- **Requests are refused** — Status 429 means that the budget of this minute is used up. One prompt can use most of it, because it leads to several requests. Kilo Code tries again by itself. Start a new task for a new subject, so that it sends less context.
- **Upgrade** — Change the build and its checksum in the devfiles together. Then check the names of the settings against the new release.

## Recovery and removal

The ConfigMaps hold no data of their own, so deploying the stage again restores them. Without the extension in a devfile, a workspace starts without the assistant. Removal needs owner approval.

## Product alignment

**Kilo Code 7.4.8** · Documentation reviewed 2026-12-28

**Target** — Version 7.4.8 from the public registry `open-vsx.org`, approved by the owner on 2026-12-28. It is community software without support from Red Hat.

| Setting | Official section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Settings for everyone | [Synchronize resources](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/configure-proc_configuring_a_user_namespace) | ConfigMaps in `openshift-devspaces` with the label `workspaces-config` | Both appear in the project of `ai-developer`. | Passed on 2026-12-29 |
| Editor | [Apply IDE settings](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_applying_editor_configurations) | The name `vscode-editor-configurations` is fixed | The model picker shows Qwen. | Passed on 2026-12-29 |
| Certificates | [Trust custom certificates](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/configure-proc_importing_untrusted_tls_certificates) and [CA of services](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/secure-customize_certificates_add_service_serving_configmap) | The label `ca-bundle` and the annotation `inject-cabundle`. | Kilo Code reaches the model without a certificate warning. | Passed on 2026-12-29 |
| Extension | [Default extensions](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_configuring_default_extensions) | Downloaded when the workspace starts, with a checksum | The editor shows version 7.4.8. | Passed on 2026-12-29 |
| Key | [Mount Secrets](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/develop-proc_mounting_secrets) | An environment variable. A new Secret restarts the running workspaces, as documented. | The first start creates the key, and a request counts for `ai-developer` under **Coding assistants**. | Passed on 2026-12-29 |
| Managed settings | [Order of the settings](https://kilo.ai/docs/contributing/architecture/cli-runtime) and [source of 7.4.8](https://github.com/Kilo-Org/kilocode/blob/v7.4.8/packages/opencode/src/config/managed.ts) | `/etc/kilo` overrides the files of users and projects. The documentation names such a managed directory, and only the source names its path. | No other provider can be selected. | Passed on 2026-12-29. The owner saw only **Qwen3.8 27B**. |
| Models outside the subscription | [Manage API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_admin_api_keys) | The key belongs to the subscription **Coding assistants**, which contains only Qwen | From a workspace, the key of `ai-developer` reaches no other model. | Passed on 2026-12-29. MaaS listed only Qwen and refused `claude-sonnet-5-5` and `qwen3-8-27b-fp8` with status 403. |
| Key without a Secret | [Manage API keys](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_admin_api_keys) | The command `get-model-key` of the devfile | A key that cannot be stored is revoked, and an existing Secret prevents a request. | Passed on 2026-12-29 in a workspace of `ai-developer`. For the first part we left out the lookup, so that the Secret already existed. MaaS then showed the new key as revoked. |
| Button of the editor’s own chat | [Apply IDE settings](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_applying_editor_configurations) | `chat.agentsControl.enabled`, an experimental setting of the editor. The panel of that chat still opens the first time a browser shows a workspace. | The button is gone, and Kilo Code answers. | Passed on 2026-12-29. A restarted workspace got the deployed setting, and the button stayed away. Kilo Code answered while the same setting was made by hand. `chat.disableAIFeatures`, deployed before, does not work here. In a browser that has not hidden the chat yet, the editor sets it back within seconds. |

### What one change used

Four numbers are easy to confuse. A **prompt** is what the developer writes. Kilo Code answers it with several **model requests**, each with the whole conversation so far. MaaS counts the **tokens** of each request, input and output. A **refusal** is a request over the limit, with status 429, which Kilo Code repeats by itself.

The walkthrough on 2026-12-29, with the present limit of 200,000 tokens a minute:

| Prompt | Model requests | Tokens | Refusals |
| --- | --- | --- | --- |
| A question about the code | 4 | 60,940 | 0 |
| The new endpoint | 5 | 127,256 | 0 |
| Its tests | 6 | 197,058 | 0 |

The busiest 60 seconds had 81,409 tokens. Earlier that day, a similar change took 173,163 tokens in 136 seconds, and the limit of 60,000 at that time refused eight requests. Kilo Code finished without help.

**Kilo Code and MaaS agree closely.** The records of Kilo Code add up to 385,254 tokens in 15 requests, and **My Usage** showed 386K tokens in 16. The one request more is not explained. The option `continuous_usage_stats` does not occur in the installed program of version 7.4.8, which asks for the usage once at the end of an answer.

## Limitations

- **Budget** — The [limit for each developer](../../../../platform/models/model-publication/README.md#coding-assistants) is 200,000 tokens a minute. [What one change used](#what-one-change-used) shows how it relates to prompts.
- **One GPU** — All developers and the chat share one model, so answers slow down when several assistants work at once.
- **Not a network barrier** — The settings remove other models from Kilo Code, and MaaS refuses models outside the developer’s subscriptions. Neither limits the internet access of a workspace, so a developer who installs another tool can use another service.
- **Port 4096** — Kilo Code runs a server inside the workspace, and the editor offers to make its port reachable. Always answer **no**.
- Any process in a workspace can read the key of its owner. It ends when the Portal says so, or when the owner revokes it.
