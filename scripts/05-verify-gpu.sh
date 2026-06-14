#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"

echo "==> MachineSets"
oc get machinesets -n openshift-machine-api

echo ""
echo "==> GPU nodes"
oc get nodes -l nvidia.com/gpu.present=true -o wide 2>/dev/null || echo "No GPU nodes found."

echo ""
echo "==> GPU capacity on nodes"
for NODE in $(oc get nodes -l nvidia.com/gpu.present=true -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  GPU=$(oc get node "${NODE}" -o jsonpath='{.status.capacity.nvidia\.com/gpu}')
  echo "  ${NODE}: nvidia.com/gpu=${GPU:-not yet available}"
done

echo ""
echo "==> GPU Operator daemonsets"
oc get daemonsets -n nvidia-gpu-operator 2>/dev/null || echo "No daemonsets yet."

echo ""
echo "==> ClusterPolicy"
oc get clusterpolicy cluster-policy -o jsonpath='state={.status.state}{"\n"}' 2>/dev/null || echo "ClusterPolicy not found."

if [[ "${RUN_GPU_TEST:-false}" == "true" ]]; then
  echo ""
  echo "==> Running GPU test pod"
  oc delete pod gpu-test --ignore-not-found
  oc apply -f "${MANIFESTS_DIR}/gpu-test-pod.yaml"
  oc wait pod/gpu-test --for=condition=Ready --timeout=120s 2>/dev/null || true
  for i in $(seq 1 30); do
    PHASE=$(oc get pod gpu-test -o jsonpath='{.status.phase}' 2>/dev/null || echo "")
    if [[ "${PHASE}" == "Succeeded" || "${PHASE}" == "Failed" ]]; then
      break
    fi
    sleep 5
  done
  echo "--- gpu-test logs ---"
  oc logs gpu-test 2>&1 | tail -10
fi
