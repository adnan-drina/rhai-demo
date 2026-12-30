# Enterprise AI Platform

This is the protected architecture of the Platform: what it consists of, which product capabilities it adopts, who owns what, in which order it is deployed and when it is ready. It is the only source for these subjects under [ADR 0013](../../docs/decisions/0013-protected-platform-architecture.md). Every change needs explicit [owner approval](../../docs/README.md#who-decides). It names no product versions. Those are in the manifests of each component, and its README holds the configuration and evidence.

## Architecture overview

> The Enterprise AI Platform delivers governed model inference out of the box and provides a shared foundation for independently deployable enterprise AI solutions.

[ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md) sets the scope of the Platform. Its two [profiles](#deployment-profiles-and-stages) are mandatory and come before every [solution](../README.md#solutions). The external models of stage 11 belong to it too, and each environment chooses them. Nothing here may depend on a solution or a demo. [Bootstrap](../../deployment/bootstrap/README.md) comes first and is no component of the Platform.

- **One model deployment, two profiles.** The Foundation runs a private model that only administrators and automated checks can call. Models-as-a-Service (MaaS) then opens the same model to approved users.
- **One route for consumers.** All consumers use MaaS, for private and external models alike.
- **One owner for each resource.** Every component is one Argo CD Application, and only its owner writes to a shared resource.

### Private model serving

Private models use `LLMInferenceService` (llm-d) from the first deployment.

1. **Foundation.** The model uses the gateway `openshift-ai-inference`, which is reachable only inside the cluster. Connectivity Link checks each token and requires permission to read that one `LLMInferenceService`. Administrators and a dedicated service account for automated checks have it. Developers do not. The Playground uses the same gateway with the token of the person who is signed in, so it adds no route, no shared credential and no permission. Administrators use it to verify operation, within the exception of [ADR 0003](../../docs/decisions/0003-governed-model-access.md#decision).
2. **Models-as-a-Service.** After MaaS passes its checks, the model’s gateway reference changes to `maas-default-gateway`. `platform-model-publication` then publishes it to the approved audience. The model is not redeployed. An authorized developer creates a Playground in `demo-sandbox` and uses it through a subscription.

The first gateway is never a consumer route. The change between the two is controlled:

- **Transition** — The new gateway reference and restricted access for evaluators and the check account arrive together, so the model never becomes unverifiable.
- **Validation follows the active route** — The functional test of a model uses the gateway that its `LLMInferenceService` names. After the change it must also show that the first gateway answers nobody for this model, not even the account that it admitted before. Both profiles stay verifiable before, during and after the change, and after a return.
- **Rollback** — Restoring the earlier reference brings back the Foundation access. This is tested before any consumer gets access.
- **Metering** — Consumers reach an inference endpoint only once its tokens are proven to count, within the [exceptions of ADR 0003](../../docs/decisions/0003-governed-model-access.md#exceptions-for-uncounted-usage). Private models therefore offer `/v1/chat/completions` only.

## Environment and infrastructure

[ADR 0016](../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md) defines the handoff for [rhdp-aws](../../deployment/environments/rhdp-aws/README.md).

| Responsible | Provides |
| --- | --- |
| RHDP | The OpenShift cluster, its base nodes, the supplied administrator and identity sources, and cert-manager. Discover them before bootstrap and preserve them. |
| [Bootstrap](../../deployment/bootstrap/README.md) | OpenShift GitOps. It must be able to reconcile Applications before any component starts. |
| Platform | Additional GPU workers, object storage and demo access |
| [AI Ops](../solutions/ai-ops/README.md) | The complete OpenShift Lightspeed lifecycle, under [ADR 0021](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md). Its readiness is separate from that of the Platform. |

**Storage** — Consumers own their ObjectBucketClaims on the shared object storage. Ordinary volumes use the cluster’s EBS storage class `gp3-csi`. MLflow, the model registry, EvalHub and MaaS each own a separate PostgreSQL instance, so one can be recovered without the others.

**Public entry** — The service of the MaaS gateway stays inside the cluster. One Route on the existing router of OpenShift is its only public entry. The gateway of the Foundation never gets one. The MaaS Portal adds no entry. It shares the address and the login of the OpenShift AI dashboard.

## Deployment profiles and stages

Two profiles share one inventory. Together they are the complete Platform.

| Profile | Prerequisites | Scope and handoff |
| --- | --- | --- |
| `openshift-ai-foundation`, stages 01–06 | Environment preflight and GitOps bootstrap | 17 components from GPU infrastructure to the first private model, including storage, identity, scheduling, MLflow, observability, the model registry, evaluation and Gen AI Studio. Administrators find the model as an AI asset endpoint and can create a Playground for it. Only they and automated checks can call it. |
| `models-as-a-service`, stages 07–10 | `openshift-ai-foundation`, with its functional tests passed on a running GPU | MaaS including its database, the publication of private models, usage dashboards, the MaaS Portal as the main entry for consumers, and shared MCP services for assistants. It extends Core and reuses the OGX Operator and the model deployment of the Foundation. Developers use the Playground with a subscription. [Qualification for the intended use](models/README.md#model-lifecycle) and human approval come before any consumer gets access. |

Stage 11 extends the Platform with models of external providers. It is optional, belongs to no profile, needs no GPU, and the acceptance of a profile never waits for it. It does not depend on the shared MCP services, nor they on it. An assistant that uses those [belongs to a solution](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#shared-tools-and-human-approval).

### Deployment stages

Until 2026-12-28 there were 15 stages. Commits of that time use their numbers, and the guides use the present ones.

[One ApplicationSet](argocd/base/applicationset.yaml) generates the Application of every component. Its [stages](../../docs/decisions/0012-modular-component-and-deployment-contract.md#composition-and-profiles) are cumulative Kustomize overlays. Start a stage only when the components of the earlier ones are [deployed](../../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness), also when it is selected alone.

| Stage | Adds or changes | Components |
| --- | --- | --- |
| [01-operators-and-infrastructure](argocd/overlays/01-operators-and-infrastructure/applications.yaml) | OpenShift AI Operator, observability Operators, Connectivity Link with its gateways, Kueue Operator, Node Feature Discovery, object storage, GPU workers | `platform-rhoai-operator`, `platform-observability-operators`, `platform-maas-operators`, `platform-kueue`, `platform-node-feature-discovery`, `platform-object-storage`, `platform-gpu-workers` |
| [02-openshift-ai](argocd/overlays/02-openshift-ai/applications.yaml) | OpenShift AI Core with Workbenches and AI Pipelines, NVIDIA GPU Operator | `platform-rhoai-core`, `platform-nvidia-gpu-operator` |
| [03-projects-and-data-services](argocd/overlays/03-projects-and-data-services/applications.yaml) | Users, groups and projects, the buckets of `demo-sandbox` with their connections, observability, MLflow | `platform-access`, `platform-observability`, `platform-mlflow` |
| [04-platform-services](argocd/overlays/04-platform-services/applications.yaml) | GPU quotas, model registry, EvalHub, and Gen AI Studio with the OGX Operator as part of Core | `platform-gpu-quotas`, `platform-model-registry`, `platform-evaluation`, `platform-rhoai-core` |
| [05-private-inference](argocd/overlays/05-private-inference/applications.yaml) | Inference services, with the proof that the gateway enforces authentication | `platform-inference-services` |
| [06-openshift-ai-foundation](argocd/overlays/06-openshift-ai-foundation/applications.yaml) | First private model. Completes the Foundation. | `platform-model-qwen3-8-27b` |
| [07-maas-infrastructure](argocd/overlays/07-maas-infrastructure/applications.yaml) | MaaS gateway with its public Route and TLS. PostgreSQL, its credentials, and the infrastructure namespace with the database Secret. Loki Operator, and the bucket for usage logs with its credentials. | `platform-maas-operators` for the gateway, Route and TLS, `platform-observability-operators` for Loki and its bucket, `platform-maas` for the rest |
| [08-maas-enablement](argocd/overlays/08-maas-enablement/applications.yaml) | Activation of MaaS and its dashboard pages. OpenShift AI then creates the shared policies of the gateway. | `platform-rhoai-core` alone |
| [09-maas-services](argocd/overlays/09-maas-services/applications.yaml) | Usage records of each request, the usage dashboards and the MaaS Portal. Shared MCP servers for OpenShift and the MCP Gateway for assistants. | `platform-rhoai-core` for usage logs in `DSCInitialization`, the telemetry of the tenant and the Portal in `DataScienceCluster`, `platform-mcp-servers` |
| [10-models-as-a-service](argocd/overlays/10-models-as-a-service/applications.yaml) | [Publication](#publication-of-a-model) of the model for the audiences that Git holds. Completes the profile. | `platform-model-publication`, `platform-model-qwen3-8-27b` for its own gateway reference, and `platform-access` for the label that lets private models use the MaaS gateway |
| [11-external-models](argocd/overlays/11-external-models/applications.yaml) | Approved models of external providers. Optional. | `platform-external-models` |

- **A stage can change a component without adding one.** The component stays the owner and selects another overlay. In stage 07 `platform-observability-operators` adds Loki, which nothing needs before MaaS.
- **No order inside a stage.** Argo CD reconciles the Applications of a stage independently. A step that needs another one’s result checks for it, or belongs in a later stage.
- **Activation comes first.** Core brings the MaaS controllers and their APIs in stage 08. Whatever depends on them comes after that.
- **The database Secret comes before activation.** MaaS does not become ready without it. `platform-maas` creates it in stage 07 in `redhat-ai-gateway-infra`, so `maas-api` needs no restart. PostgreSQL has a separate namespace, because uninstalling OpenShift AI deletes this one.
- **The publication comes last.** Usage logs, limits and the Portal are ready before the first consumer can call a model.

#### Publication of a model

Stage 10 gives access to the audiences that Git holds at the deployed revision. Two cases differ in what Git may hold:

| Case | Audience in Git | What comes first |
| --- | --- | --- |
| **A new candidate**, a new revision or a material change of the configuration | Evaluators and automated checks only | Proven enforcement and restricted qualification, then human approval. Consumer access follows as a separate change after stage 10. |
| **An approved model deployed again**, for example on a fresh environment | The approved audience, together with the approved revision and configuration | The [readiness gates](#readiness-gates) of the environment. The approval stays valid, so no new qualification is needed. |

[ADR 0003](../../docs/decisions/0003-governed-model-access.md#qualification-and-promotion) says what an approval covers. The present Git state is the second case: Qwen, with its [approved audience](models/model-publication/README.md#architecture).

## Component inventory and ownership

A complete deployment includes every component of the selected profile. The key identifies a node of the [graph](#dependency-graph). The component ID is also the name of the Argo CD Application. Paths are relative to `gitops/platform/` and lead to the guide of the component. A stage may replace a path with one of the component’s overlays. See [ADR 0020](../../docs/decisions/0020-repository-layout-and-component-ownership.md).

| Key | Component ID | Path | Responsibility |
| --- | --- | --- | --- |
| | **Foundation** | | |
| RHOAI | `platform-rhoai-operator` | [`components/openshift-ai/operator`](components/openshift-ai/README.md) | OpenShift AI Operator and APIs |
| OBSOP | `platform-observability-operators` | [`components/observability-operators/operator`](components/observability-operators/README.md) | Monitoring Operators, including Cluster Observability Operator, and from stage 07 on the Loki Operator with the bucket for usage logs |
| MAASOPS | `platform-maas-operators` | [`components/redhat-connectivity-link/aggregate`](components/redhat-connectivity-link/README.md) | Connectivity Link, Kuadrant, Authorino TLS and the gateways for models |
| KUEUE | `platform-kueue` | [`components/redhat-build-of-kueue/operator`](components/redhat-build-of-kueue/README.md) | Red Hat build of Kueue Operator and admission service checks |
| WORKERS | `platform-gpu-workers` | [`cluster-configs/gpu-workers/instance`](cluster-configs/gpu-workers/README.md) | Additional GPU workers, separate from the base workers |
| NFD | `platform-node-feature-discovery` | [`components/nfd/aggregate`](components/nfd/README.md) | Node Feature Discovery and hardware labels |
| STORE | `platform-object-storage` | [`components/openshift-data-foundation/aggregate`](components/openshift-data-foundation/README.md) | OpenShift Data Foundation with a standalone Multicloud Object Gateway for S3 buckets |
| NVIDIA | `platform-nvidia-gpu-operator` | [`components/gpu-operator-certified/aggregate`](components/gpu-operator-certified/README.md) | GPU drivers, device plugin and telemetry |
| CORE | `platform-rhoai-core` | [`components/openshift-ai/instance`](components/openshift-ai/README.md) | Shared OpenShift AI resources, Kueue integration, serving controllers, Gen AI Studio, and the OGX and MCP Lifecycle Operators |
| ACCESS | `platform-access` | [`cluster-configs/users-and-projects/instance`](cluster-configs/users-and-projects/README.md) | Demo users, groups, projects and persona permissions, and the buckets and storage connections of `demo-sandbox` |
| OBS | `platform-observability` | [`cluster-configs/monitoring/instance`](cluster-configs/monitoring/README.md) | Platform, user workload and GPU monitoring |
| QUOTAS | `platform-gpu-quotas` | [`cluster-configs/gpu-quotas/instance`](cluster-configs/gpu-quotas/README.md) | GPU resource flavors, queues and quotas |
| ML | `platform-mlflow` | [`components/mlflow/instance`](components/mlflow/README.md) | MLflow instances, tracking configuration and artifact connections |
| REG | `platform-model-registry` | [`components/model-registry/instance`](components/model-registry/README.md) | Central model registry with its database, access and registered models |
| EVAL | `platform-evaluation` | [`components/evalhub/instance`](components/evalhub/README.md) | EvalHub with its database, evaluation project, tools and collections |
| INFER | `platform-inference-services` | [`cluster-configs/hardware-profiles/instance`](cluster-configs/hardware-profiles/README.md) | Hardware profiles, runtime settings and checks that the inference gateway enforces authentication |
| QWEN | `platform-model-qwen3-8-27b` | [`models/qwen3-8-27b/instance`](models/qwen3-8-27b/README.md) | First private model, deployed with llm-d |
| | **Models-as-a-Service** | | |
| MAAS | `platform-maas` | [`components/models-as-a-service`](components/models-as-a-service/README.md) | PostgreSQL for MaaS with its credentials and retained data, and the database Secret. Its functional test proves the shared access rules, limits and usage counters. |
| PUB | `platform-model-publication` | [`models/model-publication`](models/model-publication/README.md) | Publication of approved private models to their audience through MaaS |
| MCP | `platform-mcp-servers` | [`components/openshift-mcp-servers/instance`](components/openshift-mcp-servers/README.md) | Shared MCP servers for OpenShift, their permissions and their entries in the MCP registry, and the MCP Gateway for assistants |
| | **Optional** | | |
| EXT | `platform-external-models` | [`models/external-models/instance`](models/external-models/README.md) | Approved external providers and models, their credentials and their publication through MaaS |

### Shared resource ownership

| Sole GitOps owner | Scope |
| --- | --- |
| `platform-rhoai-core` | `DSCInitialization` including shared telemetry settings, `DataScienceCluster` including Kueue integration, serving, MLflow Operator, OGX Operator, MCP Lifecycle Operator, AI Gateway and MaaS enablement with the telemetry of the MaaS tenant, and `OdhDashboardConfig` including dashboard flags. Also OpenShift AI’s other platform-wide settings, such as `Auth`, if they are ever set. Also the permission that lets OpenShift AI write its monitoring resources in `redhat-ods-monitoring`. |
| `platform-mlflow` | MLflow instance resources and references to tracking and artifact stores |
| `platform-maas-operators` | Connectivity Link installation, Kuadrant configuration, the gateways for models, the Route of the MaaS gateway and TLS prerequisites. On the default ingress controller of OpenShift only how long its load balancer keeps a silent connection. |
| `platform-model-qwen3-8-27b` | Its `LLMInferenceService`, including the gateway that it uses. Each further private model gets its own component. |
| `platform-maas` | PostgreSQL for MaaS, its credentials and connection binding, and the namespace `redhat-ai-gateway-infra`. The shared policies on the MaaS gateway belong to OpenShift AI, which creates them when Core activates MaaS. |
| `platform-model-publication` | MaaS references, access policies and subscriptions for private models |
| `platform-external-models` | External providers and models, with their MaaS references, access policies and subscriptions. Also the Role and RoleBinding `rhai-demo-model-inspector` in `external-models`, because the owner of a project decides who may look into it. |
| `platform-mcp-servers` | The Gateway `mcp-gateway` in `openshift-ingress` with its policy, the MCP Gateway extension, the virtual servers and the `MCPServer` resources in `mcp-servers`, the Roles and RoleBindings `rhai-demo-model-inspector` in `private-models` and `models-as-a-service`, and the registry entries of the servers for Gen AI Studio. The MCP Lifecycle Operator creates and owns the routes and registrations at the gateway. MLflow itself stays with `platform-mlflow`. |

Other Applications and scripts may read these shared resources. They must never render, patch or take ownership of them. A capability that needs a change to the shared OpenShift AI resources makes it inside Core, through an [overlay of Core](../README.md#change-a-component-in-a-later-stage). `platform-maas` never changes `DataScienceCluster`. Leave controller-generated resources and status with their controllers.

**Takeovers** — OpenShift AI creates `DSCInitialization/default-dsci` and `OdhDashboardConfig/odh-dashboard-config` itself. Core may take over exactly these two in place, only while nothing else owns them. An approved revision covers this. OpenShift creates `IngressController/default`. `platform-maas-operators` may set [the timeout of its load balancer](components/redhat-connectivity-link/README.md#architecture) there under the same conditions, and nothing else. No component may adopt any other existing resource.

**Playgrounds** — A Playground belongs to its project, and a person creates it in the dashboard. OpenShift AI then adds an `OGXServer` and a PostgreSQL to that project. Neither is in Git or has a GitOps owner. Deleting the Playground removes both.

## Product capabilities

Every significant product capability is consciously adopted, deferred or excluded. A release review [reopens these decisions](../../CONTRIBUTING.md#compare-capabilities) as products change.

| Decision | Meaning |
| --- | --- |
| **Adopt** | Approved for implementation |
| **Review** | Requires an owner decision |
| **Defer** | Relevant but intended for later |
| **Exclude** | Deliberately outside our scope |

Only the owner changes a decision. A product default, a running feature or a new support status decides nothing, so a capability under **Review** can already be visible. The owner approves each Technology Preview for this demonstration by name. A Developer Preview stays off until the owner approves it separately.

**Approved is not the same as enabled.** These tables say only what is approved. The guides linked in each group say how it is configured, how mature it is, whether it is enabled and what was verified. For OpenShift AI, [one table](components/openshift-ai/README.md#capability-maturity-and-defaults) shows that at a glance. The [backlog](../../docs/BACKLOG.md#component-deployment) lists what is adopted but not implemented.

### AI Hub and registries

*Configured in* [Model Catalog and registry](components/model-registry/README.md#architecture) · [dashboard features](components/openshift-ai/README.md#dashboard-features)

| Capability | Decision | Rationale |
| --- | --- | --- |
| Model Catalog | Adopt | Starting point for choosing a model |
| Model Registry | Adopt | Governed model lifecycle |
| Skill Registry | Adopt | Reusable skills for agents, in one governed place |
| Capability tags and tool calling information | Adopt | Choose a model by what it can do |

### Model serving and inference

*Configured in* [hardware profiles and inference](cluster-configs/hardware-profiles/README.md#architecture) · [first private model](models/qwen3-8-27b/README.md#architecture)

| Capability | Decision | Rationale |
| --- | --- | --- |
| Private inference with KServe and llm-d | Adopt | One model deployment for both profiles |
| Speculative decoding with MTP | Adopt | Could make the private model faster. The owner approved a test in an [operating window](../../docs/decisions/0016-demo-environment-ownership-and-lifecycle.md#operating-window) on 2026-12-30. It stays on only if the owner approves the results, because Red Hat has not validated it with tool calling. |
| Other inference optimization, such as caching | Defer | Follows the measured baseline, one setting at a time |
| Serving across several nodes, including Leader Worker Set | Defer | The first model needs one GPU |
| Embedding and reranking models | Defer | Needed by Enterprise Data, through MaaS |
| YAML preview and llm-d topology in the deployment wizard | Adopt | Show what a deployment consists of. Our models still come from Git. |
| Runtime library | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities) |
| Autoscaling with the load, and to zero | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities). One replica is enough so far. |
| Shared model cache | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities) |
| Batch inference, and confidential serving | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities). No use case agreed. |
| NVIDIA NIM and its dashboard options | Exclude | Another serving stack with its own license |
| Multimodal inference, such as image and speech models | Review | No use case agreed |
| Predictive models with their bias and drift monitoring | Exclude | [Generative AI focus](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#project-scope) |

### Models-as-a-Service

*Configured in* [activation](components/openshift-ai/README.md#models-as-a-service) · [shared policies](components/models-as-a-service/README.md#architecture) · [gateway](components/redhat-connectivity-link/README.md#architecture) · [private models](models/model-publication/README.md) · [external models](models/external-models/README.md#architecture) · [usage dashboards](components/openshift-ai/README.md#usage-dashboards) · [MaaS Portal](components/openshift-ai/README.md#maas-portal)

| Capability | Decision | Rationale |
| --- | --- | --- |
| Authorization, subscriptions, API keys and token limits | Adopt | Governed access for every consumer |
| Praxis ExtProc | Adopt | Processes every request at the gateway. The product runs it as a part of MaaS. |
| Inference priority | Adopt | Decides which waiting request the model answers first. It reserves no capacity. |
| External inference | Adopt | Governed access to OpenAI, Anthropic and NVIDIA. Evaluators only, until its [accounting limits](models/external-models/README.md#limitations) are resolved or accepted. |
| Usage dashboards based on request logs | Adopt | Usage by user, subscription and model |
| Usage dashboards based on metrics only | Exclude | Replaced by the request logs |
| API formats beyond Chat Completions | Defer | Only once their tokens are proven to count |
| MaaS Portal | Adopt | The main place where consumers find models, subscriptions, keys and their own usage. A Technology Preview, approved by the owner on 2026-12-26. |
| Dashboard page for own subscriptions | Defer | The Portal has one of its own |
| Managing external providers in the dashboard | Exclude | The page serves to look at them. Git owns their configuration. |
| Models without llm-d behind MaaS | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities). Our model uses llm-d. |
| Several tenants | Review | One tenant is enough so far |
| External identity providers | Review | OpenShift accounts are enough so far |
| Access across clusters | Review | Belongs to the hybrid comparison |

### Gen AI Studio

*Configured in* [Gen AI Studio](components/openshift-ai/README.md#gen-ai-studio)

| Capability | Decision | Rationale |
| --- | --- | --- |
| AI asset endpoints | Adopt | Users find the models that they may call |
| Playground, with the OGX Operator behind it | Adopt | Try a model without code |
| Prompt management with the MLflow registry | Adopt | Versioned prompts |
| Tracing of a Playground | Adopt | Show what happened in a request |
| Prompt library for all projects | Adopt | Reuse approved prompts. No [project holds it](components/openshift-ai/README.md#gen-ai-studio) yet, because that choice grants access. The owner selects one when a demonstration needs it. |
| Documents and images as attachments | Adopt | Ask about a file. Approved demonstration data and the private model only. |
| Audio as an attachment | Review | No use case agreed |
| Inline RAG with files in one Playground | Adopt | Shows how trusted information improves an answer |
| Shared knowledge sources and external vector stores | Defer | Enterprise retrieval belongs to Enterprise Data |
| Custom endpoints outside MaaS | Exclude | [All consumers use MaaS](../../docs/decisions/0003-governed-model-access.md) |

### MCP and agent capabilities

*Configured in* [lifecycle, catalog and registry](components/openshift-ai/README.md#mcp-servers) · [shared servers](components/openshift-mcp-servers/README.md#architecture)

| Capability | Decision | Rationale |
| --- | --- | --- |
| MCP Lifecycle Operator | Adopt | Declarative operation of shared tools |
| MCP Catalog | Adopt | Enterprise tool discovery |
| MCP Registry, with discovery in Gen AI Studio | Adopt | Curated tool availability |
| Shared MCP servers for OpenShift | Adopt | Inspection with separate permissions |
| Changes to the cluster through MCP | Adopt | One tool creates or updates a resource, for corrections in OpenShift Lightspeed under the limits of [MCP-2](components/openshift-mcp-servers/README.md#further-limitations). Every other write tool stays off. |
| MCP Gateway | Adopt | The governed entry for shared and federated tools. Assistants read with the permissions of the person who asks. Its integration into OpenShift AI is a Technology Preview, approved by the owner on 2026-12-28. OpenShift Lightspeed calls one server directly under the exception [MCP-4](components/openshift-mcp-servers/README.md#limitations-of-the-mcp-gateway), until the gateway keeps the metadata of charts. |
| Console plugin of the MCP Gateway, and saved agents with their deployment | Exclude | A Developer Preview. Reopen the decision when that changes. |
| Metrics as a tool of the shared servers | Adopt | Three reading tools for charts in OpenShift Lightspeed, with the permissions of the person who asks. Their support status in the selected OpenShift release is unclear, so they count as a preview, approved by the owner on 2026-12-29. |
| Agent runtimes, sandboxes, agent catalog and AgentOps | Defer | Belongs to Agentic AI |

### Develop and train

*Configured in* [dashboard features](components/openshift-ai/README.md#dashboard-features) · [projects](cluster-configs/users-and-projects/README.md#architecture) · [MLflow](components/mlflow/README.md#architecture)

| Capability | Decision | Rationale |
| --- | --- | --- |
| Workbenches | Adopt | Development inside a governed project |
| AI Pipelines | Adopt | Repeatable workflows in a project |
| Experiment tracking with MLflow | Adopt | Shared evidence for models and prompts |
| Training and fine-tuning | Defer | Customization belongs to Enterprise Data. Kubeflow Trainer v2 also needs the JobSet Operator, shared storage and GPU time. |
| AutoRAG | Defer | Planned for Enterprise Data |
| AutoML | Exclude | [Generative AI focus](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#project-scope) |
| Ray, and Spark | Review | No use case agreed |
| Next generation of Workbenches, and project-scoped dashboard resources | Exclude | A Developer Preview. Reopen the decision when that changes. |

### Evaluation and AI safety

*Configured in* [EvalHub](components/evalhub/README.md#architecture)

| Capability | Decision | Rationale |
| --- | --- | --- |
| EvalHub with curated benchmark collections | Adopt | Evidence for the promotion of a model |
| Performance and coding benchmarks | Adopt | [Qualification for the intended use](models/README.md#model-lifecycle) |
| Telemetry of EvalHub | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities). Could show the steps of an evaluation. |
| Security evaluation with Garak | Adopt | Attacks a model to find its weaknesses. Belongs to Enterprise Data. Its support status in the selected OpenShift AI release is unclear, so it counts as a preview, approved by the owner on 2026-12-30. |
| Application guardrails with NeMo Guardrails | Adopt | Enterprise Data compares the private model with and without them. Approved by the owner on 2026-12-30 for this comparison. Any other use, such as for tool calls or on a MaaS subscription, needs its own approval. |
| Evaluation with own datasets, judge models and for RAG | Defer | Belongs to Enterprise Data |

### Data management

*Configured in* [storage connections](cluster-configs/users-and-projects/README.md#architecture) · [dashboard features](components/openshift-ai/README.md#dashboard-features)

| Capability | Decision | Rationale |
| --- | --- | --- |
| Object storage connections of a project | Adopt | Files, models and pipelines |
| Document processing and retrieval | Defer | Belongs to Enterprise Data |
| Data Registry | Adopt | Find and describe data assets in one place |
| Data Connect Hub | Review | Needs documented setup and support first |
| Built-in database service of OpenShift AI | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities). Could replace PostgreSQL instances that we run ourselves. |
| Feature Store | Exclude | [Generative AI focus](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#project-scope) |

### Observability and monitoring

*Configured in* [monitoring](cluster-configs/monitoring/README.md#architecture) · [MLflow](components/mlflow/README.md#architecture) · [usage data](components/openshift-ai/README.md#capability-maturity-and-defaults)

| Capability | Decision | Rationale |
| --- | --- | --- |
| Metrics and traces of OpenShift AI | Adopt | Health and performance of the services |
| Platform and GPU monitoring in the OpenShift console | Adopt | One place for operators |
| Agent and Playground traces in MLflow | Adopt | Follow a request through its steps |
| Shared data source for charts in the console | Adopt | Lets charts in the console read the metrics of the cluster, with the permissions of the user |
| OpenShift AI alerting | Defer | Operators use the alerts of the cluster until then |
| Audit log of inference requests | Review | [Investigated](../../docs/BACKLOG.md#investigated-capabilities). Would record who called which model, without the content. |
| Export to external monitoring tools | Review | Sends data off the cluster |
| Red Hat usage data collection | Adopt | Helps Red Hat improve the product |

### Hardware and workload management

*Configured in* [Node Feature Discovery](components/nfd/README.md#architecture) · [NVIDIA GPU Operator](components/gpu-operator-certified/README.md#architecture) · [quotas](cluster-configs/gpu-quotas/README.md#architecture) · [hardware profiles](cluster-configs/hardware-profiles/README.md#architecture) · [dashboard features](components/openshift-ai/README.md#dashboard-features)

| Capability | Decision | Rationale |
| --- | --- | --- |
| Node Feature Discovery and NVIDIA GPU Operator | Adopt | [GPU infrastructure is mandatory](../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md#gpu-infrastructure-and-private-inference) |
| Quotas and queues with Kueue | Adopt | Controlled use of scarce GPUs |
| Hardware profiles | Adopt | A clear choice of resources |
| Kueue integration of the dashboard | Exclude | Models and queues come from Git |
| DRA selector in hardware profiles | Adopt | Shows how a user would choose a device through dynamic resource allocation (DRA). It allocates nothing. |
| DRA infrastructure, with drivers and claims | Review | Kueue assigns whole GPUs without it |
| GPU sharing, such as partitions of one GPU | Review | The first model needs a whole GPU |
| Infrastructure → Workloads | Adopt | Users follow their workloads without cluster permissions |
| GPU showback | Adopt | Compare how long a project held a GPU with how much it used |

### Supporting Platform infrastructure

*Configured in* [Connectivity Link](components/redhat-connectivity-link/README.md#architecture) · [object storage](components/openshift-data-foundation/README.md#architecture) · [bootstrap](../../deployment/bootstrap/README.md)

| Capability | Decision | Rationale |
| --- | --- | --- |
| OpenShift GitOps | Adopt | Delivers every component |
| Connectivity Link | Adopt | Authentication and limits at the gateways |
| Object storage with Multicloud Object Gateway | Adopt | S3 buckets on the cluster |
| Ceph storage of OpenShift Data Foundation | Exclude | The cluster already has block storage |
| cert-manager | Adopt | Supplied by the environment, needed by Kueue |
| Service Mesh Operator | Exclude | OpenShift already runs what the gateways need |
| External Secrets Operator | Review | Could replace the creation of credentials |
| OpenShift Lightspeed | Adopt | Approved on 2026-12-28 and owned by AI Ops. The Platform provides its model access and its tools. |

## Dependency graph

Arrows run from prerequisite to consumer. Each solid arrow is a direct dependency. Dotted arrows show environment checks, profile milestones and release gates. The graph explains to people why the [stages](#deployment-stages) have their order. Whoever changes a stage or a dependency compares the two, because no command reads it. Independent branches may share a stage. The seven components that need only the bootstrap form the first.

Some boxes are no component of their own, but the part of one that a later stage turns on. They are shown apart because they need more than the component does: the sandbox storage of Access, Gen AI Studio of Core, and the parts for MaaS. Solutions independently select the approved models that they need.

```mermaid
flowchart TD
    OCP["RHDP AWS · existing OpenShift cluster"] -.-> CHECK["Environment preflight"]
    CHECK -.-> BOOT["GitOps bootstrap"]
    subgraph FOUNDATION["openshift-ai-foundation"]
        RHOAI["OpenShift AI Operator"]
        OBSOP["Observability Operators"]
        MAASOPS["Connectivity Link, Kuadrant and gateways"]
        KUEUE["Kueue Operator after cert-manager check"]
        WORKERS["GPU workers"]
        NFD["Node Feature Discovery"]
        STORE["Object storage"]
        CORE["OpenShift AI Core · DSC integration"]
        NVIDIA["NVIDIA GPU Operator"]
        ACCESS["Users, groups and projects"]
        SANDBOX["Sandbox buckets and connections · Access in stage 03"]
        OBS["Observability"]
        QUOTAS["Kueue admission and GPU quotas"]
        ML["MLflow"]
        REG["Model registry"]
        EVAL["Evaluation"]
        INFER["Inference services"]
        STUDIO["Gen AI Studio, OGX and MCP Lifecycle Operators · Core in stage 04"]
        QWEN["First private model"]
    end
    subgraph GOVERNED["models-as-a-service"]
        MAASGW["MaaS gateway, Route and TLS · Connectivity Link in stage 07"]
        DB["PostgreSQL and database Secret · MaaS in stage 07"]
        MAASCORE["MaaS activation, shared policies and dashboard · Core in stage 08"]
        PUB["Restricted private model publication · stage 10"]
        USAGE["Usage logs, dashboards and MaaS Portal · stages 07 and 09"]
        MCP["Shared MCP servers and MCP Gateway · stage 09"]
    end
    subgraph EXTENSIONS["Optional · stage 11"]
        EXT["External models"]
    end
    BOOT -.-> RHOAI & OBSOP & MAASOPS & KUEUE & WORKERS & NFD & STORE
    RHOAI --> CORE
    OBSOP --> CORE
    MAASOPS --> CORE
    KUEUE --> CORE
    WORKERS --> NVIDIA
    NFD --> NVIDIA
    CORE --> ACCESS
    ACCESS --> SANDBOX
    STORE --> SANDBOX
    CORE --> OBS
    NVIDIA --> OBS
    CORE --> QUOTAS
    NVIDIA --> QUOTAS
    ACCESS --> QUOTAS
    CORE --> ML
    STORE --> ML
    CORE --> REG
    ACCESS --> REG
    ML --> EVAL
    ACCESS --> EVAL
    CORE --> STUDIO
    NVIDIA --> STUDIO
    STORE --> STUDIO
    ML --> STUDIO
    QUOTAS --> INFER
    INFER --> QWEN
    REG --> QWEN
    READY{"Private inference ready · consumer access closed"}
    QWEN -.-> READY
    OBS -.-> READY
    EVAL -.-> READY
    STUDIO -.-> READY
    SANDBOX -.-> READY
    READY -.-> MAASGW & DB
    MAASOPS --> MAASGW
    CORE --> MAASCORE
    MAASGW --> MAASCORE
    OBS --> MAASCORE
    DB --> MAASCORE
    MAASCORE --> PUB
    ACCESS --> PUB
    QWEN --> PUB
    MAASCORE --> EXT
    STUDIO --> MCP
    MAASCORE --> MCP
    MAASOPS --> MCP
    ACCESS --> MCP
    ML --> MCP
    MAASCORE --> USAGE
    STORE --> USAGE
    OBSOP --> USAGE
    QUALIFY["Qualification for the intended use through restricted MaaS access"]
    APPROVAL{"Human approval for intended use"}
    PUB -.-> QUALIFY
    EXT -.-> QUALIFY
    EVAL -.-> QUALIFY
    QUALIFY -.->|Pass| APPROVAL
    APPROVAL -.->|Approved model| CONSUMERS["AI Development · Enterprise Data · Agentic AI · AI Ops"]
```

## Readiness and acceptance

A component is deployed, ready or tested in the sense of [ADR 0012](../../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness). A profile is accepted by a person.

### Readiness gates

A gate verifies a dependency when its consumer needs it. It relies on what Argo CD, OLM and the products report, and a functional test shows the actual function once, at the end of a profile. **Core** is the `platform-rhoai-core` component.

| Gate | When | Required evidence | Who checks |
| --- | --- | --- | --- |
| **1 · Infrastructure ready** | Before Core | The required Operators are installed. cert-manager is available. Connectivity Link is configured, Authorino uses TLS and the inference gateway is programmed. | The deployment, in stage 01 |
| **2 · AI platform ready** | Before inference | OpenShift AI is reconciled. The required services and storage are available, the queues are active and the requested GPU capacity is there. | The deployment, in stages 02–05 |
| **3 · Private inference ready** | Before MaaS | Before Qwen is deployed, the gateway enforces authentication. Then the model runs, Kueue has admitted it and the five functional tests of the Foundation have passed. | The deployment, before stages 06 and 07 |
| **4 · MaaS ready** | Before a model is published | The database, its credentials, the gateway and the MaaS controllers are ready. The policies for authentication and token limits are enforced. | The deployment, in stages 07–09 and before stage 10 |
| **5 · Governed inference ready** | Before a solution | The approved audience gets answers, and everybody else is refused. The previous route is closed. Usage is attributed, limits throttle and the MCP servers work. | The three functional tests of MaaS, started by a person or with `--test` |

Missing evidence keeps a gate closed. A missing or unenforced policy blocks the model, because Connectivity Link accepts every request if it started without its dependencies. Gate 1 comes before Core so that the model controllers find authentication in place. Red Hat requires a restart of them otherwise.

**What a gate does not decide** — Whether a model is fit for its use, and for whom, follows the [model lifecycle](models/README.md#model-lifecycle) with its qualification and human approval. The walkthroughs show the pages and the experience of the users. The owner accepts a profile. None of these replaces another.

**Paused GPU** — What it excuses depends on the step:

| Step | With paused capacity |
| --- | --- |
| Stages 01–06 | Can be **deployed**. The model stays stopped. |
| From the Foundation to stage 07, for the first time | **Stops.** The functional tests of the Foundation must have passed, and they need a running GPU. |
| A later deployment, when stage 07 has started before | Can be deployed. The stopped model, its MaaS reference and the subscriptions that offer nothing else may wait. The policies of the gateway may not. |
| A solution or a demo, for the first time | Needs [validated profiles](../../docs/decisions/0012-modular-component-and-deployment-contract.md#dependencies-and-readiness), so their tests must have passed on a running GPU |

A profile with paused capacity is neither **ready** nor **validated**. Capacity counts as paused only while nobody requests a GPU worker. A requested worker that is missing or offers no GPU is a failure of the infrastructure.

**Late dependencies** — An Operator can keep reporting a dependency as missing after it was supplied. Detect that and follow Red Hat’s recovery procedure under the [approval rules](../../docs/README.md#who-decides). Never restart anything from a read-only check. Repeat the readiness and enforcement tests after a clean installation and after an upgrade.

**Steps during an installation** — [ADR 0012](../../docs/decisions/0012-modular-component-and-deployment-contract.md#deployment-and-lifecycle) approves three, and the [deployment does them](../../deployment/README.md#what-happens-on-the-way). Kueue keeps its limit of 30 minutes for work to become ready. Add no permanent route without a service, weaken no authentication and never move the enforcement check behind the first model.

If a selected build cannot satisfy this order, stop and review the evidence with the owner. Never bypass health checks, disable authentication or add another writer to resolve a cycle.

### Acceptance

A profile is [validated](../../docs/decisions/0012-modular-component-and-deployment-contract.md#validation) only when each of its mandatory functional tests ran and showed its result. The command reports the results. Accepting a profile stays a decision of a person.

A deployment of both profiles in one run does not repeat a test that nothing has affected since it passed. At the end it repeats the test of Qwen, which then uses the MaaS gateway, and the one of observability, because usage logs change the telemetry. The command `test` always runs all of them.

| Profile | Mandatory functional tests |
| --- | --- |
| `openshift-ai-foundation` | `platform-object-storage`, `platform-nvidia-gpu-operator`, `platform-observability`, `platform-mlflow`, `platform-model-qwen3-8-27b` |
| `models-as-a-service` | `platform-maas`, `platform-model-publication`, `platform-mcp-servers` |

These tests must show:

| Component | Required functional evidence |
| --- | --- |
| `platform-maas` | Authentication, authorization, quotas, throttling and usage attribution |
| `platform-model-publication` | An approved private model answers its audience, and unauthorized access is denied |
| `platform-external-models` | When enabled: governed external inference and the access controls of the provider. Not needed for the acceptance of a profile. |
| `platform-mcp-servers` | The permitted reading tools work, also through the MCP Gateway. Only the approved tool can change something, and the test makes no permitted change. A caller without a token is refused, and Secrets, other projects and accounts without permission stay closed. |

Passing them approves no model. [Qualification and human approval](../../docs/decisions/0003-governed-model-access.md#qualification-and-promotion) stay separate. These access controls are mandatory for every model.
