# One add-on, many clusters

Deploy one Helm chart to a set of clusters with a single Sveltos `ClusterProfile`, then add one more cluster by changing a label.

![Sveltos: one add-on on several clusters](images/demo.gif)

Without Sveltos, installing the same chart on several clusters means running `helm install` once per cluster, with the right kubeconfig each time, and remembering to do it again for every cluster you create later. With Sveltos, you describe the add-on once and say which clusters should get it with a label selector. Sveltos installs the chart on every matching cluster, and it keeps doing so for clusters that match later.

![Architecture](images/architecture.png)

This demo uses [cert-manager](https://cert-manager.io) as the add-on, and three local kind clusters: one management cluster where Sveltos runs, and two managed clusters that receive the add-on. A third managed cluster joins at the end.

## Prerequisites

* [Docker](https://docs.docker.com/get-docker/)
* [kind](https://kind.sigs.k8s.io/)
* [kubectl](https://kubernetes.io/docs/tasks/tools/)
* [Helm](https://helm.sh/docs/intro/install/)
* [sveltosctl](https://docs.projectsveltos.io/main/getting_started/sveltosctl/sveltosctl/)

## Step 1: Create the clusters and install Sveltos

```
./setup.sh
```

The script creates three kind clusters (`mgmt`, `cluster1`, `cluster2`), installs Sveltos in `mgmt` with its Helm chart, and registers `cluster1` and `cluster2` with Sveltos in the `demo` namespace, both with the label `env=demo`.

Kubeconfig files are written to the `kubeconfigs` directory next to the script. Your `~/.kube/config` is not touched. Point kubectl and sveltosctl at the management cluster:

```
export KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig
```

Check that both clusters are registered and have the label:

```
kubectl get sveltoscluster -n demo --show-labels
NAME       READY   VERSION   AGE   SHARD   LABELS
cluster1   true    v1.37.0   19s           env=demo,projectsveltos.io/k8s-version=v1.37.0,sveltos-agent=present
cluster2   true    v1.37.0   19s           env=demo,projectsveltos.io/k8s-version=v1.37.0,sveltos-agent=present
```

## Step 2: Deploy cert-manager with one ClusterProfile

[clusterprofile.yaml](clusterprofile.yaml):

```yaml
apiVersion: config.projectsveltos.io/v1beta1
kind: ClusterProfile
metadata:
  name: deploy-cert-manager
spec:
  clusterSelector:
    matchLabels:
      env: demo
  helmCharts:
  - repositoryURL: https://charts.jetstack.io
    repositoryName: jetstack
    chartName: jetstack/cert-manager
    chartVersion: v1.22.0
    releaseName: cert-manager
    releaseNamespace: cert-manager
    helmChartAction: Install
    values: |
      crds:
        enabled: true
```

`clusterSelector` picks every cluster labeled `env=demo`. `helmCharts` describes the release to install on each of them. Apply it:

```
kubectl apply -f clusterprofile.yaml
```

After a short wait, ask Sveltos what it deployed:

```
sveltosctl show addons
┌───────────────┬───────────────┬──────────────┬──────────────┬─────────┬───────────────────────────────┬─────────────────┬────────────────────────────────────┐
│    CLUSTER    │ RESOURCE TYPE │  NAMESPACE   │     NAME     │ VERSION │             TIME              │ DEPLOYMENT TYPE │              PROFILES              │
├───────────────┼───────────────┼──────────────┼──────────────┼─────────┼───────────────────────────────┼─────────────────┼────────────────────────────────────┤
│ demo/cluster1 │ helm chart    │ cert-manager │ cert-manager │ v1.22.0 │ 2026-12-27 17:05:09 +0100 CET │ Managed cluster │ ClusterProfile/deploy-cert-manager │
│ demo/cluster2 │ helm chart    │ cert-manager │ cert-manager │ v1.22.0 │ 2026-12-27 17:05:09 +0100 CET │ Managed cluster │ ClusterProfile/deploy-cert-manager │
└───────────────┴───────────────┴──────────────┴──────────────┴─────────┴───────────────────────────────┴─────────────────┴────────────────────────────────────┘
```

You can confirm it directly on a managed cluster:

```
kubectl --kubeconfig kubeconfigs/cluster1.kubeconfig get pods -n cert-manager
NAME                                       READY   STATUS    RESTARTS   AGE
cert-manager-6fdc8fd6dd-x47nb              1/1     Running   0          22s
cert-manager-cainjector-694d8fbcf6-cp8jc   1/1     Running   0          22s
cert-manager-webhook-d6465bf95-682bp       1/1     Running   0          22s
```

## Step 3: Add a third cluster

Create a third kind cluster and register it with a different label, `env=staging`:

```
kind create cluster --name cluster3 --kubeconfig kubeconfigs/cluster3.kubeconfig
kind get kubeconfig --name cluster3 --internal > kubeconfigs/cluster3.internal.kubeconfig

sveltosctl register cluster --namespace=demo --cluster=cluster3 \
    --kubeconfig=kubeconfigs/cluster3.internal.kubeconfig --labels=env=staging
```

The cluster is registered but does not match the selector, so nothing is deployed to it. `sveltosctl show addons` still lists only `cluster1` and `cluster2`.

Now change the label:

```
kubectl label sveltoscluster cluster3 -n demo env=demo --overwrite
```

Within about a minute cert-manager is installed on `cluster3`, with no change to the ClusterProfile:

```
sveltosctl show addons
┌───────────────┬───────────────┬──────────────┬──────────────┬─────────┬───────────────────────────────┬─────────────────┬────────────────────────────────────┐
│    CLUSTER    │ RESOURCE TYPE │  NAMESPACE   │     NAME     │ VERSION │             TIME              │ DEPLOYMENT TYPE │              PROFILES              │
├───────────────┼───────────────┼──────────────┼──────────────┼─────────┼───────────────────────────────┼─────────────────┼────────────────────────────────────┤
│ demo/cluster1 │ helm chart    │ cert-manager │ cert-manager │ v1.22.0 │ 2026-12-27 17:05:09 +0100 CET │ Managed cluster │ ClusterProfile/deploy-cert-manager │
│ demo/cluster2 │ helm chart    │ cert-manager │ cert-manager │ v1.22.0 │ 2026-12-27 17:05:09 +0100 CET │ Managed cluster │ ClusterProfile/deploy-cert-manager │
│ demo/cluster3 │ helm chart    │ cert-manager │ cert-manager │ v1.22.0 │ 2026-12-27 17:05:59 +0100 CET │ Managed cluster │ ClusterProfile/deploy-cert-manager │
└───────────────┴───────────────┴──────────────┴──────────────┴─────────┴───────────────────────────────┴─────────────────┴────────────────────────────────────┘
```

Removing the label has the opposite effect: Sveltos uninstalls the chart from that cluster. Helm leaves the cert-manager CRDs and the namespace in place, which is Helm's normal behavior for CRDs.

## Clean up

```
./cleanup.sh
```

This deletes the four kind clusters and the `kubeconfigs` directory.

## Files

| File | Purpose |
|------|---------|
| `setup.sh` | Creates the kind clusters, installs Sveltos, registers `cluster1` and `cluster2` |
| `cleanup.sh` | Deletes the kind clusters and the kubeconfig files |
| `clusterprofile.yaml` | The ClusterProfile that deploys cert-manager |
| `demo.tape` | [vhs](https://github.com/charmbracelet/vhs) script that records `images/demo.gif` |
| `images/architecture.svg` | Source of `images/architecture.png` |

To record the GIF again, run `./setup.sh`, create `cluster3` as shown in step 3 (without registering it), and run `vhs demo.tape` from this directory.

## Where to go next

* [ClusterProfile documentation](https://docs.projectsveltos.io/main/addons/addons/)
* [Helm charts with Sveltos](https://docs.projectsveltos.io/main/addons/helm_charts/)
* [Other demos](../README.md)
