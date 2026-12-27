#!/usr/bin/env bash
# Deletes the three kind clusters and the kubeconfig files created by setup.sh.
set -euo pipefail

WORKDIR="${WORKDIR:-$(cd "$(dirname "$0")" && pwd)/kubeconfigs}"

for name in mgmt cluster1 cluster2 cluster3; do
  kind delete cluster --name "${name}"
done

rm -rf "${WORKDIR}"
