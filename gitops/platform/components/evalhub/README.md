# EvalHub

EvalHub runs benchmarks and standard evaluations as jobs and records the results in MLflow.

> **Status, 2026-12-29** — EvalHub is ready on the fresh cluster with four providers, including Inspect AI, and eight collections, including the experimental Software v1. The architect [found all three curated collections](../../../../demos/enterprise-ai-platform/README.md#fresh-environment) in the gallery on 2026-12-28. On the reference cluster, the [Qwen benchmarks](../../models/qwen3-8-27b/README.md#qualification) ran on 2026-12-26 and, at `medium` reasoning, on 2026-12-28. Their results and reports reached MLflow.

## Architecture

Argo CD owns the project `evalhub` with the EvalHub instance and its PostgreSQL 16 database, and the permissions in `model-evaluation`. See [instance/](instance/).

- **Jobs** run in `model-evaluation`, not beside the service. They share its [CPU quota](../../cluster-configs/gpu-quotas/README.md) and never request a GPU. The model they call uses the GPU.
- **Tools** — GuideLLM measures speed. LM Evaluation Harness and LightEval measure capability. Inspect AI (`inspect`) adds coding tasks including BigCodeBench and SWE-bench. Registering the provider starts no jobs. The qualification through EvalHub uses GuideLLM and LightEval.
- **Collections in the gallery** — `coding-v1`, `fairness-bias-v1` and `safety-ethical-principles-v1`. The [gallery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) shows only collections with a curation order above zero. Providers and collections are selected separately.
- **Software v1, experimental** — `software-v1` combines LiveCodeBench v6, BigCodeBench and CRUXEval-O. Red Hat ships it with curation order 0. Our `collectionOverrides` sets 20, so the gallery shows it. Its definition, scoring and parameters are unchanged. Do not use its score to qualify a model until [its benchmarks run and score correctly](#limitations). SWE-bench is not part of it.
- **Collections for the API** — `leaderboard-v2`, `standard-llm-evals-v1`, `reasoning-v1` and `instruction-following-v1`. Red Hat ships them without curation, so EvalHub reports them as active and the gallery leaves them out.
- **Access** — Only OpenShift AI administrators and the account of the [automated runs](#architecture) run evaluations in `model-evaluation`. Developers can view the project and its MLflow experiments, but have no rights on the evaluations themselves. A job can use any credential that the project holds, so whoever starts one could reach a restricted model with the key of an evaluator. The owner decided this on 2026-12-25.

**Benchmarks** — The same measurements for every model, so results can be compared. EvalHub runs them in `model-evaluation` and records the results in MLflow. The first three runs use synthetic prompts of 2,000 tokens and answers of 256. The next three send longer prompts and get 1,024 tokens. `qualify` runs them only by name.

| File | Question | Load |
| --- | --- | --- |
| [latency.json](benchmarks/latency.json) | How fast does one user get an answer? | 1 request at a time, 120 seconds |
| [concurrency.json](benchmarks/concurrency.json) | How does that change with eight users at once? | 8 requests at a time, 180 seconds |
| [throughput.json](benchmarks/throughput.json) | How much can this GPU serve in total? | 128 requests, 16 at a time, at most 180 seconds |
| [coding-assistant.json](benchmarks/coding-assistant.json) | How fast is it for a coding assistant, which repeats most of its prompt? | 1 request at a time, 300 seconds. 16,000 tokens, of which 12,000 repeat an earlier request |
| [long-context.json](benchmarks/long-context.json) | How fast is it with a long prompt that is new? | 1 request at a time, 300 seconds. 32,000 tokens |
| [long-context-concurrency.json](benchmarks/long-context-concurrency.json) | The same with four users at once | 4 requests at a time, 300 seconds |
| [coding.json](benchmarks/coding.json) | How often does its first solution pass the tests? | 50 problems of LiveCodeBench v6 from **Coding v1**, metric `pass@1` |
| [aime25.json](benchmarks/aime25.json) | How close do we come to the score that Red Hat published? | All 30 problems of AIME 2025, `pass@1` |
| [math500.json](benchmarks/math500.json) | The same, with another test | 100 problems of MATH-500, `pass@1` |

The last two are [references](../../models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28), not criteria for a promotion, and `qualify` runs them only by name. They take the temperature 1.0, `top_p` 0.95 and seed 1234 from Red Hat’s [model card](https://huggingface.co/RedHatAI/Qwen3.8-27B-NVFP4). LightEval does not pass `top_k` on, so the default of the model applies, which is the same 20. LightEval shuffles the problems with a fixed seed, so every run takes the same 100.

**Which tests we use** — Confirmed by the owner on 2026-12-30:

- **Speed** — GuideLLM.
- **Coding** — LiveCodeBench v6 through EvalHub for the [promotion criterion](../../models/qwen3-8-27b/README.md#promotion-criteria). Add a direct run when answers are cut there. BigCodeBench only as a [direct run](#limitations), because it does not start from EvalHub.
- **Reasoning** — AIME 2025, optional and for diagnosis, as a direct run. Through EvalHub it is [inconclusive](../../models/qwen3-8-27b/README.md#comparison-with-red-hats-published-scores-2026-12-28).
- **Not routine** — MATH-500, while its [scorer rejects correct answers](#limitations).

**Three kinds of score** — Name the kind with every result: run by EvalHub, run directly with the same tool, or rescored by us. A rescored result never replaces the original one.

**After a direct run** — MLflow gets only the scores and tags that we record. Save the answers in the [private copy](../../models/qwen3-8-27b-fp8/README.md#where-the-evidence-is), and remove the job, its Secret and its key. The copy also holds the job definitions and the list of our 100 BigCodeBench problems. We keep no evaluation code in Git, because EvalHub is the supported way.

The definitions match the published API of EvalHub 3.6. In the dashboard, choose **Customize** on **Coding v1** to set 50 samples.

**What each run records** — EvalHub reports the throughput. Request latency at P95 and failed requests are only in the full GuideLLM report, which the [adapter for 3.6](https://github.com/red-hat-data-services/eval-hub-contrib/blob/rhoai-3.6/adapters/guidellm/main.py) attaches to the same MLflow run. GPU utilization and memory come from the [GPU dashboard](../../cluster-configs/monitoring/README.md) for the same minutes.

**First token** — The time to first token and the latency between tokens show 0 for Qwen. The adapter uses GuideLLM 0.5.3, which [counts only the text of the answer](https://github.com/vllm-project/guidellm/blob/v0.5.3/src/guidellm/backends/response_handlers.py), and Qwen spends these 256 tokens on thinking. Take both from the metrics of vLLM for the same minutes. They leave out the way through the gateway. Where an answer has visible text, the first token in the GuideLLM report is the first visible one.

**Every answer uses its whole budget** — For synthetic prompts GuideLLM [tells the model to ignore its end](https://github.com/vllm-project/guidellm/blob/v0.5.3/src/guidellm/data/preprocessors/formatters.py). This keeps runs comparable, but they cannot show how long a finished answer takes.

**MLflow** — EvalHub knows one address for results and files. Our [tracking server](../mlflow/README.md#architecture) refuses files, so a run failed on 2026-12-26 after its measurement. The artifact server accepts both, with the same permissions for each project.

**Run them** — [`deploy.sh qualify`](../../../../deployment/README.md#qualify-a-model) fills in the published name and the digest of the model, the address of the MaaS gateway, the deployed Git commit and the revision of these files. MLflow keeps the last three as tags. One experiment covers one model and is called `<model>-qualification`. The tags tell its versions apart. `processor` names the public tokenizer of Qwen3.8, for each of its variants, so all get the same prompts. Without it, GuideLLM counts the prompts with the tokenizer of GPT-2.

**Why the full model name** — The proxy in each evaluation job [keeps only the host](https://github.com/red-hat-data-services/eval-hub/blob/rhoai-3.6/internal/eval_runtime_sidecar/proxy/model_proxy.go) of that address. Requests arrive at the shared `/v1/chat/completions`, where the gateway finds the model by its published name. The command compares the name with the answer of `/v1/models` first. That address has no health endpoint without a model, so `validate_backend` is off for GuideLLM. The proxy also ends a request after five minutes.

**Limits found on 2026-12-26** — Three limits outside the model shape the definitions:

- **Eight requests for each gateway pod** — OpenShift AI 3.6 sets this limit itself, and further requests get 500. See the [limitations of the gateway](../redhat-connectivity-link/README.md#limitations). Two pods therefore serve 16 at most, which is the load of the throughput run. Expect some of its requests to fail.
- **5 silent minutes on the public address** — The load balancer of AWS then cuts the connection, while the model keeps working on the lost answer. Streamed answers are not affected. LightEval does not stream, so the coding run uses the address of the same gateway inside the cluster, with the same key and limits.
- **Five minutes for each answer** — The three capability runs therefore end each answer at 11,000 tokens, thinking included. A problem that needs more counts as unsolved, so the score is a lower bound. We found [no supported way](#limitations) to allow more.

**Credential** — Red Hat’s procedure keeps the key under `api-key` in a [Secret of the evaluation project](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-securing_the_evaluation_platform). Ours is named `model-access` and exists only during a run. MaaS gives a key only to the identity that asks for it, so the runs have [an account of their own](instance/evaluator-service-account.yaml), `model-evaluator`. The owner approved it on 2026-12-26. Whoever may run evaluations here can use the Secret and create a token for that account, so only administrators may.

## Dependencies

[MLflow](../mlflow/README.md) and [platform access](../../cluster-configs/users-and-projects/README.md).

## Deploy

[Stage 04](../../argocd/overlays/04-platform-services/applications.yaml) deploys the [EvalHub instance](instance/evalhub.yaml) with Inspect AI enabled. Later stages keep the same instance. On an existing deployment tracking `main`, let Argo CD synchronize the change and [verify it](#verify).

For a new deployment, review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan platform-services
```

```bash
./deployment/deploy.sh apply platform-services
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-evaluation
```

The [shared validation](../../../../deployment/README.md#validate) checks the database and EvalHub. A [step of its own](../../../../deployment/lib/platform/services.sh) adds what the status of EvalHub does not say: whether each selected tool and collection is active and whether the evaluation project is prepared. It runs no evaluation. For that, use [`qualify`](../../../../deployment/README.md#qualify-a-model).

To check Inspect AI without calling a model, [list the registered providers and benchmarks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-header_discovering_evaluation_options_and_running_evaluations#evalhub-list-providers-and-benchmarks) as an evaluator in `model-evaluation`. Look for `inspect/bigcodebench` and `inspect/swe-bench` under `inspect`. Their presence confirms discovery only. The gallery shows **Software v1** with its three benchmarks, which proves no execution either.

The deployment also [creates the database credentials](../../../../deployment/lib/platform/services.sh) once, because Git holds no credentials.

## Operations

- **Database** — PostgreSQL 16 with 10 GiB on `gp3-csi`, only reachable from this service. Its password was generated once, lives only in the Secret and stays the same on every rerun.
- **Add a tool or collection** — Change [evalhub.yaml](instance/evalhub.yaml). For the gallery, choose a collection whose `curation_order` is above zero and add every tool that it needs. The other curated ones need more tools, and some need a judge model or a model that reads images. Adversarial tests, judge models and tests with private data belong to [Enterprise Data](../../../solutions/ai-data/README.md).
- **Backup** — Results are in MLflow. The database holds the jobs and their state. Snapshot `data-evalhub-database-0` if you need them. All of this goes with the cluster, and a new one starts empty. Before you give a cluster back, save what a decision rests on, as we did for [Qwen](../../models/qwen3-8-27b/README.md#where-the-evidence-is).

## Recovery and removal

An interrupted deployment continues with the same command. Without its database EvalHub starts empty, and earlier results stay in MLflow. The restore from a snapshot is untested. Argo CD never prunes the project, the database or EvalHub. Removal needs owner approval.

## Product alignment

**OpenShift AI 3.6** · Documentation reviewed 2026-12-29

[platform-evaluation ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0021](../../../../docs/decisions/0021-enterprise-ai-platform-and-capability-modules.md)

| Setting | Red Hat source | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Service | [TrustyAI Operator, 3.6](https://github.com/red-hat-data-services/trustyai-service-operator/tree/rhoai-3.6) | `trustyai.opendatahub.io/v1` with PostgreSQL and separate projects in [evalhub.yaml](instance/evalhub.yaml). | Live, 2026-12-25. The service is ready with its database. | Aligned |
| Inspect AI | [Provider supplied by the 3.6 Operator](https://github.com/red-hat-data-services/trustyai-service-operator/blob/rhoai-3.6/config/configmaps/evalhub/provider-inspect.yaml) | Select `inspect` in `spec.providers` on the existing EvalHub. The service is [generally available](../openshift-ai/README.md#capability-maturity-and-defaults), and its pages in the dashboard are a Technology Preview. | Live, 2026-12-29 at `d00ad45`. EvalHub reported `inspect` active. Its provider API in `model-evaluation` returned 79 benchmarks, including BigCodeBench and SWE-bench. No Inspect benchmark ran during verification. | Registration and discovery verified |
| Jobs | [EvalHub API, 3.6](https://github.com/red-hat-data-services/eval-hub/blob/rhoai-3.6/docs/openapi.yaml) | The label `evalhub.trustyai.opendatahub.io/tenant` prepares a project. Each request names it in the `X-Tenant` header. | Run a benchmark as `ai-developer` and see a refusal in another project. | Pending |
| Gallery | [Collections gallery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_evaluate_using_collections_gallery_ui) | It shows collections with a `curation_order` above zero, as the [dashboard source](https://github.com/red-hat-data-services/odh-dashboard/blob/rhoai-3.6/packages/eval-hub/frontend/src/app/components/BenchmarkSuitesGallery.tsx) of 3.6 confirms. The field description of the resource says that zero disables curation. | Live, 2026-12-25 at `ed28a3b`. EvalHub reported seven active collections. The [Gallery in Chrome](../../../../demos/enterprise-ai-platform/README.md#step-5--choose-a-coding-benchmark-for-qwen) displayed the three curated ones and opened LiveCodeBench v6. | Aligned |
| Software v1 | [Collection supplied by the 3.6 Operator](https://github.com/red-hat-data-services/trustyai-service-operator/tree/rhoai-3.6/config/configmaps/evalhub) | `collectionOverrides` in the `EvalHub` resource, with `curationOrder: 20`. | Live, 2026-12-29 at `69b6e94`. EvalHub reported eight active collections and one rendered override. As `ai-admin`, the gallery showed Software v1 with LiveCodeBench v6, BigCodeBench and CRUXEval beside the three curated collections. No benchmark of it ran. | Visibility verified |
| Tracking | [MLflow](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-install_and_configure_mlflow) | Results go to the workspace of the evaluation project. | Live, 2026-12-26. The runs of the qualification have their metrics, report files and the tags of model, serving and benchmark revision. | Aligned |

## Limitations

- `collectionOverrides` could also show the four collections for the API in the gallery. We leave them as Red Hat ships them.
- **Software v1 does not give a valid score yet, checked on 2026-12-29 in the shipped images** — Red Hat’s definition itself calls its scores diagnostic and lists open checks.
  - **BigCodeBench** stops before it calls the model, because its task runs `docker`, which the Inspect AI image (`sha256:3ff583c4…`) does not contain. Without that step, 522 of its 1,140 reference solutions pass there. Most others need libraries that are missing, such as matplotlib and scikit-learn.
  - **CRUXEval-O** counts for half of the score. Its scorer in the image of LM Evaluation Harness (`sha256:6dc0a45f…`) accepts 427 of the 800 official answers, because it removes the quotation marks of text answers. Its adapter calls `/v1/completions`, which our Models-as-a-Service [keeps closed](../../models/qwen3-8-27b/README.md#limitations). That stays closed.
  - **LiveCodeBench v6** runs, with the five minutes for each answer described below.
  - **BigCodeBench can run directly** — On 2026-12-29 and 2026-12-30 we ran it as a job with the shipped image, its own prompt and scorer, and without the `docker` step. We drew a fixed sample of 100 from the 522 problems. Each run took 10 to 13 minutes, and no answer was cut. It does not start from EvalHub or the dashboard, and its scores do not compare with published ones.
  - **End** — When a release fixes them and a run shows it. The [backlog](../../../../BACKLOG.md#known-limitations) keeps the condition.
- **LiveCodeBench rejects correct programs, checked on 2026-12-29** — LightEval 0.13.0 replaces the standard input with an object that has no `sys.stdin.buffer`. Every program that reads its input that way crashes at the first test, although it is a common way in contests. A [fix for LightEval](https://github.com/huggingface/lighteval/pull/1257) is proposed.
  - **Effect** — In a direct run, Qwen3.8 27B scored 30 of 50. The checker had rejected 14 programs. 12 of them pass every hidden test as normal Python programs. With only the missing `buffer` added, LightEval’s own checker counts 41 of 50, and no accepted program changes. For the FP8 candidate the score rises from 30 to 42.
  - **Earlier scores may be affected** — The runs through EvalHub used the same checker, but they kept no answers. So nobody can tell whether it rejected correct programs there. This includes the 46% of the [promotion](../../models/qwen3-8-27b/README.md#qualification), which stays as measured.
  - **What we do** — Keep the original score and show the repaired one beside it, labelled as our own.
  - **End** — When a release of LightEval in OpenShift AI supports `sys.stdin.buffer`.
- **Do not compare LiveCodeBench with published “v6” scores** — The task `lcb:codegeneration_v6` holds only the 175 newest problems, from January to April 2025, and 46% of them are hard. The full release 6 has 1,055 problems, of which 33% are hard. Our fixed 50 are 14 easy, 12 medium and 24 hard ones. [Qwen’s model card](https://huggingface.co/Qwen/Qwen3.8-27B) reports 90.3% for the original model, without the set, the reasoning effort or the token limit. Checked on 2026-12-29.
- **MATH-500 counts correct answers as wrong, checked on 2026-12-29** — The task asks for a last line `ANSWER: …`. The scorer of LightEval 0.13.0 reads a formula or a word there only between `$` signs or in a box, and the model often leaves those out.
  - **Effect** — Both versions of Qwen3.8 27B scored 86 of 100. The 14 misses were the same problems, and 12 of them were correct answers, such as `288\pi` or `ellipse`. With `$` signs added around the saved final answers, the same scorer gives both 98.
  - **What we do** — Keep the original score and show the second one beside it, labelled as our own. The test no longer separates good models, because almost everything is solved.
  - **Published scores** — Red Hat’s 84.27% for the NVFP4 version may contain the same error. The model card does not say how answers were scored, so we do not know.
  - **AIME 2025 is not affected** — Its answers are whole numbers in a box.
- **No SWE-bench, decided by the owner on 2026-12-29** — The dashboard lists it, but it does not start.
  - **Missing in the image** — The Inspect AI image (`sha256:3ff583c4…`) lacks the package `swebench`. Each problem also needs a container of its own, in which the model works as an agent. Red Hat’s adapter documents only the sandbox `local`, inside its own pod.
  - **What it would take** — An image that we maintain, the [Kubernetes sandbox of Inspect](https://k8s-sandbox.aisi.org.uk/getting-started/remote-cluster/) and more permissions. Its own Helm chart needs Cilium and by default gVisor. We run neither, so we would have to write a chart. The pages that we read do not mention OpenShift.
  - **Instead** — LiveCodeBench v6 and BigCodeBench [cover coding](#architecture). [Enterprise AI Development](../../../../demos/enterprise-development/README.md) covers work on a real application.
  - **Look again** — When a release of OpenShift AI brings `swebench` and a sandbox with one container for each problem.
- The standard collections download their datasets from Hugging Face during a run, so the jobs need internet access.
- The benchmark `ifeval` [cannot load its dataset in 3.6](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes), so `instruction-following-v1` fails and `standard-llm-evals-v1` ends partially failed. We need neither to qualify a coding model.
- **What Coding v1 can show** — Red Hat’s definition calls its threshold of 0.30 a diagnostic target and no qualification for deployment. The problems come from programming contests, and the model may have seen some of them in training. The score says little about repairing an application. 50 problems give a rough first figure.
- **Five minutes for each answer, checked on 2026-12-28** — The server of EvalHub can read [another value](https://github.com/red-hat-data-services/eval-hub/blob/rhoai-3.6/internal/eval_hub/runtimes/k8s/sidecar_config_json.go#L50-L63), `sidecar.model.http_timeout`, from its configuration file. The TrustyAI Operator [writes that file](https://github.com/red-hat-data-services/trustyai-service-operator/blob/rhoai-3.6/controllers/evalhub/configmap.go) without the value and replaces it on every reconcile. The `EvalHub` resource has no field for it, its `env` reaches only the settings that the file maps, and Red Hat’s [configuration reference](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/develop-evalhub_reference) lists none. The branch for 3.7 has no field either, although it adds [one for the download of test data](https://github.com/trustyai-explainability/trustyai-service-operator/pull/1114). Changing the generated file, or pointing the undocumented `CONFIG_PATH` to another one, would be an unsupported workaround, so we keep the default.
- **One hour for each LightEval run** — The [adapter for 3.6](https://github.com/red-hat-data-services/eval-hub-contrib/blob/rhoai-3.6/adapters/lighteval/main.py) stops LightEval after 3,600 seconds. Together with eight requests at a time this limits how many problems fit into one run.
- **Coding v1 answers at temperature 0** — That is LightEval’s default when a run names none. The model card recommends 1.0 for thinking. Both coding runs of Qwen used 0, so they can be compared with each other, but not directly with published scores.
- **No record of single problems through EvalHub** — LightEval’s details stay in the job and are lost with it. MLflow keeps the score and the settings.
- LiveCodeBench runs the code that the model wrote, inside the container of the job. A solution that needs too much memory counts as failed.
- MLflow shows a second entry above each run that carries its name and stays **Running**. EvalHub does not close it. The entry below it holds the results.
- Some tools use community images that OpenShift AI selects. Review them before evaluating anything confidential.
- The connection to the database is not encrypted. It uses a password and a network policy that admits only EvalHub.
