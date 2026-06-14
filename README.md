# AWS GPU MachineSet for OpenShift

Manifests and scripts to add GPU worker nodes to an OpenShift 4.x cluster on AWS, install the NVIDIA GPU Operator, and verify GPU scheduling.

## Prerequisites

- OpenShift 4.10+ cluster on AWS (IPI/UPI)
- `oc` CLI logged in as cluster-admin
- AWS GPU instance quota in your region/AZ
- An existing worker MachineSet to use as a template

## Quick start

```bash
export CLUSTER_ID=cluster-ll72t-snbk6          # infrastructure name
export REGION=us-east-2
export AZ=us-east-2a
export INSTANCE_TYPE=g4dn.xlarge               # e.g. g4dn.xlarge, g5.xlarge
export GPU_REPLICAS=1
export GPU_OPERATOR_CHANNEL=v26.3              # match your OCP version

./scripts/install-all.sh
```

Or run steps individually:

```bash
./scripts/01-install-nfd.sh
./scripts/02-install-gpu-operator.sh
./scripts/03-apply-cluster-policy.sh
./scripts/04-create-gpu-machineset.sh
./scripts/05-verify-gpu.sh
```

## What gets installed

| Component | Namespace | Purpose |
|-----------|-----------|---------|
| Node Feature Discovery (NFD) | `openshift-nfd` | Detects GPU PCI devices and RHCOS OS labels |
| NVIDIA GPU Operator | `nvidia-gpu-operator` | Driver, toolkit, device plugin, DCGM |
| ClusterPolicy | cluster-scoped | Configures GPU operator operands |
| GPU MachineSet | `openshift-machine-api` | Provisions EC2 GPU instances |

## GPU workload scheduling

```yaml
nodeSelector:
  nvidia.com/gpu.present: "true"
tolerations:
  - key: nvidia.com/gpu
    operator: Equal
    value: "true"
    effect: NoSchedule
resources:
  limits:
    nvidia.com/gpu: 1
```

## Useful commands

```bash
# Scale GPU nodes
oc scale machineset ${CLUSTER_ID}-gpu-${AZ} -n openshift-machine-api --replicas=2

# Check GPU nodes
oc get nodes -l nvidia.com/gpu.present=true

# Run GPU test
oc apply -f manifests/gpu-test-pod.yaml
oc logs gpu-test
```

## Instance types (common)

| Type | GPU | Use case |
|------|-----|----------|
| `g4dn.xlarge` | 1x T4 | Dev/test, inference |
| `g5.xlarge` | 1x A10G | Larger inference |
| `p3.2xlarge` | 1x V100 | Training |

## Files

```
manifests/
  nfd-operator.yaml          # Node Feature Discovery operator
  gpu-operator.yaml          # NVIDIA GPU Operator subscription
  cluster-policy.yaml        # ClusterPolicy for driver/device plugin
  gpu-test-pod.yaml          # CUDA vector-add verification pod
scripts/
  01-install-nfd.sh
  02-install-gpu-operator.sh
  03-apply-cluster-policy.sh
  04-create-gpu-machineset.sh
  05-verify-gpu.sh
  install-all.sh
```
