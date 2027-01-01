#!/usr/bin/env bash
# Creates four kind clusters (one management, three managed), installs Sveltos
# on the management cluster and registers the managed clusters.
# cluster3 runs an older Kubernetes version on purpose, to show how Sveltos
# reports and labels it.
#
# Kubeconfig files are written to $WORKDIR. ~/.kube/config is never touched.
set -euo pipefail

WORKDIR="${WORKDIR:-$(cd "$(dirname "$0")" && pwd)/kubeconfigs}"
SVELTOS_CHART_VERSION="${SVELTOS_CHART_VERSION:-1.19.1}"
OLD_NODE_IMAGE="${OLD_NODE_IMAGE:-kindest/node:v1.34.0}"
mkdir -p "${WORKDIR}"

MGMT_KUBECONFIG="${WORKDIR}/mgmt.kubeconfig"

kind create cluster --name mgmt --kubeconfig "${WORKDIR}/mgmt.kubeconfig"
kind create cluster --name cluster1 --kubeconfig "${WORKDIR}/cluster1.kubeconfig"
kind create cluster --name cluster2 --kubeconfig "${WORKDIR}/cluster2.kubeconfig"
kind create cluster --name cluster3 --image "${OLD_NODE_IMAGE}" --kubeconfig "${WORKDIR}/cluster3.kubeconfig"

# Sveltos in the management cluster reaches the managed clusters over the
# docker network, so it needs the internal kubeconfig.
for name in cluster1 cluster2 cluster3; do
  kind get kubeconfig --name "${name}" --internal > "${WORKDIR}/${name}.internal.kubeconfig"
done

export KUBECONFIG="${MGMT_KUBECONFIG}"

helm repo add projectsveltos https://projectsveltos.github.io/helm-charts
helm repo update projectsveltos
# The outdated-chart check runs once an hour by default. One minute lets the
# demo show "show helm-updates" without waiting.
helm install projectsveltos projectsveltos/projectsveltos \
  --version "${SVELTOS_CHART_VERSION}" \
  --set addonController.controller.extraArgs.helm-chart-update-check-interval=1m \
  --namespace projectsveltos --create-namespace --wait

kubectl create namespace demo
for name in cluster1 cluster2 cluster3; do
  sveltosctl register cluster --namespace=demo --cluster="${name}" \
    --kubeconfig="${WORKDIR}/${name}.internal.kubeconfig" --labels=env=demo
done

echo
echo "Done. Use the management cluster with:"
echo "  export KUBECONFIG=${MGMT_KUBECONFIG}"
