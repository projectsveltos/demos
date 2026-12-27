#!/usr/bin/env bash
# Creates three kind clusters (one management, two managed), installs Sveltos
# on the management cluster and registers the managed clusters.
#
# Kubeconfig files are written to $WORKDIR. ~/.kube/config is never touched.
set -euo pipefail

WORKDIR="${WORKDIR:-$(cd "$(dirname "$0")" && pwd)/kubeconfigs}"
mkdir -p "${WORKDIR}"

MGMT_KUBECONFIG="${WORKDIR}/mgmt.kubeconfig"

for name in mgmt cluster1 cluster2; do
  kind create cluster --name "${name}" --kubeconfig "${WORKDIR}/${name}.kubeconfig"
done

# Sveltos in the management cluster reaches the managed clusters over the
# docker network, so it needs the internal kubeconfig.
for name in cluster1 cluster2; do
  kind get kubeconfig --name "${name}" --internal > "${WORKDIR}/${name}.internal.kubeconfig"
done

export KUBECONFIG="${MGMT_KUBECONFIG}"

helm repo add projectsveltos https://projectsveltos.github.io/helm-charts
helm repo update projectsveltos
helm install projectsveltos projectsveltos/projectsveltos \
  --namespace projectsveltos --create-namespace --wait

kubectl create namespace demo
for name in cluster1 cluster2; do
  sveltosctl register cluster --namespace=demo --cluster="${name}" \
    --kubeconfig="${WORKDIR}/${name}.internal.kubeconfig" --labels=env=demo
done

echo
echo "Done. Use the management cluster with:"
echo "  export KUBECONFIG=${MGMT_KUBECONFIG}"
