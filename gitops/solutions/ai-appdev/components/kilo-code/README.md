# Kilo Code

A coding assistant in the editor of every workspace. It explains code, changes files and runs commands, and it uses only the approved private model.

> **Status, 2026-12-28** — The settings are deployed on the reference cluster and pass validation. Version 7.4.8 runs in a workspace of `ai-developer` since 2026-12-29. In Chrome it answered a question about the code correctly with Qwen and added a working endpoint. The usage counted for `ai-developer`. The automatic creation of the key is not checked yet.

## Architecture

[Kilo Code](https://kilo.ai/docs) is an open source extension for the editor. Nothing of it runs outside a workspace. [instance/](instance/) holds three ConfigMaps, which Dev Spaces applies to each workspace.

| ConfigMap | What it does |
| --- | --- |
| [kilo-settings](instance/kilo-settings.yaml) | The only model is Qwen, through Models-as-a-Service. It is mounted at `/etc/kilo`, which Kilo Code reads last, so no project or personal setting replaces it. |
| [service-certificates](instance/service-certificates.yaml) | Lets workspaces trust the certificates of services inside the cluster. OpenShift fills it. |
| [vscode-editor-configurations](instance/editor-settings.yaml) | Selects Qwen in the editor and turns off completion while typing, which would use a model outside the platform. Kilo Code’s own usage reports are off as well. |

- **The address of the model** is that of the MaaS gateway inside the cluster. It is the same on every cluster, so nothing runs at deployment. Keys, limits and usage work as they do on the public address.
- **The key** belongs to each developer, so that usage and limits count for the right person. MaaS gives a key only to the person who asks, and [administrators cannot create one for others](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_admin_api_keys). So no step of the deployment can do it. The devfile lets the workspace ask with the login of its owner, and stores the answer as a Secret in their own project.
- **The extension** itself comes with the devfile of a project, as in [Coolstore](../../../../../demos/enterprise-development/repositories/coolstore-inventory-service/devfile.yaml). It downloads one reviewed build and checks it before the editor installs it.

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
- **Replace a key** — A key ends after 90 days, the default maximum of MaaS. Delete the Secret `coding-model-key` in your own project, restart the workspace and revoke the old key in the Portal.
- **Requests are refused** — Status 429 means that the budget of this minute is used up. One large request can use most of it. Kilo Code tries again by itself. Start a new task for a new subject, so that it sends less context.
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
| Extension | [Default extensions](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/extend-proc_configuring_default_extensions) | Downloaded when the workspace starts, with a checksum | The editor shows version 7.4.8. | Partly. The same file, installed by hand on 2026-12-29, passed the checksum, runs and survived a restart. |
| Key | [Mount Secrets](https://docs.redhat.com/en/documentation/red_hat_openshift_dev_spaces/3.32/develop-proc_mounting_secrets) | An environment variable. A new Secret restarts the running workspaces, as documented. | The first start creates the key, and a request counts for `ai-developer` under **Coding assistants**. | Partly. With a key created by hand on 2026-12-29, **Usage** showed the requests under `ai-developer` and `coding-assistants`. |
| Managed settings | [Source of 7.4.8](https://github.com/Kilo-Org/kilocode/blob/v7.4.8/packages/opencode/src/config/managed.ts) | `/etc/kilo` overrides the other files. We found this in the source, not in the documentation. | No other provider can be selected. | Passed on 2026-12-29. The owner saw only **Qwen3.8 27B**. |

## Limitations

- **Budget** — The [limit for each developer](../../../../platform/models/model-publication/README.md#coding-assistants) counts tokens a minute. Kilo Code sends about 12,500 tokens with its first request, and more with each further one. On 2026-12-29 one question about the code took four requests and 56,523 tokens in 30 seconds. A small change took 11 requests and 173,163 tokens in 136 seconds. The limit of 60,000 at that time refused it eight times in two bursts. Kilo Code shows status 429, tries again by itself and finished without help.
- **One GPU** — All developers and the chat share one model, so answers slow down when several assistants work at once.
- **Not a network barrier** — The settings remove other models from Kilo Code. A workspace can still reach the internet, so a developer who installs another tool can use another service.
- **Port 4096** — Kilo Code runs a server inside the workspace, and the editor offers to make its port reachable. Always answer **no**.
- Any process in a workspace can read the key of its owner. It ends when the Portal says so, or when the owner revokes it.
