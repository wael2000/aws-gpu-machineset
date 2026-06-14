#!/usr/bin/env bash
set -euo pipefail

# Creates a GPU MachineSet by cloning an existing worker MachineSet and patching
# GPU-specific fields (instance type, labels, taints).
#
# Required env vars:
#   CLUSTER_ID     - infrastructure name (e.g. cluster-ll72t-snbk6)
#   AZ             - availability zone suffix (e.g. us-east-2a)
#   INSTANCE_TYPE  - EC2 GPU instance type (e.g. g4dn.xlarge)
#
# Optional:
#   GPU_REPLICAS   - default 1
#   WORKER_MS      - source worker MachineSet name (auto-detected if unset)

CLUSTER_ID="${CLUSTER_ID:?Set CLUSTER_ID (e.g. cluster-ll72t-snbk6)}"
AZ="${AZ:?Set AZ (e.g. us-east-2a)}"
INSTANCE_TYPE="${INSTANCE_TYPE:?Set INSTANCE_TYPE (e.g. g4dn.xlarge)}"
GPU_REPLICAS="${GPU_REPLICAS:-1}"
NS="openshift-machine-api"
GPU_MS_NAME="${CLUSTER_ID}-gpu-${AZ}"

if [[ -z "${WORKER_MS:-}" ]]; then
  WORKER_MS=$(oc get machinesets -n "${NS}" \
    -l machine.openshift.io/cluster-api-cluster="${CLUSTER_ID}" \
    -o jsonpath='{.items[?(@.spec.template.metadata.labels.machine\.openshift\.io/cluster-api-machine-role=="worker")].metadata.name}' \
    | awk '{print $1}')
fi

if [[ -z "${WORKER_MS}" ]]; then
  echo "ERROR: Could not find a worker MachineSet. Set WORKER_MS explicitly."
  exit 1
fi

echo "==> Cloning worker MachineSet: ${WORKER_MS}"
echo "==> Creating GPU MachineSet:   ${GPU_MS_NAME}"
echo "    instanceType=${INSTANCE_TYPE}  replicas=${GPU_REPLICAS}  az=${AZ}"

export GPU_MS_NAME CLUSTER_ID INSTANCE_TYPE GPU_REPLICAS

oc get machineset "${WORKER_MS}" -n "${NS}" -o json | python3 -c "
import json, sys, os

ms = json.load(sys.stdin)
name = os.environ['GPU_MS_NAME']
instance_type = os.environ['INSTANCE_TYPE']
replicas = int(os.environ['GPU_REPLICAS'])

# Strip server-managed fields
for key in ('resourceVersion', 'uid', 'creationTimestamp', 'generation',
            'managedFields', 'selfLink', 'status'):
    ms.get('metadata', {}).pop(key, None)
    ms.get('spec', {}).get('template', {}).get('spec', {}).get('providerSpec', {}).get('value', {}).get('metadata', {}).pop(key, None)

ms['metadata']['name'] = name
ms['metadata']['annotations'] = {
    'capacity.cluster-autoscaler.kubernetes.io/labels': 'kubernetes.io/arch=amd64',
    'machine.openshift.io/GPU': '1',
}
ms['spec']['replicas'] = replicas
ms['spec']['selector']['matchLabels']['machine.openshift.io/cluster-api-machineset'] = name
ms['spec']['template']['metadata']['labels']['machine.openshift.io/cluster-api-machineset'] = name

# GPU node labels and taint
tmpl_meta = ms['spec']['template']['spec'].setdefault('metadata', {})
tmpl_meta['labels'] = {
    'node-role.kubernetes.io/worker': '',
    'node.openshift.io/os_id': 'rhcos',
    'nvidia.com/gpu.present': 'true',
}
ms['spec']['template']['spec']['taints'] = [{
    'key': 'nvidia.com/gpu',
    'value': 'true',
    'effect': 'NoSchedule',
}]

# GPU instance type
ps = ms['spec']['template']['spec']['providerSpec']['value']
ps['instanceType'] = instance_type

json.dump(ms, sys.stdout)
" | oc apply -f -

echo "==> Waiting for GPU machine to become Running..."
for i in $(seq 1 60); do
  PHASE=$(oc get machines -n "${NS}" \
    -l machine.openshift.io/cluster-api-machineset="${GPU_MS_NAME}" \
    -o jsonpath='{.items[0].status.phase}' 2>/dev/null || echo "")
  if [[ "${PHASE}" == "Running" ]]; then
    echo "GPU machine is Running."
    break
  fi
  echo "  phase=${PHASE:-pending} (${i}/60)"
  sleep 15
done

oc get machinesets -n "${NS}" "${GPU_MS_NAME}"
oc get machines -n "${NS}" -l machine.openshift.io/cluster-api-machineset="${GPU_MS_NAME}"
