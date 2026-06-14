#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "============================================"
echo " OpenShift AWS GPU MachineSet - Full Install"
echo "============================================"

"${SCRIPT_DIR}/01-install-nfd.sh"
"${SCRIPT_DIR}/02-install-gpu-operator.sh"
"${SCRIPT_DIR}/03-apply-cluster-policy.sh"
"${SCRIPT_DIR}/04-create-gpu-machineset.sh"

echo ""
echo "==> Waiting for GPU driver daemonsets (up to 10 min)..."
for i in $(seq 1 40); do
  READY=$(oc get daemonset nvidia-driver-daemonset -n nvidia-gpu-operator \
    -o jsonpath='{.status.numberReady}' 2>/dev/null || echo "0")
  DESIRED=$(oc get daemonset -n nvidia-gpu-operator \
    -o jsonpath='{.items[?(@.metadata.name=~"nvidia-driver.*")].status.desiredNumberScheduled}' 2>/dev/null | awk '{print $1}')
  GPU=$(oc get nodes -l nvidia.com/gpu.present=true \
    -o jsonpath='{.items[0].status.capacity.nvidia\.com/gpu}' 2>/dev/null || echo "")
  echo "  driver ready=${READY}/${DESIRED:-?}  nvidia.com/gpu=${GPU:-pending} (${i}/40)"
  if [[ -n "${GPU}" && "${GPU}" != "0" ]]; then
    echo "GPU capacity detected."
    break
  fi
  sleep 15
done

RUN_GPU_TEST=true "${SCRIPT_DIR}/05-verify-gpu.sh"

echo ""
echo "Done."
