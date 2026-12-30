# GPU workers

Prepares one GPU machine for private models: `g7e.2xlarge` with one NVIDIA RTX PRO 6000 (96 GB). Preparing it costs nothing. AWS bills it only while it runs.

> **Status, 2026-12-25** — Deployed on the reference cluster. The first GPU machine was ready within two minutes and offered its GPU after six. Pausing it is described [below](#operations).

## Architecture

Argo CD owns the [settings](instance/settings.yaml): instance type, disk size, node label and taint. The zones, the image and the cluster’s name are known only on the cluster, so the deployment [turns the settings](../../../../deployment/lib/platform/gpu.sh) into one MachineSet for each zone that has base workers, always with zero replicas.

The MachineSets are not manifests. Their network, image and identity belong to one cluster, so the script copies them from the base workers and keeps them out of Git.

The taint `nvidia-gpu-only` keeps ordinary work off the expensive machine. Kueue adds the matching toleration to admitted models. The approved limit is one GPU worker.

**A second worker for a candidate** — The optional stage [prepare-candidate](../../../../deployment/README.md#compare-a-candidate) selects [overlays/candidate](overlays/candidate/settings.yaml). It adds one more MachineSet for each zone, of the same type and also with zero replicas. Its nodes carry the label `nvidia-rtxpro6000-candidate`. So the promoted model never moves there, a candidate never takes its GPU, and each worker starts and stops alone. The limit is one of each.

## Dependencies

No other component. It needs an OpenShift cluster on AWS with base workers. AWS quota for G instances is zero in a new account, and one machine needs 8 vCPU. With a candidate it is 16. The quota is called **Running On-Demand G and VT instances**. Check it in AWS or with RHDP, because the cluster cannot show it. AWS shows free capacity to nobody in advance, so only the start tells.

## Deploy

Review the plan, then deploy. [Deployment](../../../../deployment/README.md#deploy) explains the commands and exit codes.

```bash
./deployment/deploy.sh plan operators-and-infrastructure
```

```bash
./deployment/deploy.sh apply operators-and-infrastructure
```

## Verify

```bash
./deployment/deploy.sh validate --component platform-gpu-workers
```

No manifest in Git describes these MachineSets, so a [step of its own](../../../../deployment/lib/platform/gpu.sh) compares each one with the settings and counts the workers. Paused capacity is pending. Later stages can still be deployed.

## Operations

Starting a GPU needs approval of its cost, about $3.36 an hour in us-east-2 in December 2026, plus its disk. The command [gpu](../../../../deployment/README.md#pause-and-resume-the-gpu) shows, pauses and resumes it.

```bash
./deployment/deploy.sh gpu status
```

```bash
./deployment/deploy.sh gpu resume --zone <availability zone> --accept-cost
```

```bash
./deployment/deploy.sh gpu pause
```

- **Pause** stops this project’s models, waits until no pod holds a GPU, then removes the machine and waits until OpenShift reports it gone, which happens only after AWS ended the instance. If someone else’s work still holds it, the machine stays and the command says so.
- **Resume** starts one machine in the zone you name, waits until its node offers the GPU, then starts the models. If AWS refuses the machine, the command fails. Pause, then try another zone. Nothing pauses it for you, and AWS bills a machine that arrives later.
- **During a deployment** — `apply --gpu <zone>` starts the same machine at stage 01, before the driver and the model need it. If AWS refuses it, the deployment stops there. A missing quota makes the Machine `Failed`. Without capacity it stays `Provisioning` and OpenShift keeps asking, so the check reads the condition `MachineCreation` too. This follows from the [source for 5.0](https://github.com/openshift/machine-api-provider-aws/blob/release-5.0/pkg/actuators/machine/instances.go), has not happened live, and no Red Hat page describing it was found. Without the option the model stays stopped.
- **Before a shutdown of the environment**, pause. RHDP may not stop machines that were added later, or may stop them and [not start them again](../../../../deployment/README.md#return-after-a-shutdown).
- **After an upgrade of the base workers**, pause and deploy the stage again, which copies the new image.

## Recovery and removal

An interrupted run continues with the same command. On a rebuilt cluster, the deployment derives new MachineSets. A changed setting reaches a MachineSet only while it has zero replicas.

For removal, pause first, then delete the MachineSets that carry the label `app.kubernetes.io/component=platform-gpu-workers`. Removal needs owner approval.

## Product alignment

**OpenShift 5.0** · Documentation reviewed 2026-12-23

GPU capacity is mandatory. AWS is the initial example. Platform manages model hardware profiles under [inference services](../hardware-profiles/README.md). [platform-gpu-workers ownership](../../ARCHITECTURE.md#component-inventory-and-ownership) · [ADR 0002](../../../../docs/decisions/0002-mandatory-gpu-infrastructure.md)

| Setting | Red Hat section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Machine selection | [AWS GPU nodes](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/optimize-nvidia_gpu_aws_adding_a_gpu_node) | Use a cluster-specific compute MachineSet as the reference. Check accelerator support, availability zone and cloud quota. | Live, 2026-12-25. One `g7e.2xlarge` runs in the zone that was named. | Aligned |
| Instance type | [NVIDIA on AWS](https://docs.nvidia.com/datacenter/cloud-native/openshift/latest/index.html) | **Deviation GPU-1.** NVIDIA’s page on OpenShift on AWS does not name `g7e` or the RTX PRO 6000. | Detect the GPU, then run the model. | Deviation |
| Capacity | [Create a compute MachineSet](https://docs.redhat.com/en/documentation/openshift_container_platform/5.0/deploy-shared_machineset_creating_aws) | Keep cluster-specific infrastructure values in the environment configuration. | Live, 2026-12-25. The MachineSet reached one ready machine, and its node became Ready. | Aligned |

## Limitations

- **GPU-1, approved by the owner on 2026-12-24 in Task 005** — The combination of `g7e.2xlarge`, RTX PRO 6000 and OpenShift on AWS is not listed by NVIDIA. It affects the Foundation profile. Support for problems specific to this combination may be limited. Review it when NVIDIA’s list changes, or replace the instance type if the driver or the model fails.
- One GPU is a single point of failure. A model is unavailable during an update of the node.
- The price is a public list price. Check the current one before each approval.
