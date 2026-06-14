#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"

echo "==> Installing Node Feature Discovery operator"
oc apply -f "${MANIFESTS_DIR}/nfd-operator.yaml"

echo "==> Waiting for NFD operator CSV..."
NFD_CSV=$(oc get csv -n openshift-nfd -o jsonpath='{.items[0].metadata.name}')
oc wait csv/"${NFD_CSV}" -n openshift-nfd \
  --for=jsonpath='{.status.phase}'=Succeeded \
  --timeout=300s

echo "==> Waiting for NFD worker pods..."
oc wait pod -n openshift-nfd -l app=nfd-worker --for=condition=Ready --timeout=300s

echo "NFD installed successfully."
