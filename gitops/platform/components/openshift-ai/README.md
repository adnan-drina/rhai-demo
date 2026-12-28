# OpenShift AI

Installs the OpenShift AI Operator, turns on the parts that the platform uses and keeps their settings in one place.

> **Status, 2026-12-25** — The Operator and Core run on the reference cluster, and Argo CD reports both `Synced` and `Healthy`. KServe became ready once the [permission for monitoring resources](#core) was published. The monitoring module got it on the same day and created its metrics store and monitors. After one [restart of the OpenTelemetry Operator](../observability-operators/README.md#operations), `DSCInitialization` is ready too. Traces and metrics [work](../../cluster-configs/monitoring/README.md#verify). The dashboard module and AI Pipelines lacked the same [permission](#core) and became ready after getting it. Workbenches and AI Pipelines run. A first workbench started, but [has not used storage yet](../../cluster-configs/users-and-projects/README.md#limitations). The owner [signed in as both demo users](../../cluster-configs/users-and-projects/README.md).

## Architecture

Two components with separate Applications share this directory, because everything else that Core needs must be ready between them. The Operator belongs to stage 01 and Core to stage 02.

| Component | Source | Delivers |
| --- | --- | --- |
| `platform-rhoai-operator` | [operator/](operator/) | The `redhat-ods-operator` namespace, an OperatorGroup and the Subscription |
| `platform-rhoai-core`, called Core | [instance/](instance/) | The three shared resources and their settings |

### Operator

**DSCInitialization** — The [Operator source for 3.6](https://github.com/red-hat-data-services/rhods-operator/blob/rhoai-3.6/config/rhoai/manager/manager.yaml) sets `DISABLE_DSC_CONFIG` to `false`, so the Operator creates a `DSCInitialization` with default settings when it starts. On the reference cluster it is named `default-dsci`, with monitoring and the trusted CA bundle managed, in `redhat-ods-applications` and `redhat-ods-monitoring`. No page in the 3.6 documentation describes this. The default object is the Operator’s, not a second GitOps owner. Core must then manage the existing object under its name instead of adding another.

**Gateway** — From the default object the Operator also creates a `GatewayConfig`, the GatewayClass `data-science-gateway-class`, the gateway `data-science-gateway`, a login proxy and a public OpenShift Route. It uses the existing router and no new load balancer. Without a dashboard the Route answered 404 on the paths tested.

**Access** — The default `Auth` object allows every authenticated OpenShift user and names `rhods-admins` as the administrator group. [Users and projects](../../cluster-configs/users-and-projects/README.md) decides the final groups.

### Core

Argo CD owns the three shared resources, and no other component writes to them: `DSCInitialization`, `DataScienceCluster` and `OdhDashboardConfig`. [instance/](instance/) holds a small base. Each capability has its own feature, so it can be reviewed alone:

| Feature | Turns on |
| --- | --- |
| [telemetry](instance/features/telemetry/) | Metrics and traces with their storage |
| [scheduling](instance/features/scheduling/) | Integration with the separate Kueue Operator |
| [serving](instance/features/serving/) | KServe and llm-d |
| [experiment-tracking](instance/features/experiment-tracking/) | The MLflow Operator |
| [catalog-and-registry](instance/features/catalog-and-registry/) | The Model Catalog and registries |
| [evaluation](instance/features/evaluation/) | TrustyAI and EvalHub |

MaaS stays off in Foundation. [Stage 10](#models-as-a-service) builds on the last [Core overlay](#dashboard-features), so project tools and AI hub keep their settings. Other components configure the services themselves.

**Permission for monitoring resources** — Since [1.5.7](https://docs.redhat.com/en/documentation/red_hat_openshift_cluster_observability_operator/1-latest/whats_new-coo_rel_notes_157) the Cluster Observability Operator accepts writes only from accounts with an additional permission. OpenShift AI 3.6.0 does not bring it, so on 2026-12-24 the cluster refused the dashboards of KServe and the `ServiceMonitor` of telemetry. After the correction the controllers retry by themselves, which took KServe five minutes. One Role in `redhat-ods-monitoring` gives it to three service accounts of OpenShift AI, without the right to delete. Two write dashboards only: that of KServe and `dashboard-operator`, which starts once telemetry runs. The third is `odh-observability`, the account of the monitoring module, which writes telemetry and also needs a permission for monitors that read a token file. This follows [the correction that Red Hat merged for 3.6](https://github.com/red-hat-data-services/odh-observability/pull/127) after this build. Ours leaves out the right to delete, so an administrator has to remove a monitor that OpenShift AI no longer needs. The other two share the Role and therefore also get the permission for token files, which they do not need. The release notes allow such a custom role. It adds nothing alone, because an account also needs the normal right to write a resource. The monitoring module has that for all five kinds, the others only for dashboards. AI Pipelines is the fourth account and has [a Role of its own](overlays/project-tools/pipelines-monitor-role.yaml) from stage 03 on. Its `ServiceMonitor` [reads the metrics of its controller](https://github.com/red-hat-data-services/data-science-pipelines-operator/blob/rhoai-3.6/config/prometheus/rhoai/rhoai_metrics_service_monitor.yaml) in `redhat-ods-applications` with a token file. That takes the permission for monitors, for monitors across namespaces and for token files. Without them the whole `DataScienceCluster` stayed not ready on 2026-12-25. With them AI Pipelines was ready at its next attempt. It waits up to 17 minutes between attempts, so allow for that before you intervene. The account can therefore point this monitoring at other namespaces, but it gets no additional right to delete. The monitor collects nothing yet: Prometheus may not list services and pods in `redhat-ods-applications`, as its log showed on 2026-12-25. OpenShift AI does not bring that permission either. Only the metrics of the pipelines controller are missing, and its readiness does not depend on them. The owner approved this Role on 2026-12-25. From stage 10 on, a fifth account, `maas-controller`, has [a Role of its own](overlays/maas/usage-dashboards-role.yaml) that covers dashboards and their data sources only. It writes two of each for the [usage logs](#usage-dashboards). Without the permission it stopped at the first one and also left its proxy without its files, while the tenant still reported ready. The controller created all four on 2026-12-26, eight minutes after it got the permission. It first shared the Role of the others, and the narrower one replaced that on the same day at the request of the owner. The proxy then started by itself. Check all five at every upgrade, and each module that you turn on. Remove each binding once an OpenShift AI release brings the permission for its account, and each Role with its last binding.

**Handoff** — The OpenShift AI Operator already created `default-dsci` with its defaults, and only one may exist. Argo CD takes over that resource in place. The plan lists every setting that changes, with its present value, and the deployment does nothing until you name the resource with `--take-over`. It permits this for `default-dsci` and `odh-dashboard-config` only, and only while nothing else owns them.

### Dashboard features

Follow the [dashboard walkthrough](../../../../demos/enterprise-ai-platform/README.md) with both users. The same Core Application keeps ownership throughout. The settings of stages 03 and 07 run on the reference cluster since 2026-12-25, including the OGX Operator. On the same day the owner created the first Playground as `ai-admin`, and Qwen answered.

- **02 · Core** keeps the original [installation](instance/). [Evaluations](instance/features/evaluation/dashboard-config.yaml) uses `disableLMEval: false`, the field in the installed 3.6.0 schema and dashboard reference. The [evaluation guide](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_dashboard_evaluation_requirements) calls it `disableEvalHub`, which that schema lacks. Verify the gallery after EvalHub and MLflow are ready.
- **03 · Access** selects [project tools](overlays/project-tools/). Enable standard Workbenches with the default namespace and AI Pipelines with embedded Argo Workflows. Check for an existing Workflows installation before applying on any cluster. Stop on conflict. No workbench, claim, project pipeline server, connection or run is created. A writable bucket is required before configuring a server. AI Pipelines also installs an API named `applications.app.k8s.io`, so name Argo CD’s resources in full: `applications.argoproj.io`.
- **07 · Inference and evaluation** selects [AI hub](overlays/ai-hub/) after MLflow. It inherits stage 03 and enables Data Registry independently of Feature Store. The [dashboard flags](overlays/ai-hub/dashboard-config.yaml) expose Skills, Data, [Gen AI Studio](#gen-ai-studio), the [catalog and registry of MCP servers](#mcp-servers) and their discovery, and the [previews of 2026-12-26](#capability-maturity-and-defaults). Access to an actual skill, server or data asset still requires a populated registry and permission. No third-party endpoint is added.
- **10 · MaaS enablement** selects [MaaS](overlays/maas/). It inherits stage 07 and [turns on Models-as-a-Service](#models-as-a-service) with its dashboard pages.
- **13 · Models-as-a-Service** selects [usage logs](overlays/maas-usage/) on top of stage 10. See [usage dashboards](#usage-dashboards).

The demo includes only the selected Technology Previews. `hardwareProfileDRA` enables a selector. Keep the existing queued GPU profile. Red Hat documents MIG allocation through DRA as YAML-only in 3.6 and requires a namespace-local `ResourceClaimTemplate`. The selector alone does not establish support. `modelAsService` and `inferencePriorityField` stay `false` until stage 10. Without the first line the dashboard would show its MaaS tab by default. `disableDistributedWorkloads` hides the page **Workload metrics**, which the dashboard marks as deprecated. **Observe & monitor → Infrastructure** replaces it. The setting is live since 2026-12-25.

Leave `dataConnectHub` unset pending documented setup and support status. The installed schema recognizes it, but the 3.6 dashboard reference omits it. Leave Developer Preview agent saving (`agentConfigManagement`) and deployment (`genAiAgentDeployment`) disabled. Leave `disableKueue` unset as well, as the owner decided on 2026-12-25. It is a [Developer Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) whose default hides the Kueue features of the dashboard. Kueue itself runs and admits work. The dashboard therefore says **Kueue is disabled in this cluster** in `private-models` and `model-evaluation`, and offers no creation of workbenches or models there. Models come from Git. Turning it on would also put [every new dashboard project](../../cluster-configs/gpu-quotas/README.md#product-alignment) under Kueue. Trainer remains off pending [JobSet](../../../../BACKLOG.md#component-deployment). MLflow GenAI experiments hold agent traces, with or without a Playground.

On an existing cluster, review the plan for the current stage before applying the changed ApplicationSet. For stage 03 use `./deployment/deploy.sh plan access`. Confirm the Core source path, DSC readiness, required APIs and access for both users. For recovery, stop new workloads, preserve project data and review dependent resources before reverting the stage's source change in Git. Returning a component to `Removed` can uninstall it. Do not roll the whole Platform back to an earlier stage.

### Capability maturity and defaults

The [architecture](../../ARCHITECTURE.md#product-capabilities) says which capabilities we adopt. This table shows their maturity in OpenShift AI 3.6 and what is enabled here. Reviewed on 2026-12-26.

- **Maturity** — GA is generally available, TP Technology Preview and DP Developer Preview. *Unconfirmed* means that Red Hat’s documents name the capability without a maturity, or do not name it. A missing preview label proves nothing. A component and its dashboard can differ, as with EvalHub. Where two documents of Red Hat disagree, both are named, and we treat the capability as the less mature one.
- **Enabled** — *Live* runs on the reference cluster. *In Git* waits for a deployment. *By default* means that the product turns it on and we set nothing. An enabled page proves neither a working service behind it nor a result, so a date says when somebody used it.

| Capability | Maturity | Enabled | Configuration | Product reference |
| --- | --- | --- | --- | --- |
| **AI hub and deployment** |  |  |  |  |
| Model Catalog and Model Registry | GA | Live | [catalog-and-registry](instance/features/catalog-and-registry/) | [Supported configurations](https://access.redhat.com/articles/rhoai-supported-configs-3.x) |
| Capability tags and their filter | TP | Live, seen on 2026-12-26 | `modelCapabilities`, and an annotation on [Qwen](../../models/qwen3-8-27b/README.md#architecture) | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Tool calling information in the catalog | TP | Live, seen on 2026-12-26 | `toolCalling` | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| YAML preview in the deployment wizard | TP | Live, seen on 2026-12-26 | `deploymentWizardYAMLViewer` | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Topology and routing for llm-d | TP | Live, seen on 2026-12-26 | `llmdTemplates`. OpenShift AI brings the templates. | [Topology selector](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-assembly_deploying_models_topology_selector) |
| Skill Registry, Data Registry | TP | Live, still empty | `skillRegistry`, `dataRegistry` | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| MCP Lifecycle Operator | GA | Live | `mcplifecycleoperator` | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| MCP Catalog, MCP Registry and discovery | TP | Live, seen on 2026-12-26. Gen AI Studio [shows an error](../openshift-mcp-servers/README.md#further-limitations) for one server. | [Three settings](#mcp-servers) | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| NVIDIA NIM options | Unconfirmed | On by default. Turned off. | `disableNIMModelServing` | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| **Gen AI Studio** |  |  |  |  |
| Gen AI Studio and Playground | GA | Live, used on 2026-12-25 | `genAiStudio`, `ogx` | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Inline RAG, the tab **RAG** | GA in the release notes. Its guide still says TP. | By default, not shown yet | None | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Its storage, the pgvector database of each Playground | TP | By default, running since 2026-12-25 | None | [RAG in a Playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag) |
| External vector stores | DP in the release notes, TP in the guide | Off | `externalVectorStores`, unset | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Document attachments | TP | By default, not shown yet | None. No setting is documented. | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Image attachments | TP | Live, but no model accepts images yet | `genAiImageUpload` | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Prompt management | GA in the release notes, TP in the dashboard reference | By default, used on 2026-12-26 | `promptManagement`, unset | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Shared prompt library | TP | Live, the setting only. [No project is selected.](#gen-ai-studio) | `globalProjectPrompts` | [Global prompt registry](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-customizing_the_dashboard) |
| Playground tracing | TP | Live, used on 2026-12-25 | `genAiTracing` | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Custom endpoints, audio, guardrails | TP | Off | Unset | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Saved agents and their deployment | DP | Off | `agentConfigManagement`, `genAiAgentDeployment`, unset | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| **Models-as-a-Service** |  |  |  |  |
| MaaS | GA. Its dashboard flag is TP. | Live | [Stage 10](overlays/maas/) | [Supported configurations](https://access.redhat.com/articles/rhoai-supported-configs-3.x) |
| Inference priority | TP | Live, 2026-12-28. The scheduler classifies requests by priority. The order under load is not shown. | `inferencePriorityField`, [subscriptions and flow control](../../models/model-publication/README.md#two-kinds-of-priority) | [Subscriptions](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-managing_maas_subscriptions_dashboard) |
| External models | GA in the release notes, TP in the MaaS guide | Live for evaluators | [External models](../../models/external-models/README.md) | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Passing on other API formats to a provider | TP | Off | `apiFormat: openai-chat`, which translates instead | [External model reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_external_model_reference) |
| Managing external models in the dashboard | TP | Not checked. Git owns ours. | None of its own | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Usage dashboards from request logs | GA | Live, seen on 2026-12-26 | [Stage 13](#usage-dashboards) | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Praxis ExtProc | TP | Running, as seen on 2026-12-26 | None. It comes with MaaS. | [Praxis](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-praxis_extproc_for_models_as_a_service) |
| MaaS Portal | TP | Live, seen on 2026-12-26 | [`dashboard.maasPortal`](overlays/maas-usage/data-science-cluster.yaml) in stage 13. Off in the Foundation. | [Access models through governed endpoints](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-access_models_with_maas) |
| My subscriptions in the dashboard | Unconfirmed | Off | `mySubscriptions`, unset | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| vLLM without llm-d on MaaS | TP | Off | `vLLMDeploymentOnMaaS`, unset | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| **Develop, train and evaluate** |  |  |  |  |
| Workbenches, AI Pipelines, MLflow | GA | Live | [Stage 03](overlays/project-tools/), [experiment-tracking](instance/features/experiment-tracking/) | [Supported configurations](https://access.redhat.com/articles/rhoai-supported-configs-3.x) |
| EvalHub, the service | GA | Live, used on 2026-12-26 | [evaluation](instance/features/evaluation/) | [Supported configurations](https://access.redhat.com/articles/rhoai-supported-configs-3.x) |
| Evaluations in the dashboard, with the gallery of collections | TP | Live, used on 2026-12-26 | `disableLMEval: false` | [Supported configurations](https://access.redhat.com/articles/rhoai-supported-configs-3.x) |
| Telemetry of EvalHub | TP | Off | `otel` of the `EvalHub` resource, unset | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| AutoML, AutoRAG | GA in the release notes, TP in the supported configurations | On by default. Turned off. | `automl`, `autorag` | [Supported configurations](https://access.redhat.com/articles/rhoai-supported-configs-3.x) |
| Kubeflow Trainer v2, Ray, Spark, Feature Store | GA | Off | `Removed` or unset | [Supported configurations](https://access.redhat.com/articles/rhoai-supported-configs-3.x) |
| Next generation of Workbenches | DP | Off | `workbenchesV2` | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Project-scoped dashboard resources | DP | On by default. Turned off. | `disableProjectScoped` | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| **Serving options that we do not use** |  |  |  |  |
| Batch inference | TP in its guide, no label in the release notes | Off | `batchGateway`, unset | [Batch inference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-batch_inference_overview) |
| Confidential serving | TP | Off | None | [Confidential serving](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-confidential_model_serving) |
| Autoscaling of llm-d with KEDA, also to zero | Unconfirmed | Off | None. Needs another Operator. | [Autoscaling](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/optimize-llmd_autoscaling_approaches) |
| Model cache | Unconfirmed | Off | None | [Model cache](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-caching_models_on_local_storage) |
| Runtime library | Unconfirmed | Not checked | None. Only the [source](https://github.com/red-hat-data-services/odh-dashboard/tree/rhoai-3.6/packages/model-registry) shows it. | Not documented |
| Built-in database service | Unconfirmed | Off | `databaseservice`, unset | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| **Observability and hardware** |  |  |  |  |
| Metrics, traces and alerts of OpenShift AI | GA | Metrics and traces live. Alerting reported `AlertingNotConfigured` on 2026-12-26. | [telemetry](instance/features/telemetry/) | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Audit log of inference requests | Unconfirmed | Off | Authorino and a `TelemetryPolicy` | [Audit logging](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-audit_logging_overview) |
| **Infrastructure** page and its tab **Cluster queue utilization** | Unconfirmed | By default | `gpuaas`, unset | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Its tab **Workloads** | TP | By default | `gpuaas`, unset | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| GPU showback with Kueue | TP | Live, with data from 2026-12-25 and 26 | [GPU quotas](../../cluster-configs/gpu-quotas/README.md#gpu-showback) | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| Kueue features of the dashboard | DP | Off by default | `disableKueue`, unset | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Hardware profiles | GA | Live | [Profiles](../../cluster-configs/hardware-profiles/README.md) | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| DRA selector, and partitions of a GPU through DRA | TP | Selector live, no devices | `hardwareProfileDRA` | [Release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) |
| **Workload metrics** page | Deprecated | Off | `disableDistributedWorkloads: true` | [Dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) |
| Usage data for Red Hat | Unconfirmed | On, as `segmentKeyEnabled` showed on 2026-12-26 | None | [Usage data](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/observe-managing_collection_of_usage_data) |

**The previews of 2026-12-26** — The owner approved the capability tags, the tool calling information, the YAML preview, the topology fields, the shared prompt library, both kinds of attachments and inline RAG for this demonstration. Six of them have a [flag](overlays/ai-hub/dashboard-config.yaml), which is a field of the installed schema and off by default. Each flag only shows something. The wizard stays an offer to look at, because models come from Git. Audio attachments have a flag too, but were not approved.

**Two flags turn something off** — `disableProjectScoped` and `disableNIMModelServing` are fields of the installed schema and of the [dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference), and `true` turns each one off. By the [3.6 source](https://github.com/red-hat-data-services/odh-dashboard/tree/rhoai-3.6/packages/nim-serving) the second also covers the NIM fields of the deployment wizard, so `nimWizard` stays unset. Nothing uses either feature: on 2026-12-26 the cluster had hardware profiles only in `redhat-ods-applications`, no serving runtime template or workbench image in a project, and no NIM account. Afterwards confirm that a deployment dialog still offers both global hardware profiles.

### Gen AI Studio

Stage 07 turns on the OGX Operator and Gen AI Studio, so an administrator can create a Playground for the private model. Git delivers no Playground. A person creates it during the demonstration. The [walkthrough](../../../../demos/enterprise-ai-platform/README.md#step-7--try-the-model-in-a-playground) shows how.

| Prerequisite in the [component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) and the [Playground guide](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground) | State on 2026-12-25 |
| --- | --- |
| cert-manager, Node Feature Discovery, NVIDIA GPU Operator, GPU node, S3 storage | Present from stages 01–05 and RHDP |
| `genAiStudio: true`, OpenShift 4.19 or later, dashboard users | Present |
| OGX Operator | Part of OpenShift AI and running. It needed no Subscription or InstallPlan. |
| Service Mesh 3 Operator | Not installed. The [activation guide](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-activate_and_deploy_ogx_server) does not ask for it, the component requirements do. See [OGX-1](#limitations). |
| PostgreSQL 14 or later | Only for an OGX server of your own. OpenShift AI [creates one with each Playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_postgresql_for_rag). |
| A running model that is an AI asset endpoint | [Qwen](../../models/qwen3-8-27b/README.md#architecture) |
| A connection in the project | None. Our model comes from the registry image and uses none. Creation works without it. |

- **Shared** — One Playground serves everyone who may edit the project. [Deleting it](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_and_troubleshoot_a_playground) deletes it for all of them, with its database and 5 GiB volume.
- **Technology Previews** — The database that comes with every Playground, tracing, attachments and the discovery of registered MCP servers. The owner accepted the database and tracing on 2026-12-25, and the attachments on 2026-12-26.
- **Inline RAG** — The tab **RAG** takes [up to ten files of 10 MB each](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-configure_playground_rag). The Playground splits them, computes the embeddings on the CPU of its own server and stores them in its own database. The model gets only the passages that its search returns. No other service, no external model and no setting is needed. Files belong to the Playground, so everyone who may edit the project can ask about them. The guide names PDF, DOC and CSV. The 3.6 source accepts PDF, CSV and text, so use PDF, which both name. The guide calls the tab **Knowledge**, its name once external vector stores are on.
- **Document attachments** — A file attached to a message is [read as text and sent with the question](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes), up to 50 MB each and as far as the context of the model reaches. Nothing is searched. It works with every model and has no setting. A guide of the same release describes another limit of 10 MB, so expect the page itself to decide.
- **Image attachments** — `genAiImageUpload` shows them only for a model with the capability **Vision**. Nobody has tested images with our Qwen artifact, so it does not carry that tag.
- **What may go in** — Approved demonstration data only, and only with the private model. With an external model a file leaves the cluster. Sources that several people share, permissions for each document and measured retrieval belong to [Enterprise Data](../../../solutions/ai-data/README.md).
- **Prompts** — `promptManagement` is on by default and [saves prompts to MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_playground_prompts) in the same project. They stay when the Playground goes. Chats are not kept, unless they are traced.
- **Shared prompt library** — `globalProjectPrompts` shows the [setting for one project](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-customizing_the_dashboard) whose prompts everybody can load. Selecting it is a decision of the owner, because it grants access: by the [3.6 source](https://github.com/red-hat-data-services/mlflow-operator/blob/rhoai-3.6/internal/controller/namespace_rbac_controller.go) the MLflow Operator then lets every dashboard user read the prompts, experiments, registered models and MCP servers of that project. None of ours fits: `private-models` and `model-evaluation` would open their experiments, and developers can change the prompts of `demo-sandbox`. *Recommendation* — A project of its own, `shared-prompts`, that only administrators change. It would be declared in Git with `globalMLflowNamespaces` and the documented label `opendatahub.io/global-mlflow-workspace: mlflow`. *Prerequisite* — The guide asks for an MLflow server that runs in that project. Ours is one server for all projects, each of which is a workspace of it. By the source that is enough: the label names the MLflow resource of the cluster, not a server in the project. So a second server is not needed, but only a test proves it. *First step after the approval* — Create the project, save one prompt there and set the label. *Expect* the RoleBindings `odh-group-mlflow-view` and `odh-group-mlflow-edit`. If they do not appear, remove the label and ask Red Hat. Today every signed-in account counts as a dashboard user, so all of them could read the library.
- **Tracing** — `genAiTracing` adds the switch **Enable tracing** to the dialog that configures a Playground. It is off until someone turns it on, and changing it restarts the Playground. Each answer then shows its response time and tokens, and [**View trace** opens the request in MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-observe_playground_responses). MLflow stores the full prompts and answers, so use fictional data only.

What Red Hat’s documentation leaves open comes from the 3.6 source of the [dashboard](https://github.com/red-hat-data-services/odh-dashboard/tree/rhoai-3.6/packages/gen-ai) and the [OGX Operator](https://github.com/red-hat-data-services/ogx-k8s-operator/tree/rhoai-3.6). The cluster confirmed the points below on 2026-12-25:

- **Resources** — The Operator adds two small controllers, which together request 20m CPU and 384 MiB. Each Playground requests 500m CPU and about 760 MiB for its OGX server and PostgreSQL, with limits of 2.5 CPU and 12.5 GiB. It uses no GPU of its own, and its volume uses the default storage class.
- **Permissions** — The Operator extends OpenShift’s project roles `admin` and `edit`. Whoever may edit a project can create a Playground there, so we add no Role.
- **Requests** — The Playground calls the model through its internal gateway with the token of the signed-in user. The gateway decides for each person as before. In the Foundation all of its requests used `/v1/chat/completions`, as the log of the gateway showed on 2026-12-25. There is no shared key and no new route. The Playground’s server holds no credential for the model, so a request without a token gets no answer. It fails with a general error 500.
- **Trace collector** — With the first traced Playground, the dashboard creates its own collector `gen-ai-trace-collector` in `redhat-ods-monitoring`. It leaves the collector of the [observability stack](../../cluster-configs/monitoring/README.md) unchanged. Neither Git nor Argo CD manages it. The traces go to the MLflow experiment `Gen AI studio Playground` of the project. All recorded steps of the first request arrived there. **View trace** opens a panel beside the chat, not the new tab that Red Hat describes. By the source, deleting the last traced Playground also removes this collector. Confirm that at the next deletion.

Leave custom endpoints (`aiAssetCustomEndpoints`) and guardrails off. Custom endpoints would let people reach models of other projects, or of external providers, past MaaS.

### MCP servers

The [AI hub overlay](overlays/ai-hub/) also turns on what the [shared MCP servers](../openshift-mcp-servers/README.md) need. It adds no server and gives nobody a permission.

| Setting | Effect | Support in 3.6 |
| --- | --- | --- |
| `mcplifecycleoperator: Managed` | Runs `MCPServer` resources of the API `mcp.x-k8s.io/v1beta1` | [Generally available](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-enabling_mcp_lifecycle_management) for the lifecycle of servers |
| `mcpCatalog` | The page **AI hub → MCP servers** with Red Hat’s catalog and the running servers | Technology Preview |
| `mcpRegistry` | The registry in MLflow, one for each project | Technology Preview |
| `genAiMcpRegistryServers` | Gen AI Studio offers the active servers of the registry | Technology Preview |

The owner approved these three previews on 2026-12-26. Saving agents (`agentConfigManagement`), deploying them (`genAiAgentDeployment`), `agentOps` and `agentsCatalog` are Developer Previews and stay off.

### Models-as-a-Service

[Stage 10](overlays/maas/) turns on MaaS as [Red Hat documents it](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_enable_mass). It changes two shared resources and adds no component. It runs on the reference cluster since 2026-12-25, and [its checks](#after-stage-10) passed.

| Setting | Effect |
| --- | --- |
| `aigateway` and `modelsAsAService: Managed` | OpenShift AI starts the MaaS controller and `maas-api`, and adds its default policies to `maas-default-gateway` |
| `modelAsService: true`, a Technology Preview flag | Shows the MaaS pages |
| `inferencePriorityField: true` | Shows the field **Inference priority**, which orders waiting requests. It is [not the priority](../../models/model-publication/README.md#two-kinds-of-priority) that selects a subscription. |
| `observabilityDashboard: true` | No change, because it is on by default. Red Hat’s procedure sets it. |

- **Access stays closed** — The stage creates no subscription, no authorization policy and no published model. Qwen keeps its Foundation gateway, and its project may not attach a route to the MaaS gateway. The default policies refuse any model without a rule of its own.
- **What becomes reachable** — `maas-api` answers through the public [Route](../redhat-connectivity-link/README.md#architecture). It asks for a login, except for its health page. Until now nothing answered there.
- **What OpenShift AI creates** — The namespaces `models-as-a-service` and `ai-tenants`, the workloads in `redhat-ai-gateway-infra`, request processing and policies in `openshift-ingress`, and the label that lets `maas-api` attach its route. Git describes none of it.
- **Left off** — `externalModels`, which the installed schema refuses on a new installation. Also `batchGateway` and `aiGrid`, which nothing here needs. The [MaaS Portal](#maas-portal) follows in stage 13.
- **Expected warning** — As the [3.6 source](https://github.com/red-hat-data-services/models-as-a-service/blob/rhoai-3.6/maas-controller/pkg/platform/tenantreconcile/prerequisites.go) says, the tenant reports the phase `Degraded` without the usage logs, which need the Loki Operator. `Ready` stays `True`. Accept that one message only. It ends with [stage 13](#usage-dashboards). Until then, the pages **Usage** and **My Usage** of the dashboard can already be there and show `Loki query_range error: 404 Not Found`, because their log store is missing. Seen for **Usage** on 2026-12-28. If the message names a missing secret, the [step of stage 13](#login-of-the-page-usage) repairs it.

### Usage dashboards

> **Status, 2026-12-26** — Stages 12 and 13 are deployed with a paused GPU. Loki, the collector and both dashboards are available. Requests to the [external model](../../models/external-models/README.md#verify) proved the records: account, subscription, model and tokens matched the answers. The proxy behind **My Usage** showed each account only its own records. In the browser, **Usage** showed `ai-admin` the 11 requests and 184 tokens of the last two days, and **My Usage** stayed empty, because that account had sent none. On a [fresh cluster](../../../../demos/models-as-a-service/README.md#fresh-environment) on 2026-12-28, Loki held the requests to Qwen with account, subscription, model and result. The check account got only its own records through the proxy, an account without requests got none, and the store refused it all records with 403. The page **Usage** needed a [repair](#login-of-the-page-usage) there. Afterwards `ai-admin` found the requests of `ai-developer` on it: 7.2K tokens, four answers and one refusal.

[Stage 13](overlays/maas-usage/) turns on the [log-based usage dashboards](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability), which are [generally available in 3.6](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes). Only the [MaaS Portal](#maas-portal), which also shows them, is a Technology Preview. They replace the dashboard of 3.5, which was built from metrics and is now off unless someone turns it on. The gateway sends one record for each request to a collector, and Loki keeps it in a bucket of its own. OpenShift AI creates the collector, the store and both dashboards.

[Stage 12](../observability-operators/README.md) comes first and brings the Loki Operator, the bucket and its credentials, so the store finds them when OpenShift AI creates it. Both stages belong to the profile `models-as-a-service`.

| Setting | Effect |
| --- | --- |
| `monitoring.usageLogs` in `DSCInitialization` | The store at size `1x.demo`, the smallest, without redundancy. Its volumes use `gp3-csi`. |
| `telemetry` of the tenant `default-tenant` | Records the user and the organization of each request. The tenant belongs to OpenShift AI, so a [step](../../../../deployment/lib/platform/services.sh) sets it, not Git. |

- **Who sees what** — In the dashboard, administrators of OpenShift AI see **Usage** with all users, [as Red Hat documents](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-maas_observability). Here that is `ai-admin`, who needs no cluster administrator rights for it. The product’s own ClusterRole `data-science-admingroupcluster-role` gives administrators the right to read these logs. The owner accepted this on 2026-12-26. We grant nothing extra. Everyone else gets only **My Usage**, also in the [MaaS Portal](#maas-portal). [Another page](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-ai_grid_known_limits_3_6) of Red Hat names cluster administrators only, which is not what we saw.
- **Empty or missing page** — **My Usage** needs records. An account that never sent a request to a model may find it empty, or not at all. That is no error, and we grant nothing to change it.
- **What a record holds** — User, subscription, model, name of the key, tokens and result. No prompt and no answer. Use fictional identities only.
- **Why a step for the tenant** — Argo CD could declare the setting only after taking over a resource that OpenShift AI owns, with new permissions. One documented command is smaller.
- **Storage** — The store uses four volumes of 10 GiB on `gp3-csi`, as Red Hat documents for `1x.demo` without the ruler.
- **Two rows for one model** — **Usage breakdown** lists refused requests under the full name `publishers/private-models/models/qwen3-8-27b` and answered ones under `qwen3-8-27b`. Seen on 2026-12-28. Add both rows for the complete picture of a person.
- **Not for billing** — Red Hat describes the numbers as internal attribution.
- **Certificate of the bucket** — The bucket stays on HTTPS, and OpenShift signs its certificate with the internal CA. The store that OpenShift AI creates does not trust that CA, and Red Hat [warns](https://docs.redhat.com/en/documentation/red_hat_openshift_logging/6.7/install-prepare_object_storage_for_lokistack) that logs then get lost while Loki reports ready. Loki has the documented setting `storage.tls.caName` for it, and the ConfigMap with the CA, `openshift-service-ca.crt`, exists in every project. OpenShift AI 3.6 offers no field that reaches this setting.
  - **Exception** — The same [step](../../../../deployment/lib/platform/services.sh) sets `caName` on the generated store if it is missing, and the validation reports a store without it. The owner approved the setting and the step on 2026-12-26. OpenShift AI writes only its own fields there, and the value stayed. Loki then restarted its parts and logged no certificate error. If the store is ever created again, deploy the stage again.

- **Left off** — `usageLogging` and `usageMetricsDashboard` in the MaaS resource `Config`, the superseded way of 3.5.

#### Login of the page Usage

**MAAS-4, repaired on 2026-12-28** — Every panel of **Usage** answered `secret "usage-logs-all-secret" attached doesn't exist`, also after stage 13. The records in Loki were complete.

- **Cause** — `maas-controller` creates the data source `usage-logs-all` in stage 10. Its login needs the certificate of the log store, which stage 13 brings, two hours later in this case. Without it the Perses Operator creates no secret. It cannot make up for that later, because the login is gone from the data source by then. `maas-controller` writes the old version `v1alpha1`, and the [converter](https://github.com/rhobs/perses-operator/blob/4a0e166ccfca/api/v1alpha1/persesdatasource_conversion.go) in Cluster Observability 1.5.8 drops the login on the way back to it. Dry runs on the cluster showed the loss.
- **Not affected** — **My Usage** worked all the time. The certificate of its proxy exists from stage 10 on. The previous cluster did not show the error either, because its data sources were created after the log store.
- **Exception** — The [step](../../../../deployment/lib/platform/services.sh) of stage 13 writes the login into the generated data source if it is missing. The owner approved this on 2026-12-28.
  - **Why it is needed** — No setting of OpenShift AI or of the Operator brings the login back, and no newer build is available. A data source of our own would not help, because the generated dashboard names this one.
  - **Why it is the smallest change** — One field of one resource, in a step that already exists, with the values that the product itself sends. It deletes nothing and adds no component.
  - **What stays as it is** — OpenShift AI keeps owning the data source. The connection checks the certificate of the store. Nobody gets a new permission, because Perses passes on the token of the person who looks.
- **Evidence** — **The repair by hand worked.** The Operator created the secret within two seconds, and all 92 requests of the page in the next four minutes returned 200. The same values were also written to `usage-logs-multi-tenancy`, which was not necessary and is not part of the step. **The step itself has not run yet.** It uses the same values, and only the next fresh deployment can prove it. No validation covers it, so open **Usage** after stage 13. `maas-controller` may drop the login again. The secret stays all the same, as **My Usage** shows, which had lost its login too.
- **Until when** — Remove this part of the step when a build of Cluster Observability brings the corrected converter, or OpenShift AI writes `v1alpha2`, and **Usage** works on a fresh cluster without it. 1.5.8 is the newest build in the catalog. The [correction](https://github.com/perses/perses-operator/pull/525) is merged upstream, but the branch for 1.6 does not contain it yet.

### MaaS Portal

> **Status, 2026-12-28** — The owner approved this Technology Preview on 2026-12-26. The Portal went live at `42c7f33`. [Both demo users signed in](#after-stage-13). The developer used and revoked a key at `0772e99`. On a [fresh cluster](../../../../demos/models-as-a-service/README.md#fresh-environment) `ai-developer` did the same on that day. `ai-admin` found only the subscription **Evaluators** and no usage of anyone else.

The [MaaS Portal](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-access_models_with_maas) is the main place where consumers use governed models. They need no project, and no knowledge of OpenShift AI. Administrators keep working in the dashboard and in Git. [Stage 13](overlays/maas-usage/data-science-cluster.yaml) turns it on with one field, because it also shows the usage dashboards of that stage. The Foundation keeps it `Removed`.

| Page | What it shows | For |
| --- | --- | --- |
| [**Model endpoints**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-find_maas_models) | The models of the own subscriptions, with address and model ID | Everyone |
| [**My subscriptions**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-maas_subscription_access_level), a tab of **API keys** | The own subscriptions, their models and limits. Red Hat warns that a limit can be missing. Ours was shown. | Everyone |
| [**API keys**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys) | Create and revoke own keys. A key is shown once. | Everyone with a subscription. For the keys of others, see below. |
| [**Observability**](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-review_your_maas_usage) | **My Usage** | Everyone |
| **Model access**, by the source | Which groups have which models. It changes nothing. | Not shown to `ai-admin` |

- **Address** — The path `/maas-portal/` at the address of the dashboard. By the [3.6 source](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/docs/maas-portal.md) it shares the gateway and the login session. It needs no new route, DNS name, certificate or OAuth client.
- **Login** — The [release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) describe consumers without an OpenShift account, who come from an external identity provider. Red Hat also describes a Portal that [uses OpenShift credentials](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-review_your_maas_usage), and that is ours. Keycloak signs people in to OpenShift as before, and [membership in an OpenShift group](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-maas_subscription_access_level) selects their subscriptions. `externalOIDC` of the tenant stays unset.
- **What OpenShift AI creates** — One pod with 50m CPU and 128 MiB, its Service, route and network policies, and rights that only read. They cover the state of OpenShift AI, the domain and TLS settings of the cluster, and the Subscription of the Operator. The dashboard’s MaaS service also gets the right to read the definitions of the usage dashboards. Git describes none of it.
- **Usage** — The Portal shows `ai-admin` only **My Usage**. The view of all users is in the [dashboard](#usage-dashboards). Red Hat says that with OpenShift credentials the Portal shows it to cluster administrators only. The [source](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/packages/maas/bff/internal/api/whoami_handler.go) suggests every administrator of MaaS, but the live Portal does not treat `ai-admin` as one.
- **Keys of others** — Red Hat lets an administrator see and revoke them in the Portal only [when tenant-wide key management is enabled for the role](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-manage_your_maas_api_keys). It names no setting for it, and `ai-admin` is offered only the own keys. Nobody can create a key for someone else. We add no permission.
- **Revoked keys** — The gateway remembers a valid key for up to 60 seconds, which is the [default](https://github.com/red-hat-data-services/models-as-a-service/blob/rhoai-3.6/docs/content/configuration-and-management/authorino-caching.md) and the live setting. A revoked key can still get answers that long. The [functional test](../models-as-a-service/README.md#verify) allows 90 seconds.
- **Own page for subscriptions** — The Portal brings it. The dashboard flag `mySubscriptions` therefore stays unset.
- **Not for sign-ins from outside** — Consumers without an OpenShift account, several tenants and AI Grid are [later work](../../../../BACKLOG.md#task-006-models-as-a-service).

## Dependencies

**Operator** — No other component. A [check of its own](../../../../deployment/lib/platform/operators.sh) stops the deployment before its first write without a single default storage class that provisions volumes, or if Open Data Hub is installed. OLM checks neither.

**Core** — The Operator above, the [observability Operators](../observability-operators/README.md), [Connectivity Link](../redhat-connectivity-link/README.md) and [Kueue](../redhat-build-of-kueue/README.md). Bootstrap needs the permissions and the health rule for `DataScienceCluster` from the same commit, so rerun it first.

## Deploy

[Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

**Operator** — Review the plan, then deploy with approval for the build. The stage installs other Operators as well, and the plan lists their builds.

```bash
./deployment/deploy.sh plan operators
```

```bash
./deployment/deploy.sh apply operators --approve-install-plan rhods-operator.3.6.0
```

**Core** — Review the plan, then deploy.

```bash
./deployment/deploy.sh plan openshift-ai
```

```bash
./deployment/deploy.sh apply openshift-ai --take-over default-dsci
```

**Models-as-a-Service** — After [stage 09](../models-as-a-service/README.md) and its checks, review the plan, then deploy.

```bash
./deployment/deploy.sh plan maas-enablement
```

```bash
./deployment/deploy.sh apply maas-enablement
```

If a first run stops after OpenShift AI has created `odh-dashboard-config`, the next plan offers the same handoff for it. Review it before that run’s synchronization can continue. The Application is already registered, so Argo CD then takes the resource over by itself, without waiting for `--take-over`.

## Verify

```bash
./deployment/deploy.sh validate --component platform-rhoai-operator
```

The [shared validation](../../../../deployment/README.md#validate) checks that the pinned build is installed and available and that the cluster serves `DataScienceCluster` and `DSCInitialization`. The [Subscription](operator/subscription.yaml) names both. This is what Core needs. No dashboard or model serving exists at this point.

```bash
./deployment/deploy.sh validate --component platform-rhoai-core
```

The same validation then checks that both resources of OpenShift AI are ready with every enabled component, among them the dashboard and the Kueue integration, and that the cluster serves the APIs that [DataScienceCluster](instance/data-science-cluster.yaml) names. `DSCInitialization` is ready only with its telemetry. Storage and GPU metrics are checked by [platform observability](../../cluster-configs/monitoring/README.md).

### After stage 10

The shared validation covers MaaS only as part of the ready `DataScienceCluster`. A person therefore follows [Red Hat’s verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation) once, before stage 11. On 2026-12-25 checks 1–9 passed at commit `48776b1`. For check 10 the owner found **MaaS governance** as `ai-admin`. The view of `ai-developer` is open.

1. MaaS is ready. *Expect* `True`. `AIGatewayReady` alone does not show that.

   ```bash
   oc get dsc default-dsc -o jsonpath='{.status.conditions[?(@.type=="ModelsAsAServiceReady")].status}{"\n"}'
   ```

2. Its APIs are installed. *Expect* `aitenants`, `maasauthpolicies`, `maasmodelrefs`, `maassubscriptions`, `maastenantconfigs` and `tenants`.

   ```bash
   oc get crd -o name | grep -E 'maas.opendatahub.io|aitenants'
   ```

3. The tenant is ready. *Expect* `True`, `Reconciled` and `redhat-ai-gateway-infra`.

   ```bash
   oc get maastenantconfigs.maas.opendatahub.io -n models-as-a-service
   ```

   ```bash
   oc get aitenants.maas.opendatahub.io models-as-a-service -n ai-tenants
   ```

   Read the warning as well. *Expect* only the one about [usage logs](#models-as-a-service).

   ```bash
   oc get maastenantconfigs.maas.opendatahub.io default-tenant -n models-as-a-service -o jsonpath='{.status.conditions[?(@.type=="Degraded")].message}{"\n"}'
   ```

4. `maas-api` started with its database. *Expect* it running without restarts.

   ```bash
   oc get pods -n redhat-ai-gateway-infra
   ```

5. The policies are enforced. *Expect* `True` for the gateway policies in `openshift-ingress`. An empty list or another value blocks stage 11. If `Kuadrant` then reports `MissingDependency`, Red Hat asks for a restart of the Connectivity Link Operator.

   ```bash
   oc get authpolicy,tokenratelimitpolicy -A -o jsonpath='{range .items[*]}{.metadata.namespace}{"\t"}{.metadata.name}{"\t"}{.status.conditions[?(@.type=="Enforced")].status}{"\n"}{end}'
   ```

6. Authorino kept its certificate. *Expect* `authorino-server-cert`. [Its Operator can drop this annotation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass), and API keys then fail with HTTP 500.

   ```bash
   oc get service authorino-authorino-authorization -n kuadrant-system -o jsonpath='{.metadata.annotations.service\.beta\.openshift\.io/serving-cert-secret-name}{"\n"}'
   ```

7. The Connectivity Link Operator has memory to spare. *Expect* well below its limit of 500 MiB. On 2026-12-25 it used 129 MiB before MaaS.

   ```bash
   oc adm top pods -n openshift-operators
   ```

8. Consumer access is closed. *Expect* `No resources found`, then `200` for the health page and `401` for the list of models without a login.

   ```bash
   oc get maassubscriptions,maasauthpolicies,maasmodelrefs -A
   ```

   ```bash
   maas="https://$(oc get route maas -n openshift-ingress -o jsonpath='{.spec.host}')"; for path in /maas-api/health /v1/models; do curl --silent --output /dev/null --write-out "%{http_code} $path\n" "$maas$path"; done
   ```

9. Qwen still answers on its own gateway. This needs the GPU.

   ```bash
   ./deployment/deploy.sh test --component platform-model-qwen3-8-27b
   ```

10. In the dashboard, `ai-admin` finds **Settings → MaaS governance** without subscriptions. `ai-developer` finds no MaaS model under **Gen AI studio → AI asset endpoints**.

On a fresh cluster on 2026-12-28, checks 1–9 passed at `f80bb57`, and the architect confirmed check 10.

### After stage 13

Check the Portal once per cluster. The first part needs no GPU. On the reference cluster, steps 1–4 and 7 passed on 2026-12-26, along with step 6 for `ai-admin`. On 2026-12-28, `ai-developer` saw no model or subscription before promotion. After promotion, the developer found Qwen, called it through **Developers**, saw only personal usage and revoked the key. See the [walkthrough evidence](../../../../demos/models-as-a-service/README.md#profile-acceptance). On a [fresh cluster](../../../../demos/models-as-a-service/README.md#fresh-environment) on 2026-12-28, steps 1–4, 8 and 9 passed, the last with HTTP 403. For step 5, `ai-developer` found Qwen with **Developers**. In step 6, **My Usage** agreed with the gateway for `ai-developer`. `ai-admin` saw an empty **My Usage** in the Portal, and in the dashboard under **Usage** both accounts that had sent requests.

1. The Portal is available. *Expect* `True`. The shared validation covers it only as a part of the ready `DataScienceCluster`.

   ```bash
   oc get dsc default-dsc -o jsonpath='{.status.conditions[?(@.type=="MaaSPortalAvailable")].status}{"\n"}'
   ```

2. Its pod runs and its route is accepted.

   ```bash
   oc get deployment,httproute maas-portal -n redhat-ods-applications
   ```

3. **Login** — Open `/maas-portal/` at the address of the dashboard in a private window. *Expect* the usual login first, then the Portal. Without a login, no page and no data.
4. **`ai-admin`** — *Expect* the subscriptions of the evaluators, as far as their models are ready. While Qwen is stopped, only **External model evaluators** with GPT-6 Luna appears. The form for a key then offers this subscription. Create none for this check.
5. **`ai-developer`** — *Expect* Qwen with the subscription **Developers** and nothing else. If another model or subscription appears, stop and report it. While Git grants developers no access, as before the promotion on 2026-12-28, *expect* no model, no subscription and no **Model access**.
6. **Usage** — As `ai-developer`, *expect* **My Usage** at most, in the Portal and in the dashboard, and no record of anyone else. If one appears, stop and report it. As `ai-admin`, *expect* only own records in the Portal, and all users in the dashboard under **Usage**.
7. **The dashboard still works** — *Expect* the pages of the dashboard and its login as before.

With a running Qwen, also as `ai-developer`:

8. Find Qwen with its address and model ID, create a key, send one request to `/v1/chat/completions`, and find it under **My Usage**.
9. Revoke the key, wait 90 seconds and send the request again. The [functional test](../../../../deployment/tests/functional/platform-maas.sh) expects HTTP 401 or 403. Both clusters returned 403. An earlier request can still be answered from the cache of the gateway.

The [walkthrough](../../../../demos/models-as-a-service/README.md#step-7--discover-and-consume-ai-as-a-service) shows the same to an audience.

## Operations

- **Restart** — Run the verification. Exit code 2 usually means that pods are still starting. Several controllers can need ten minutes.
- **Tracing after a first installation** — Gen AI Studio looks for the collector and MLflow only when it starts, and it starts before both exist. Its log then says `trace route management disabled`, and no trace reaches MLflow. Red Hat does not document this. It comes from the 3.6 source and the log of the reference cluster. On a fresh cluster on 2026-12-28 the service started 24 minutes before MLflow existed and needed the restart again. After stage 07, look for that line:

  ```bash
  oc logs deployment/gen-ai-ui -n redhat-ods-applications | grep 'trace route management disabled'
  ```

  If it is there, restart the service once, which briefly interrupts Gen AI Studio. If not, leave it alone:

  ```bash
  oc rollout restart deployment/gen-ai-ui -n redhat-ods-applications
  ```

- **Change a feature** — Edit its directory. Setting a component to `Removed` can delete its workloads, so review the data first.
- **Turn MaaS off again** — Before stage 11 nothing depends on it. After owner approval, set `modelsAsAService` in [overlays/maas](overlays/maas/data-science-cluster.yaml) to `Removed`, publish it and wait until the workloads in `redhat-ai-gateway-infra` are gone. Then do the same for `aigateway`. By the [3.6 source](https://github.com/red-hat-data-services/ai-gateway-operator/blob/rhoai-3.6/internal/controller/aigateway/aigateway_infra_rbac.go), OpenShift AI keeps that namespace and the database Secret. This is untested.
- **Turn the MaaS Portal off again** — Set `maasPortal` in [overlays/maas-usage](overlays/maas-usage/data-science-cluster.yaml) to `Removed` and publish it. By the [3.6 source](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/docs/maas-portal.md), OpenShift AI then deletes the Portal with its route and rights. Models, subscriptions, keys and usage records belong to MaaS and stay, and the dashboard still shows and revokes keys. This is untested.
- **Upgrade** — Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md) and the rows below. Change `startingCSV` in [subscription.yaml](operator/subscription.yaml), publish it, then deploy with approval for the new build. OpenShift AI keeps the previous selection, so compare new and removed fields. Check whether it brings its own [permission for monitoring resources](#core).

## Recovery and removal

An interrupted deployment continues with the same command. If the build fails, inspect its CSV and InstallPlan before changing anything.

A synchronization that waits for `DataScienceCluster` stays bound to its commit, so publishing a correction does not reach it. The deployment then stops with `did not sync commit`. After owner approval, publish the correction, review the handoff above and end the running operation once with **Terminate** in Argo CD. Argo CD then starts one for the new commit by itself, which worked on 2026-12-25. Deploy the stage again to verify it.

To return `default-dsci` to its earlier state, restore the values that the plan listed.

Argo CD never prunes or deletes the three resources. Removing them uninstalls OpenShift AI’s components, so it needs owner approval and a decision about every consumer’s data.

Removing the Operator also needs owner approval. Follow Red Hat’s procedure in the rows below. Deleting an Application leaves everything running, because Applications have no finalizer.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-23

The Operator supplies the APIs. Core is the sole GitOps owner of `DSCInitialization`, `DataScienceCluster` (DSC) and `OdhDashboardConfig`. Keep feature activation here and service configuration with the consumers. [Ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0012](../../../../docs/decisions/0012-modular-component-and-deployment-contract.md) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

The [readiness gates](../../ARCHITECTURE.md#readiness-gates) make Core wait for the Connectivity Link and Kueue Operators. Verify controller integration here and perform final Kuadrant and enforcement checks on the MaaS path.

**Target** — [versions.yaml](../../../../versions.yaml) selects OpenShift AI 3.6 on `stable-3.6`. On 2026-12-23 the reference cluster’s catalog offered 3.6.0, and Red Hat’s [support matrix](https://access.redhat.com/kb/rhoai-supported-configs) listed OpenShift 5.0 for this release. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-09-17 with no Extended Update Support. Next support deadline 2027-09-17. Git pins `rhods-operator.3.6.0`, with manual approval of each build. The reference cluster runs that build.

### Operator settings

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Installation | [CLI installation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_the_openshift_ai_operator) | Check dynamically provisioned default storage, namespace, OperatorGroup and Subscription before installing. | Live, 2026-12-24. The CSV succeeded, three Operator pods run and both APIs are served. | Aligned |
| Upgrade policy | [Update channels](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-understanding_update_channels) | Select a supported channel and approval mode for the maintenance window. A starting CSV alone cannot define the upgrade policy. | Compare the installed CSV, available upgrade path and support deadline. | Pending |
| 3.5 → 3.6 | [Pre-upgrade assessment](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Run the documented `rhai-cli upgrade-readiness` assessment for this path. Resolve any remaining DSC v1 storage before upgrade. | Retain the assessment result and removal or migration evidence. | Pending |
| Version evidence | [Installed components](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-viewing_installed_components) | Capture the dashboard component inventory and its upstream versions separately from the Operator version. | Compare the reported versions with the supported product combination. | Pending |
| Retirement | [Uninstallation effects](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-understanding_the_uninstallation_process) | Inventory Operator-managed namespaces and workloads separately from user projects and retained CRDs. | Confirm backups, affected profiles and the approved retention plan before removal. | Pending |
| Removal | [Uninstall OpenShift AI](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-uninstalling_openshift_ai_self_managed) | Red Hat recommends the CLI for removal. Coordinate GitOps reconciliation and owner-approved data retention before following the procedure. | Check retained resources and other consumers afterward. | Pending |

### Core settings

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Project tools | [Component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) and [Argo Workflows](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-configuring_pipelines_with_your_own_argo_workflows_instance) | [Stage 03](overlays/project-tools/data-science-cluster.yaml) uses the bundled controller and default workbench configuration. | 2026-12-25, OpenShift 5.0.5 and OpenShift AI 3.6.0. CPU profile and default `gp3-csi` present. No other Workflows installation found before the rollout. Workbenches, AI Pipelines and the bundled Workflows resources report ready. Verify project creation flows. | Pending |
| AI hub and Studio | [Dashboard options](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) and [3.6 release notes](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | [Stage 07](overlays/ai-hub/) includes the Skills and Data registries, the [MCP Catalog and Registry](#mcp-servers) with discovery, the [previews of 2026-12-26](#capability-maturity-and-defaults) and DRA selection. The MaaS pages and inference priority follow in stage 10. | 2026-12-25, dashboard fields and v3 Data Registry setting checked against installed schemas. Verify registry access, visible controls and permissions separately. | Pending |
| OGX Operator | [Activation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-activate_and_deploy_ogx_server) and [component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) | **Deviation OGX-1.** `spec.components.ogx.managementState: Managed` in [stage 07](overlays/ai-hub/data-science-cluster.yaml), without the Service Mesh 3 Operator. | Live, 2026-12-25. The DSC reports `OGXReady=True` and both controllers run without the Service Mesh 3 Operator. A Playground started in about two minutes and Qwen answered `ai-admin`. Deleting it removed its server, database, network policies and volume. Qwen kept running. | Pending |
| Kueue activation | [Management states](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/administer-managing_workloads_with_kueue) | After the external Operator is available, set `spec.components.kueue.managementState` to `Unmanaged` and `autoCreateQueues` to `false`. | Live, 2026-12-24. The integration is active, and OpenShift AI created the only Kueue instance. On 2026-12-25 it [admitted the first model](../../cluster-configs/gpu-quotas/README.md). | Aligned |
| DSC API | [Component mapping, v2 to v3](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Prefer `datasciencecluster.opendatahub.io/v3` for new 3.6 GitOps configuration. Review `dashboard.standard`, `aiHub` and changed status conditions. v2 remains served but deprecated. | Live, 2026-12-24. The installed 3.6.0 build accepts the v3 resource. Compare the status conditions once Core is ready. | Pending |
| Installation | [Component installation](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-installing_openshift_ai_components_using_cli) | The CLI example uses v2. Reconcile examples with the release notes before adopting them. | Verify the DSC Ready phase and component conditions independently of dashboard availability. | Pending |
| MaaS activation | [Enable MaaS](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_enable_mass) and [verification](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-verify_maas_installation) | [Stage 10](overlays/maas/) sets both `aigateway` states and three dashboard flags. Red Hat’s procedure also names `externalModels`, but its [dashboard reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-dashboard_configuration_reference) and the installed schema freeze that field. | Live, 2026-12-25 at `48776b1`. MaaS and its tenant are ready, both default policies are enforced, and no subscription, authorization policy or model exists. All ten checks of Qwen passed on its own gateway. The owner found **MaaS governance** as `ai-admin`. Verify the view of `ai-developer`. | Pending |
| MaaS Portal | [Access through governed endpoints](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-access_models_with_maas), [usage for OpenShift accounts](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-review_your_maas_usage) and [the v3 field](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | `spec.components.dashboard.maasPortal.managementState: Managed` in [stage 13](overlays/maas-usage/data-science-cluster.yaml). Red Hat documents the use, but no procedure to enable it. Route, login and removal come from the [source](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/docs/maas-portal.md). | [After stage 13](#after-stage-13) | Passed for `ai-admin` on 2026-12-26 and `ai-developer` on 2026-12-28, including key use and revocation. Portal removal remains untested. |
| MaaS migration | [MaaS configuration](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_enable_mass) | Use `aigateway.modelsAsAService` for fresh 3.5+ installations. On upgrades, review legacy `kserve.modelsAsService` before removal. After setting the legacy state to `Removed`, that path cannot be re-enabled. | Check API version and enabled components before and after the migration. | Pending |
| Serving | [llm-d prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-deploying_models_using_distributed_inference) | For the documented deployment path check OpenShift 4.20+, Gateway API and absence of Service Mesh v2. Check multi-node requirements against the actual topology. | Live, 2026-12-25. The gateway was ready and enforced authentication, and the [first model](../../models/qwen3-8-27b/README.md#verify) runs behind it. | Aligned |
| Leader Worker Set | [Component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) | Not installed. The requirements list includes it, and the deployment chapter needs it only when one model server spans more than 8 accelerators. Our model uses one GPU, so the owner [deferred it](../../../../BACKLOG.md#platform-ordering) in Task 005. | Confirm that serving reports no missing requirement. | Pending |
| Upgrade | [Post-upgrade component status](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-updating_installation_status_of_openshift_ai_components_using_web_console) | Upgrades retain the prior component selection. Review new and removed fields explicitly. | Compare enabled components and observed versions with the intended Git revision. | Pending |

## Limitations

- **OGX-1, approved by the owner on 2026-12-25** — Red Hat’s [component requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/install-component_requirements_for_openshift_ai_self_managed) list the Service Mesh 3 Operator for OGX and RAG workloads. The guides to [activate OGX](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-activate_and_deploy_ogx_server) and to [set up a Playground](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-set_up_a_playground) do not mention it. We leave it out. OpenShift already [runs a control plane based on Service Mesh](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/networking-enable_gateway_api_ingress_operator) for the gateways, and neither the source of the OGX Operator nor a Playground names a mesh resource. A second installation would add an Operator to maintain beside the one that OpenShift manages. It affects both profiles. The risk is that Red Hat Support asks for the Operator, or that an OGX feature we do not use needs it. The Playground on the reference cluster is the test, and it passed on 2026-12-25. If a later release fails because of the mesh, turn OGX off again or install `servicemeshoperator3` with owner approval. Review at every OpenShift AI upgrade.
- Git does not describe the objects that the Operator creates by itself. Core took over `default-dsci` on 2026-12-24 with the eight telemetry settings that the plan had listed.
- The checks of the Operator cover installation only.
- **Infrastructure → Workloads** is a [Technology Preview](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes). In a project without workloads it reports **Unable to load workloads**. By its [source](https://github.com/red-hat-data-services/odh-dashboard/tree/rhoai-3.6/packages/gpuaas) it also asks for training and Ray jobs, whose components are off, and shows an error if any request fails and nothing is listed. Its own setting would hide the whole page.
- Four `TargetDown` alerts name the operators of Feature Store, the model registry, TrustyAI and model serving. Seen on 2026-12-25 with 3.6.0: Prometheus calls them by IP address, but their certificates carry only service names. Their metrics are missing and the services themselves work. OpenShift AI creates these monitors, so we change nothing. Check again at the next upgrade.
- `odh-dashboard-config` is created by OpenShift AI and then managed by Argo CD. Argo CD took it over on 2026-12-25 and kept the settings that only the product has. OpenShift AI marks it as unmanaged and leaves changes alone. Confirm that after its next restart or upgrade.
