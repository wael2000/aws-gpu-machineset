#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"
GPU_OPERATOR_CHANNEL="${GPU_OPERATOR_CHANNEL:-v26.3}"

echo "==> Installing NVIDIA GPU Operator (channel: ${GPU_OPERATOR_CHANNEL})"

# Patch channel if different from default in manifest
sed "s/channel: v26.3/channel: ${GPU_OPERATOR_CHANNEL}/" \
  "${MANIFESTS_DIR}/gpu-operator.yaml" | oc apply -f -

echo "==> Waiting for GPU Operator CSV..."
GPU_CSV=$(oc get csv -n nvidia-gpu-operator -o jsonpath='{.items[0].metadata.name}')
oc wait csv/"${GPU_CSV}" -n nvidia-gpu-operator \
  --for=jsonpath='{.status.phase}'=Succeeded \
  --timeout=300s

echo "GPU Operator installed successfully."
