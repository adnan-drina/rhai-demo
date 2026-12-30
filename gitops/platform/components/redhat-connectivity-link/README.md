# Connectivity Link and gateway

Connectivity Link applies authentication, rate limits and token limits to the gateway in front of the models. This component installs its Operator, starts Kuadrant and provides an internal gateway for restricted model checks.

> **Status, 2026-12-24** — Deployed on the reference cluster in one minute, and validation passes. Kuadrant is Ready, Authorino uses TLS, and the inference gateway is programmed and reachable only inside the cluster. Since 2026-12-25 it enforces [authentication](#architecture) for the first private model. Since the same day the [gateway of Models-as-a-Service](#architecture) runs beside it and answers through its public Route. It serves Qwen since 2026-12-26. Everything came back after the restarts of 2026-12-29 and 2026-12-30. An upgrade still needs live evidence.

## Architecture

[operator/](operator/) holds one Subscription in `openshift-operators`. [instance/](instance/) holds two GatewayClasses, the Kuadrant instance in `kuadrant-system` and the inference gateway in `openshift-ingress`. Argo CD owns them and creates Kuadrant and the gateway after the Operator runs. The namespace `openshift-operators` and its OperatorGroup come with OpenShift and stay outside Git.

**Inference gateway** — `openshift-ai-inference` lets administrators and automated checks reach a model before Models-as-a-Service exists. It has a cluster-internal address only: no load balancer, no route and no public name. Only projects labelled `inference-gateway-access=true` can attach a model. Models-as-a-Service gets a gateway of its own.

**Gateway of Models-as-a-Service** — `maas-default-gateway` joins in [stage 07](../../ARCHITECTURE.md#deployment-stages) through [overlays/maas-gateway/](overlays/maas-gateway/). Red Hat prescribes its name, namespace, class and both annotations. Its service has only an address inside the cluster, with a certificate from OpenShift. One [Route](overlays/maas-gateway/maas-gateway-route.yaml) on the existing router is the public entry. The router presents the trusted certificate of the cluster, encrypts again and checks the certificate of the gateway. OpenShift assigns the host name, so no address is in Git, and OpenShift AI [finds the Route by itself](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-gateway_discovery_for_llmd). Only namespaces labelled `maas.opendatahub.io/gateway-access=true` can attach a route. Until OpenShift AI turns MaaS on, none does and the gateway answers nothing. The inference gateway stays as it is.

**Silent connections** — Everything that comes from outside passes the load balancer of the cluster: the console, the dashboard, OpenShift Lightspeed and Models-as-a-Service. AWS ends a connection on it after 60 seconds without data. Qwen can reason longer than that before it sends anything, and then the caller loses an answer that the model still finishes and MaaS still counts. [One file](instance/default-ingress-controller.yaml) therefore sets [5 minutes](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-nw_configuring_clb_timeouts) on the default ingress controller, as Red Hat describes. The owner approved this on 2026-12-28.

- **Shared effect** — It applies to every application of the cluster. A forgotten silent connection stays open for up to 5 minutes instead of one. The Route of an application can still end it earlier.
- **Ownership** — OpenShift owns the ingress controller. Argo CD applies only the fields in the file and leaves the certificate, the replicas and all others alone. It never deletes the resource.

**MCP Gateway** — This Operator also runs the [gateway for tools](../openshift-mcp-servers/README.md#mcp-gateway-for-assistants). The component of the MCP servers owns it, because it comes with them and nothing here needs it.

**Authentication** — OpenShift AI adds the policy `openshift-ai-inference-authn` to this gateway during the Core deployment, before any model exists. Connectivity Link accepts it, but reports `Enforced=False` as long as no route uses the gateway. Proof therefore needs a route. The [readiness gate](../../ARCHITECTURE.md#readiness-gates) asks for that before the first model, so a [temporary route without a model](#operations) showed it on 2026-12-25. The route of the first model keeps the policy enforced since then. On 2026-12-26 stage 10 [moved that model](../../models/qwen3-8-27b/README.md#access-through-models-as-a-service) to the other gateway. Since then no route uses this one, so it serves nobody and `Enforced=False` is expected again.

**Authorino** — The gateway sends each caller’s token to Authorino, so that connection needs TLS. The Kuadrant Operator creates Authorino, so the deployment [asks OpenShift for a certificate](../../../../deployment/lib/platform/gateway.sh) and sets its TLS fields. For Models-as-a-Service, Authorino also calls `maas-api` to check API keys. The deployment therefore also sets the [two variables](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) that let it trust certificates of OpenShift services. The Operator manages that Deployment, so this is a step of the deployment and restarts Authorino once. OpenShift starts the new pod before it stops the old one.

In release 1.5 this is a single Operator. It deploys Authorino, Limitador and its other parts itself, without separate Subscriptions.

**Istio** — The Operator exits at startup with `no matches for kind "EnvoyFilter"` if the cluster has no Istio APIs. [Red Hat’s prerequisites](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/plan-con_install_getting_ready) therefore require the GatewayClass `openshift-default`. When it exists, the [Ingress Operator installs Istio](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/networking-enable_gateway_api_ingress_operator) in `openshift-ingress` and manages its version. The class creates no gateway and opens no route.

**Web console** — The deployment enables `kuadrant-console-plugin` after the Operator is ready, as [Red Hat describes](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_enable_openshift_dynamic_plugin). It adds a Connectivity Link section for gateways and policies. Several Operators share the list of enabled plugins, so the deployment appends this one entry and Argo CD does not own the list.

## Dependencies

No other component. Bootstrap needs the permissions for Kuadrant, gateways and the Route from the same commit, so rerun it before an update.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes. The stage installs other Operators as well, and the plan lists their builds.

```bash
./deployment/deploy.sh plan operators-and-infrastructure
```

```bash
./deployment/deploy.sh apply operators-and-infrastructure
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-maas-operators
```

The [shared validation](../../../../deployment/README.md#validate) checks that OLM reports the pinned build as `Succeeded`, that Kuadrant and the gateways are ready and, after stage 07, that the Route is admitted. A [step of its own](../../../../deployment/lib/platform/gateway.sh) adds what no resource in Git reports: TLS for Authorino, the reach of the inference gateway’s Service and the console plugin. It fails if that Service is reachable from outside the cluster. This is the readiness that Core needs. It says nothing about policy enforcement, which [inference services](../../cluster-configs/hardware-profiles/README.md) checks.

**After stage 07**, a person also checks these once:

1. The gateway answers over trusted TLS. *Expect* `404` until MaaS is on, because the gateway has no route yet. `503` comes from the router, which then cannot reach the gateway or does not trust its certificate. `000` means that your computer got no trusted connection.

   ```bash
   curl --silent --output /dev/null --write-out '%{http_code}\n' "https://$(oc get route maas -n openshift-ingress -o jsonpath='{.spec.host}')/"
   ```

2. Authorino finished its restart. *Expect* `successfully rolled out`.

   ```bash
   oc rollout status deployment/authorino -n kuadrant-system --timeout=5m
   ```

3. The running Authorino uses the certificate of OpenShift services. [Red Hat asks for this check](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass), because Authorino reports no error when the file is missing. *Expect* the file, then its path in the variable.

   ```bash
   oc exec -n kuadrant-system deploy/authorino -- ls -l /var/run/secrets/kubernetes.io/serviceaccount/service-ca.crt
   ```

   ```bash
   oc get deployment/authorino -n kuadrant-system -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="SSL_CERT_FILE")].value}{"\n"}'
   ```

4. The gateways have no public address of their own, and the Foundation gateway has no Route. *Expect* `ClusterIP` for `openshift-ai-inference` and `maas-default-gateway`, and no Route to a service whose name starts with `openshift-ai-inference`.

   ```bash
   oc get services -n openshift-ingress -o custom-columns=SERVICE:.metadata.name,TYPE:.spec.type
   ```

   ```bash
   oc get routes -n openshift-ingress -o custom-columns=ROUTE:.metadata.name,SERVICE:.spec.to.name
   ```

5. Qwen still answers. This needs the GPU.

   ```bash
   ./deployment/deploy.sh test --component platform-model-qwen3-8-27b
   ```

## Operations

- **Restart** — Run the verification. Exit code 2 usually means that pods are still starting.
- **Default ingress controller on a new cluster** — OpenShift has created it already, so stage 01 takes it over. Another type or scope in Git would replace the load balancer. The [deployment](../../../../deployment/lib/platform/gateway.sh) therefore compares both first and stops if they differ. Then ask the owner.
- **Before the first model** — Connectivity Link shows only through a route [whether the gateway enforces its policy](#architecture). Stage 05 therefore creates the route `authentication-check` in `private-models`. It has no service behind it, so it serves nothing. The stage ends only when the policy reports `Enforced=True`, and the first model checks that again. Its [step](../../../../deployment/lib/platform/models.sh) then removes the route, because the model brings its own. By hand this worked on 2026-12-25 and on a fresh cluster on 2026-12-28. The steps have not run on a fresh cluster yet.

  Do not turn the route into a permanent one. If an interrupted run left it behind, rerun the deployment, or delete it:

  ```bash
  oc delete httproutes.gateway.networking.k8s.io authentication-check -n private-models
  ```

- **Upgrade** — Follow [ADR 0015](../../../../docs/decisions/0015-product-version-management-and-controlled-upgrades.md). Change `startingCSV` in [subscription.yaml](operator/subscription.yaml), publish it, then deploy.
- **Shared namespace** — OLM can combine updates for all Operators in `openshift-operators` into one InstallPlan. A deployment refuses such a plan. Do not add other Operators to this namespace.

## Recovery and removal

An interrupted deployment continues with the same command. If the build fails, inspect its CSV and InstallPlan before changing anything. When Istio was added after a failed start, the Operator recovered by itself in under two minutes. The deployment reports the failure until then.

**Go back to the old timeout** — Set `connectionIdleTimeout` in the [file](instance/default-ingress-controller.yaml) to `60s` and publish it. The load balancer stays the same. Removing the file changes nothing on the cluster, because Argo CD never prunes. To stop managing it, publish 60 seconds first, then remove the file and [restore the default](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-nw_configuring_clb_timeouts) with Red Hat’s command.

Removal needs owner approval and must follow the removal of MaaS, the gateway policies and Kuadrant. Also remove `kuadrant-console-plugin` from `spec.plugins` of the console Operator configuration. Deleting the Application leaves the Operator running, because Applications have no finalizer. No removal procedure for release 1.5 was found in Red Hat’s documentation, so review one before the first removal.

## Product alignment

**Connectivity Link 1.5 and OpenShift AI 3.6** · Documentation reviewed 2026-12-23

This component owns Connectivity Link, Kuadrant and gateway infrastructure. The startup order needs explicit verification on a clean cluster. [platform-maas-operators ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0013](../../../../docs/decisions/0013-protected-platform-architecture.md)

The first [readiness gate](../../ARCHITECTURE.md#readiness-gates) asks for the installation before Core, the third for enforcement before the first model and the fourth for the policies of MaaS. Keep the checks with the owner of the resource. See [validation still required](../../../../docs/BACKLOG.md#platform-ordering).

**Target** — The project selects Connectivity Link 1.5 on `stable-1.5`. On 2026-12-23 the reference cluster’s catalog offered 1.5.3, above the 1.5.1 minimum recommended for MaaS. Red Hat’s [life cycle data](https://access.redhat.com/product-life-cycles) lists OpenShift 5.0 support, full support until 2027-08-31 and maintenance until 2027-12-31. Next support deadline 2027-08-31. Git pins `rhcl-operator.v1.5.3`, with manual approval of each build. The reference cluster runs that build.

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Compatibility | [Platform and Operator prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | For the 3.6 MaaS path check Connectivity Link 1.5.1 or later against the support matrix. The generic llm-d minimum alone is insufficient. | Verify installed CSV, channel, gateway provider and supported combination. | Pending |
| Namespace | [MaaS prerequisites](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) name `openshift-operators` for the Operator and `kuadrant-system` for Kuadrant. The [Connectivity Link guide](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_install_on_openshift_cli_cio) leaves the choice open and shows `kuadrant-system`. | The OpenShift AI requirement, because MaaS is the consumer. See [subscription.yaml](operator/subscription.yaml). | Live, 2026-12-24. The build runs in `openshift-operators`. | Aligned |
| Installation | [Connectivity Link 1.5 checks](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Before Core require a successful Operator installation and served APIs. Keep consumer access closed. | Live, 2026-12-24. The CSV succeeded, all seven workloads run and the APIs are served. Kuadrant became Ready before Core started. | Aligned |
| Dependencies | [Verify installation](https://docs.redhat.com/en/documentation/red_hat_connectivity_link/1.5/install-proc_install_in_openshift_web_console) | After Core, check Authorino, Limitador and the gateway provider. Preserve `kuadrant.io/` labels. | For RHCL 1.5, verify bundled component readiness in `KuadrantControlPlane/default` and exactly one Kuadrant instance in `kuadrant-system`. | Pending |
| Fresh installation | [MaaS known issues](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/whats_new-red_hat_openshift_ai_3_6_release_notes) | Red Hat confirmed cached `MissingDependency` on OpenShift AI 3.6.0 with RHCL 1.4.3 and 1.5.0. If detected after the gateway is programmed, stop access, confirm dependencies and follow the applicable approved recovery outside validation. | Block exposure until Kuadrant is Ready and each applicable policy reports `Enforced=True`. Retest after recovery. | Pending |
| Gateway and TLS | [Gateway and TLS requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) | Check the configured gateway, Authorino TLS and certificate trust for each affected gateway. | Live, 2026-12-24, for the inference gateway: it is programmed, its service has a cluster-internal address, and Authorino serves the certificate that OpenShift issued. On 2026-12-25 the MaaS gateway followed. It answered through its Route with every certificate checked. Authorino has both variables, and the file is in its running pod. Since stage 08 Authorino calls `maas-api` for each key. | Aligned |
| MaaS gateway | [Gateway requirements](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass) and the [companion guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/02-platform-config.html) | `maas-default-gateway` with the class `openshift-default` in [maas-gateway.yaml](overlays/maas-gateway/maas-gateway.yaml). The guide raises the memory limit to 2 GiB, because the policy filter needs more than the default of 1 GiB. | Live, 2026-12-25 at `68fe640`. The gateway is programmed with a cluster-internal address, a limit of 2 GiB and no attached route. Its proxies use about 72 MiB. Afterwards all ten checks of Qwen passed on the inference gateway. | Aligned |
| Public entry | [Route discovery](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/deploy-gateway_discovery_for_llmd) and the [sample](https://github.com/red-hat-data-services/models-as-a-service/tree/rhoai-3.6/docs/samples/gateway-patterns/clusterip-route-reencrypt) of the MaaS source | An internal gateway behind a re-encrypting Route, approved by the owner on 2026-12-25. The guide uses a load balancer of its own, which costs extra and opens a second entry. The sample names a host and pastes the CA. Here OpenShift assigns the host and its router already trusts that CA. | Live, 2026-12-25. The Route is admitted, redirects HTTP and returns the 404 of the gateway over trusted TLS. In stage 08 the dashboard has to show its address. | Pending |
| Memory of the Operator | [Raise the limit with more than one gateway](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/configure-assembly_prerequisites_mass#run-maas-on-rhcl-15) | Red Hat’s values in the [Subscription](operator/subscription.yaml): a request of 512 MiB and a limit of 2 GiB, instead of 350 and 500 MiB. The build holds only this one Deployment, so the other parts of Connectivity Link keep theirs. The owner asked for the change on 2026-12-28. It restarts the Operator once. | Before the change, live: 138 MiB with two gateways on 2026-12-25, and 400 MiB with the MCP Gateway on 2026-12-28. Since `5910ad2` on the same day the Deployment has the new limit and restarted once. The status of every policy is as before, and the functional tests of MaaS and the MCP servers pass. After each of two starts, on 2026-12-28 and 2026-12-29, it used about 400 MiB. After the first it settled at 170 to 185 MiB within half an hour, with all three gateways, and stayed there for three hours. So the start needs the room, not the daily work. | Live |
| Silent connections | [Classic Load Balancer timeouts](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-nw_configuring_clb_timeouts) | Red Hat’s example value of 5 minutes, set through server-side apply instead of its patch command. The Route of the console allows 5 minutes as well. | Before the change, live on 2026-12-28: one long answer of Qwen without streaming, requested twice at the same moment. Through the load balancer the connection ended after 59.6 seconds. Straight to the router the answer arrived complete after 97.9 seconds. OpenShift Lightspeed lost its answer in the web console after 59.9 silent seconds. Since `e058457` the load balancer keeps 300 seconds. It is the same one, and no router restarted. The same request arrived complete after 90 silent seconds, and a stream of OpenShift Lightspeed ended normally after more than 80. | Live |
| Authentication order | [Configure llm-d authentication](https://docs.redhat.com/en/documentation/red_hat_openshift_ai/3.6/secure-configuring_authentication_for_llmd) | If OpenShift AI precedes Connectivity Link and Kuadrant, check the documented controller restart procedure. Distinguish it from the Connectivity Link startup issue. | Live, 2026-12-24. Kuadrant came first, so no restart was needed, and OpenShift AI created its policy during the Core deployment. Since 2026-12-25 the policy is also enforced, with the route of the first model. | Aligned |

## Limitations

- Kuadrant can start before its dependencies are ready and then report `MissingDependency`, a known issue. The validation shows it. See the open [ordering checks](../../../../docs/BACKLOG.md#platform-ordering).
- The inference gateway keeps OpenShift’s default resources and used about 310 MiB of 1 GiB on 2026-12-25. The policy filter ran out of memory at 1 GiB in an earlier project under Models-as-a-Service, so only that gateway gets 2 GiB.
- **Short scale-up of the MaaS gateway** — When stage 08 added its policies, OpenShift scaled this gateway from 2 to 10 pods for about six minutes, without any requests. Then it returned to 2 by itself. The autoscaler compares the CPU use with a request of only 100m, and loading the policy filter takes more for a moment. The [companion guide](https://rh-aiservices-bu.github.io/rhoai-maas-guide/modules/main/13-openshift5.html) reports gateways that stay at 10 and requests 500m instead. During the benchmarks of 2026-12-26 it stayed at 2 pods, the smallest number at that time. It used about 45% of the requested CPU with eight requests at once and up to 77% with 16, just below the target of 80%. The minimum of four pods has [another reason](#limitations).
- **Eight requests at a time for each pod of the MaaS gateway** — OpenShift AI 3.6 passes each request through a service of its own and limits the open connections to it to eight. It sets this in the EnvoyFilter `payload-processing`, without a setting for it in the APIs of MaaS. A pod refuses any further request with 500, even before the check of its key. With the usual two pods the gateway served at most 16 at once, and fewer if they were spread unevenly: on 2026-12-26, 10 of 128 requests failed this way with 16 at once, and none with eight. So its [options](overlays/maas-gateway/maas-gateway-options.yaml) ask for at least four pods, for up to 32 at once. OpenShift still adds more by CPU use, up to ten. Measured with Qwen on 2026-12-29: with 16 users 20 of 128 requests failed with two pods and none with four. With eight users the speed stayed the same, 307 tokens per second against 308 and 309. OpenShift added the two pods within seconds, and the present ones did not restart. Only Istio documents this [option](https://istio.io/latest/docs/tasks/traffic-management/ingress/gateway-api/#automated-deployment). We found no page of Red Hat about it, although OpenShift sets its own two pods the same way. To go back, take `horizontalPodAutoscaler` out of the options and publish that. The gateway then returns to the two pods that OpenShift sets for every gateway of this class. See the [open question](../../../../docs/BACKLOG.md#known-limitations).
- **The login check has 200 ms** — If Authorino does not answer the gateway within that time, the caller gets 500. It shows when many requests arrive together after a pause, because MaaS keeps a checked key for 60 seconds only. On 2026-12-29 it hit six of eight simultaneous requests once, and one request for a new key. The four runs after that, with four pods of the gateway, had no such failure, which does not show that it is solved. What takes the time is unknown. Connectivity Link 1.5.3 reads the limit from `AUTH_SERVICE_TIMEOUT` ([source](https://github.com/Kuadrant/kuadrant-operator/blob/v1.5.3/internal/wasm/utils.go)). We found no Red Hat documentation for it, so it stays as it is. The client can repeat the request.
- **5 silent minutes on the public address** — The load balancer cuts a connection that carries nothing for [5 minutes](#architecture), whatever the Route allows. The caller then loses the answer, although the model finishes it. Clients should stream, but a model that only reasons may send nothing for a while even then.
