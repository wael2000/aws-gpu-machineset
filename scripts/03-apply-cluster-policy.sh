#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"

echo "==> Applying ClusterPolicy"
oc apply -f "${MANIFESTS_DIR}/cluster-policy.yaml"

echo "==> Waiting for ClusterPolicy to become ready..."
for i in $(seq 1 60); do
  STATE=$(oc get clusterpolicy cluster-policy -o jsonpath='{.status.state}' 2>/dev/null || echo "")
  if [[ "${STATE}" == "ready" ]]; then
    echo "ClusterPolicy is ready."
    exit 0
  fi
  echo "  state=${STATE:-pending} (${i}/60)"
  sleep 10
done

echo "WARNING: ClusterPolicy not ready yet. Driver pods may still be installing."
oc get clusterpolicy cluster-policy -o yaml | tail -20
