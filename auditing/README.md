# Auditing a fleet with Sveltos

What is deployed in which cluster, and since when? Which charts are outdated? Who changed something by hand? Where is this image running? Which images have critical vulnerabilities? Sveltos answers these questions for every cluster it manages, from the management cluster, with the same objects you already use to deploy.

This demo builds a small fleet with kind (one management cluster, three managed clusters) and goes through seven audit questions. Each section starts with the problem, then shows the Sveltos solution, then says what it gives you when you manage many clusters. Everything shown here was run on kind: the commands, the YAML and the output.

![One question for the whole fleet](images/fleet-why.png)

The diagrams in this post, including the ones that open each section, show the idea. They are illustrations, not output. The GIFs and the output blocks are real, recorded on kind.

## Prerequisites

* [Docker](https://docs.docker.com/get-docker/)
* [kind](https://kind.sigs.k8s.io/)
* [kubectl](https://kubernetes.io/docs/tasks/tools/)
* [Helm](https://helm.sh/docs/intro/install/)
* [sveltosctl](https://docs.projectsveltos.io/main/getting_started/sveltosctl/sveltosctl/) **v1.19.0 or later**. These `show` commands are recent: the output in this demo comes from v1.19.0.

## Setup

The demo builds this: Sveltos in the management cluster, three managed clusters, and the objects that deploy things and look for things.

![Architecture](images/architecture.png)

```
./setup.sh
```

The script creates four kind clusters (`mgmt`, `cluster1`, `cluster2`, `cluster3`), installs Sveltos in `mgmt` with its Helm chart, and registers the three managed clusters in the `demo` namespace with the label `env=demo`. `cluster3` runs an older Kubernetes version on purpose.

Kubeconfig files are written to the `kubeconfigs` directory. Your `~/.kube/config` is not touched. Point kubectl and sveltosctl at the management cluster, and keep a variable for `cluster1`, which we use later:

```
export KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig
export C1=kubeconfigs/cluster1.kubeconfig
```

```
kubectl get sveltosclusters -n demo
```
```
NAME       READY   VERSION   AGE     SHARD
cluster1   true    v1.37.0   2m35s   
cluster2   true    v1.37.0   2m35s   
cluster3   true    v1.34.0   2m35s   
```

One more setting in `setup.sh` is only there to keep the demo short: Sveltos checks Helm charts for newer versions once an hour, and the script sets the interval to one minute (`--helm-chart-update-check-interval=1m`).

## 1. What is deployed in which cluster, and since when?

![What is deployed in each cluster, and since when?](images/ask-deployed.png)

**The problem.** A new cluster, a new chart version, a hand edit: after a few months nobody can say for sure what runs where. Answering means logging in to each cluster in turn.

**With Sveltos.** Everything Sveltos deploys is described by a `ClusterProfile`, so Sveltos already knows. [yaml/01-cert-manager.yaml](yaml/01-cert-manager.yaml) and [yaml/02-ingress-nginx.yaml](yaml/02-ingress-nginx.yaml) deploy two charts, pinned to a version, to every cluster labeled `env=demo`:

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
    chartVersion: v1.21.3
    releaseName: cert-manager
    releaseNamespace: cert-manager
    helmChartAction: Install
    values: |
      crds:
        enabled: true
```

```
kubectl apply -f yaml/01-cert-manager.yaml -f yaml/02-ingress-nginx.yaml
```

Then ask Sveltos:

```
sveltosctl show addons
```
```
┌───────────────┬─────────────────────────────────────┬───────────┬───────────────┬───────────────┬─────────┬──────────────────────┬─────────────────┐
│    CLUSTER    │              PROFILES               │   KIND    │   NAMESPACE   │     NAME      │ VERSION │         TIME         │ DEPLOYMENT TYPE │
├───────────────┼─────────────────────────────────────┼───────────┼───────────────┼───────────────┼─────────┼──────────────────────┼─────────────────┤
│ demo/cluster1 │ ClusterProfile/deploy-cert-manager  │ HelmChart │ cert-manager  │ cert-manager  │ v1.21.3 │ 2026-12-31T09:05:23Z │ Managed cluster │
│ demo/cluster1 │ ClusterProfile/deploy-ingress-nginx │ HelmChart │ ingress-nginx │ ingress-nginx │ 4.14.5  │ 2026-12-31T09:05:23Z │ Managed cluster │
│ demo/cluster2 │ ClusterProfile/deploy-cert-manager  │ HelmChart │ cert-manager  │ cert-manager  │ v1.21.3 │ 2026-12-31T09:05:23Z │ Managed cluster │
│ demo/cluster2 │ ClusterProfile/deploy-ingress-nginx │ HelmChart │ ingress-nginx │ ingress-nginx │ 4.14.5  │ 2026-12-31T09:05:23Z │ Managed cluster │
│ demo/cluster3 │ ClusterProfile/deploy-ingress-nginx │ HelmChart │ ingress-nginx │ ingress-nginx │ 4.14.5  │ 2026-12-31T09:05:23Z │ Managed cluster │
│ demo/cluster3 │ ClusterProfile/deploy-cert-manager  │ HelmChart │ cert-manager  │ cert-manager  │ v1.21.3 │ 2026-12-31T09:05:23Z │ Managed cluster │
└───────────────┴─────────────────────────────────────┴───────────┴───────────────┴───────────────┴─────────┴──────────────────────┴─────────────────┘
```

One row per resource per cluster: which profile deployed it, the chart version, and when it was last deployed (UTC). You can confirm directly on a managed cluster:

```
kubectl --kubeconfig $C1 get pods -n cert-manager
```
```
NAME                                       READY   STATUS    RESTARTS   AGE
cert-manager-bc8ddc9f6-rrzpp               1/1     Running   0          20m
cert-manager-cainjector-557444dc8d-tj4zh   1/1     Running   0          20m
cert-manager-webhook-bf7f8b575-vnlj8       1/1     Running   0          20m
```

![What is deployed where](images/01-deployed.gif)

**On a fleet.** One command, every cluster, no kubeconfig juggling. The PROFILES column also tells you why something is there, which is what you need when a resource should not be.

## 2. Which charts are outdated?

![Which charts are outdated, and where?](images/ask-charts.png)

**The problem.** Charts age. Checking each release in each cluster against its upstream repository does not scale, so it does not happen.

**With Sveltos.** Sveltos periodically compares every deployed chart with the latest versions in its repository:

```
sveltosctl show helm-updates
```
```
┌───────────────┬───────────────┬───────────────┬─────────────────┬───────────────┬─────────────────────┐
│    CLUSTER    │   NAMESPACE   │     NAME      │ CURRENT VERSION │ NEWER VERSION │ NEWER PATCH VERSION │
├───────────────┼───────────────┼───────────────┼─────────────────┼───────────────┼─────────────────────┤
│ demo/cluster1 │ cert-manager  │ cert-manager  │ v1.21.3         │ 1.22.0        │ 1.21.4              │
│ demo/cluster1 │ ingress-nginx │ ingress-nginx │ 4.14.5          │ 4.15.1        │                     │
│ demo/cluster2 │ cert-manager  │ cert-manager  │ v1.21.3         │ 1.22.0        │ 1.21.4              │
│ demo/cluster2 │ ingress-nginx │ ingress-nginx │ 4.14.5          │ 4.15.1        │                     │
│ demo/cluster3 │ ingress-nginx │ ingress-nginx │ 4.14.5          │ 4.15.1        │                     │
│ demo/cluster3 │ cert-manager  │ cert-manager  │ v1.21.3         │ 1.22.0        │ 1.21.4              │
└───────────────┴───────────────┴───────────────┴─────────────────┴───────────────┴─────────────────────┘
```

`NEWER VERSION` is the latest version available. `NEWER PATCH VERSION` is the latest patch of the version you run, when there is one: for cert-manager you can move to `1.21.4` without leaving the minor version. To move a whole fleet, change `chartVersion` in the profile once.

![Outdated charts](images/02-outdated-charts.gif)

**On a fleet.** The same chart pinned at the same version in 3 clusters shows up as 3 rows, and one edit of the profile fixes all 3. There is also an MCP tool, `list_outdated_helm_charts`, for AI assistants.

## 3. Which clusters run an old Kubernetes version?

![Which clusters run an old Kubernetes version?](images/ask-kubernetes.png)

**The problem.** The fleet is never on one Kubernetes version. You want to know which clusters are behind, and you want that to be something other automation can act on, not a spreadsheet.

**With Sveltos.** Every cluster registered with Sveltos is labeled with its Kubernetes version automatically:

```
kubectl get sveltosclusters -n demo -L projectsveltos.io/k8s-version
```
```
NAME       READY   VERSION   AGE   SHARD   K8S-VERSION
cluster1   true    v1.37.0   20m           v1.37.0
cluster2   true    v1.37.0   20m           v1.37.0
cluster3   true    v1.34.0   20m           v1.34.0
```

A `Classifier` turns a policy into a label. [yaml/03-outdated-kubernetes.yaml](yaml/03-outdated-kubernetes.yaml) says that any cluster older than 1.36.0 gets the label `kubernetes=outdated`:

```yaml
apiVersion: lib.projectsveltos.io/v1beta1
kind: Classifier
metadata:
  name: outdated-kubernetes
spec:
  classifierLabels:
  - key: kubernetes
    value: outdated
  kubernetesVersionConstraints:
  - comparison: LessThan
    version: 1.36.0
```

```
kubectl apply -f yaml/03-outdated-kubernetes.yaml
```
```
kubectl get sveltosclusters -n demo -L projectsveltos.io/k8s-version -L kubernetes
```
```
NAME       READY   VERSION   AGE     SHARD   K8S-VERSION   KUBERNETES
cluster1   true    v1.37.0   4m45s           v1.37.0       
cluster2   true    v1.37.0   4m45s           v1.37.0       
cluster3   true    v1.34.0   4m45s           v1.34.0       outdated
```

```
sveltosctl show classifier-labels
```
```
┌───────────────┬───────────────┬──────────┬─────────────────────┬────────────┐
│    CLUSTER    │      KEY      │  VALUE   │  CLASSIFIER / MCC   │    TYPE    │
├───────────────┼───────────────┼──────────┼─────────────────────┼────────────┤
│ demo/cluster1 │ sveltos-agent │ present  │ default-classifier  │ Classifier │
│ demo/cluster2 │ sveltos-agent │ present  │ default-classifier  │ Classifier │
│ demo/cluster3 │ sveltos-agent │ present  │ default-classifier  │ Classifier │
│ demo/cluster3 │ kubernetes    │ outdated │ outdated-kubernetes │ Classifier │
│ mgmt/mgmt     │ sveltos-agent │ present  │ default-classifier  │ Classifier │
└───────────────┴───────────────┴──────────┴─────────────────────┴────────────┘
```

![Kubernetes versions](images/03-kubernetes-versions.gif)

**On a fleet.** The label is a normal cluster label. Any `ClusterProfile` can select on it with `clusterSelector`, so "clusters older than 1.36" can get an extra policy, a notification or a stricter check, and the definition of "outdated" lives in one place.

## 4. Who changed something by hand?

![Who changed something by hand?](images/ask-drift.png)

**The problem.** Someone runs `kubectl edit` at 2 a.m. The cluster now differs from what you think you deployed, and nothing tells you.

**With Sveltos.** [yaml/04-web-app.yaml](yaml/04-web-app.yaml) deploys a small Deployment with `syncMode: ContinuousWithDriftDetection`:

```yaml
---
apiVersion: config.projectsveltos.io/v1beta1
kind: ClusterProfile
metadata:
  name: deploy-web-app
spec:
  clusterSelector:
    matchLabels:
      env: demo
  syncMode: ContinuousWithDriftDetection
  policyRefs:
  - kind: ConfigMap
    name: web-app
    namespace: default
```

```
kubectl apply -f yaml/04-web-app.yaml
```

Sveltos runs a drift detection manager in each managed cluster that watches what it deployed. Now change the Deployment by hand in `cluster1`, as someone in a hurry would: a different image and more replicas.

```
kubectl --kubeconfig $C1 set image deployment/web web=nginx:latest -n web
kubectl --kubeconfig $C1 scale deployment/web -n web --replicas=5
```

Sveltos detects the change, puts the Deployment back to the desired state, and records it:

```
sveltosctl show drift-history
```
```
┌───────────────┬───────────────────────────────┬───────────┬─────────────────┬───────────┬──────┬──────────────────────┬──────────────┐
│    CLUSTER    │            PROFILE            │  FEATURE  │      KIND       │ NAMESPACE │ NAME │       DETECTED       │ HELM RELEASE │
├───────────────┼───────────────────────────────┼───────────┼─────────────────┼───────────┼──────┼──────────────────────┼──────────────┤
│ demo/cluster1 │ ClusterProfile/deploy-web-app │ Resources │ Deployment.apps │ web       │ web  │ 2026-12-31T09:12:09Z │ -            │
└───────────────┴───────────────────────────────┴───────────┴─────────────────┴───────────┴──────┴──────────────────────┴──────────────┘
```

```
kubectl --kubeconfig $C1 get deployment web -n web -o wide
```
```
NAME   READY   UP-TO-DATE   AVAILABLE   AGE   CONTAINERS   IMAGES         SELECTOR
web    2/2     2            2           15m   web          nginx:1.27.5   app=web
```

Two replicas and `nginx:1.27.5` again. `sveltosctl show addons` also reflects it: the TIME of the `web` Deployment in `cluster1` is later than in the other clusters, because Sveltos deployed it again.

```
│    CLUSTER    │               PROFILES               │      KIND       │   NAMESPACE   │      NAME      │ VERSION │         TIME         │ DEPLOYMENT TYPE │
│ demo/cluster1 │ ClusterProfile/deploy-web-app        │ Namespace       │ -             │ web            │ -       │ 2026-12-31T09:12:19Z │ Managed cluster │
│ demo/cluster1 │ ClusterProfile/deploy-web-app        │ Deployment.apps │ web           │ web            │ -       │ 2026-12-31T09:12:19Z │ Managed cluster │
│ demo/cluster2 │ ClusterProfile/deploy-web-app        │ Namespace       │ -             │ web            │ -       │ 2026-12-31T09:10:45Z │ Managed cluster │
│ demo/cluster2 │ ClusterProfile/deploy-web-app        │ Deployment.apps │ web           │ web            │ -       │ 2026-12-31T09:10:45Z │ Managed cluster │
│ demo/cluster3 │ ClusterProfile/deploy-web-app        │ Namespace       │ -             │ web            │ -       │ 2026-12-31T09:10:45Z │ Managed cluster │
│ demo/cluster3 │ ClusterProfile/deploy-web-app        │ Deployment.apps │ web           │ web            │ -       │ 2026-12-31T09:10:45Z │ Managed cluster │
```

![Drift detection](images/04-drift.gif)

**On a fleet.** The history tells you which resource drifted, in which cluster, under which profile, and when. It does not tell you who: for that, use the Kubernetes audit log of the cluster. What it removes is the need to go looking, and the cluster does not stay wrong in the meantime.

## 5. Where is this image running? Which images does this deployment run?

![Where is this image running?](images/ask-image.png)

**The problem.** Two questions an operator asks all the time. "Where is `nginx:1.25.5` deployed?" (a base image has a problem). "Which images does the `payments` deployment run, and are they the same everywhere?" Sveltos knows what it deployed, but images also come from other tools and teams, and nobody keeps a list.

**With Sveltos.** The Sveltos agent in each cluster can evaluate a Lua function over any resources and report the result to the management cluster. [yaml/05-image-inventory.yaml](yaml/05-image-inventory.yaml) does that for every Deployment, StatefulSet and DaemonSet, in all namespaces, and puts the images of each workload in the message. A `HealthCheck` says what to look at, a `ClusterHealthCheck` says in which clusters:

```yaml
apiVersion: lib.projectsveltos.io/v1beta1
kind: HealthCheck
metadata:
  name: deployed-images
spec:
  resourceSelectors:
  - group: apps
    version: v1
    kind: Deployment
  - group: apps
    version: v1
    kind: StatefulSet
  - group: apps
    version: v1
    kind: DaemonSet
  evaluateHealth: |
    function evaluate()
      local hs = {}
      hs.status = "Healthy"
      hs.message = ""
      local reported = {}
      for _, resource in ipairs(resources) do
        local podSpec = resource.spec.template.spec
        local images = {}
        for _, c in ipairs(podSpec.containers or {}) do
          table.insert(images, c.image)
        end
        for _, c in ipairs(podSpec.initContainers or {}) do
          table.insert(images, c.image)
        end
        table.insert(reported, {resource = resource, status = "Healthy", message = table.concat(images, ", ")})
      end
      hs.resources = reported
      return hs
    end
---
apiVersion: lib.projectsveltos.io/v1beta1
kind: ClusterHealthCheck
metadata:
  name: deployed-images
spec:
  clusterSelector:
    matchLabels:
      env: demo
  livenessChecks:
  - name: deployed-images
    type: HealthCheck
    livenessSourceRef:
      kind: HealthCheck
      apiVersion: lib.projectsveltos.io/v1beta1
      name: deployed-images
  notifications:
  - name: event
    type: KubernetesEvent
```

First, create a workload that Sveltos knows nothing about, as a team using another tool would. `payments` runs `nginx:1.27.5` in `cluster1` and `nginx:1.25.5` in `cluster2` and `cluster3`:

```
for c in cluster1 cluster2 cluster3; do kubectl --kubeconfig kubeconfigs/$c.kubeconfig create namespace payments; done
kubectl --kubeconfig kubeconfigs/cluster1.kubeconfig create deployment payments -n payments --image=nginx:1.27.5
kubectl --kubeconfig kubeconfigs/cluster2.kubeconfig create deployment payments -n payments --image=nginx:1.25.5
kubectl --kubeconfig kubeconfigs/cluster3.kubeconfig create deployment payments -n payments --image=nginx:1.25.5
kubectl apply -f yaml/05-image-inventory.yaml
```

The results show up in `sveltosctl show resources`, one row per workload and cluster. The list includes workloads Sveltos did not deploy, such as CoreDNS and kube-proxy.

**Where is this image running?** Filter the output:

```
sveltosctl show resources | grep nginx:1.25.5
```
```
│ demo/cluster2 │ Deployment.apps │ payments │ payments │ nginx:1.25.5 │
│ demo/cluster3 │ Deployment.apps │ payments │ payments │ nginx:1.25.5 │
│ demo/cluster2 │ Pod │ payments │ payments-5f6c8794-kdzxv │ docker.io/library/nginx:1.25.5 => docker.io/library/nginx@sha256:a484819eb60211f5299034ac80f6a681b06f89e65866ce91f356ed7c72af059c │
│ demo/cluster3 │ Pod │ payments │ payments-6c69b65f76-qhfps │ docker.io/library/nginx:1.25.5 => docker.io/library/nginx@sha256:a484819eb60211f5299034ac80f6a681b06f89e65866ce91f356ed7c72af059c │
```

(The real output is a wide table. The spaces were squeezed here to fit.) Two clusters run `nginx:1.25.5`, `cluster1` does not.

**Which images does this deployment run, and where?** Select the kind and namespace:

```
sveltosctl show resources --kind Deployment --namespace payments
```
```
┌───────────────┬─────────────────┬───────────┬──────────┬──────────────┐
│    CLUSTER    │      KIND       │ NAMESPACE │   NAME   │   MESSAGE    │
├───────────────┼─────────────────┼───────────┼──────────┼──────────────┤
│ demo/cluster1 │ Deployment.apps │ payments  │ payments │ nginx:1.27.5 │
│ demo/cluster2 │ Deployment.apps │ payments  │ payments │ nginx:1.25.5 │
│ demo/cluster3 │ Deployment.apps │ payments  │ payments │ nginx:1.25.5 │
└───────────────┴─────────────────┴───────────┴──────────┴──────────────┘
```

The same application runs two different versions in the fleet, which is exactly what you want to catch.

**What is actually running.** A tag can move: `nginx:1.25.5` today is not necessarily the same image as last month. [yaml/06-image-digests.yaml](yaml/06-image-digests.yaml) does the same for Pods and reports the image reference together with the digest the container runtime actually pulled:

```
kubectl apply -f yaml/06-image-digests.yaml
sveltosctl show resources --kind Pod --namespace payments
```
```
┌───────────────┬──────┬───────────┬───────────────────────────┬───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┐
│    CLUSTER    │ KIND │ NAMESPACE │           NAME            │                                                              MESSAGE                                                              │
├───────────────┼──────┼───────────┼───────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┤
│ demo/cluster1 │ Pod  │ payments  │ payments-54d46f6b7b-gtvxn │ docker.io/library/nginx:1.27.5 => docker.io/library/nginx@sha256:6784fb0834aa7dbbe12e3d7471e69c290df3e6ba810dc38b34ae33d3c1c05f7d │
│ demo/cluster2 │ Pod  │ payments  │ payments-5f6c8794-kdzxv   │ docker.io/library/nginx:1.25.5 => docker.io/library/nginx@sha256:a484819eb60211f5299034ac80f6a681b06f89e65866ce91f356ed7c72af059c │
│ demo/cluster3 │ Pod  │ payments  │ payments-6c69b65f76-qhfps │ docker.io/library/nginx:1.25.5 => docker.io/library/nginx@sha256:a484819eb60211f5299034ac80f6a681b06f89e65866ce91f356ed7c72af059c │
└───────────────┴──────┴───────────┴───────────────────────────┴───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

Different tags have different digests, and the digest is what you compare against a vulnerability report.

![Image inventory](images/05-images.gif)

**On a fleet.** You describe what to look for once, and the `ClusterHealthCheck` applies it to every cluster that matches its selector.

## 6. Which images break our rules?

![Which images break our rules?](images/ask-policy.png)

**The problem.** The rule "no `:latest`, only approved registries" is easy to write and hard to check across clusters. Admission control stops new violations in the clusters that have it. It does not tell you what is already there.

**With Sveltos.** The same mechanism can judge instead of list. [yaml/07-image-policy.yaml](yaml/07-image-policy.yaml) marks a workload `Degraded` when an image has no tag or uses `latest`, or comes from a registry that is not in the approved list. An image pinned by digest counts as pinned:

```yaml
  evaluateHealth: |
    local approvedRegistries = {
      "docker.io/",
      "registry.k8s.io/",
      "quay.io/",
    }

    local function hasApprovedRegistry(image)
      -- An image without a registry (nginx:1.27.5) comes from Docker Hub
      local first = image:match("^([^/]+)/")
      if first == nil or not (first:find("%.") or first:find(":")) then
        return true
      end
      for _, registry in ipairs(approvedRegistries) do
        if image:sub(1, #registry) == registry then
          return true
        end
      end
      return false
    end

    local function hasPinnedTag(image)
      -- A digest is the strongest pin
      if image:find("@sha256:", 1, true) then
        return true
      end
      -- Otherwise the tag is what follows the colon in the last path element
      local lastElement = image:match("([^/]+)$")
      local tag = lastElement:match(":(.+)$")
      return tag ~= nil and tag ~= "latest"
    end
```

Create two violations, one in each of two clusters, and apply the policy:

```
kubectl --kubeconfig kubeconfigs/cluster1.kubeconfig create namespace batch-jobs
kubectl --kubeconfig kubeconfigs/cluster1.kubeconfig create deployment report -n batch-jobs --image=busybox:latest -- sleep 3600
kubectl --kubeconfig kubeconfigs/cluster2.kubeconfig create namespace tools
kubectl --kubeconfig kubeconfigs/cluster2.kubeconfig create deployment podinfo -n tools --image=ghcr.io/stefanprodan/podinfo:6.7.0
kubectl apply -f yaml/07-image-policy.yaml
```

```
sveltosctl show unhealthy-resources
```
```
┌───────────────┬──────────────────────────┬─────────────────┬────────────┬─────────┬──────────┬──────────────────────────────────────────────────────────────┐
│    CLUSTER    │         PROFILE          │      KIND       │ NAMESPACE  │  NAME   │  STATUS  │                           MESSAGE                            │
├───────────────┼──────────────────────────┼─────────────────┼────────────┼─────────┼──────────┼──────────────────────────────────────────────────────────────┤
│ demo/cluster1 │ HealthCheck/image-policy │ Deployment.apps │ batch-jobs │ report  │ Degraded │ busybox:latest: tag is missing or latest                     │
│ demo/cluster2 │ HealthCheck/image-policy │ Deployment.apps │ tools      │ podinfo │ Degraded │ ghcr.io/stefanprodan/podinfo:6.7.0: registry is not approved │
└───────────────┴──────────────────────────┴─────────────────┴────────────┴─────────┴──────────┴──────────────────────────────────────────────────────────────┘
Note: demo/cluster3: no unhealthy resources.
```

Only the violations are listed, with the rule that was broken. The `ClusterHealthCheck` in the file can also notify a channel (Slack, Teams, email and others), so a new violation does not wait for someone to run a command.

![Image policy](images/06-image-policy.gif)

**On a fleet.** The rule lives in one place and applies to every cluster, and the answer is one table. Changing the rule is one edit of the `HealthCheck`.

## 7. Which images have critical vulnerabilities, and where?

![Which clusters run images with critical vulnerabilities?](images/ask-cve.png)

**The problem.** Knowing which images run where is half of the answer. The other half is which of them are vulnerable. Sveltos does not scan images and has no vulnerability database, and it should not: good scanners exist. What it can do is deploy a scanner to every cluster and bring the results together in one place.

**With Sveltos.** [yaml/08-trivy-operator.yaml](yaml/08-trivy-operator.yaml) deploys [Trivy Operator](https://github.com/aquasecurity/trivy-operator) to every cluster labeled `env=demo`. Only the vulnerability scanner is enabled and one scan job runs at a time, to keep the load on a kind cluster low:

```yaml
apiVersion: config.projectsveltos.io/v1beta1
kind: ClusterProfile
metadata:
  name: deploy-trivy-operator
spec:
  clusterSelector:
    matchLabels:
      env: demo
  helmCharts:
  - repositoryURL: https://aquasecurity.github.io/helm-charts/
    repositoryName: aqua
    chartName: aqua/trivy-operator
    chartVersion: 0.39.0
    releaseName: trivy-operator
    releaseNamespace: trivy-system
    helmChartAction: Install
    values: |
      operator:
        scanJobsConcurrentLimit: 1
        configAuditScannerEnabled: false
        rbacAssessmentScannerEnabled: false
        infraAssessmentScannerEnabled: false
        exposedSecretScannerEnabled: false
        clusterComplianceEnabled: false
        sbomGenerationEnabled: false
      trivy:
        ignoreUnfixed: true
```

```
kubectl apply -f yaml/08-trivy-operator.yaml
```

Trivy Operator creates a `VulnerabilityReport` for the image of every workload. Scanning took about fifteen minutes for the three clusters here. A report for one small image is about 70 KB, so bringing the whole reports from every cluster to the management cluster would not scale. [yaml/09-vulnerability-summary.yaml](yaml/09-vulnerability-summary.yaml) is a `HealthCheck` that reads the reports where they are and returns one line per image: the workload, the image, and the number of critical, high and medium findings. It marks the workload `Degraded` when there is at least one critical finding:

```yaml
apiVersion: lib.projectsveltos.io/v1beta1
kind: HealthCheck
metadata:
  name: critical-vulnerabilities
spec:
  resourceSelectors:
  - group: aquasecurity.github.io
    version: v1alpha1
    kind: VulnerabilityReport
  evaluateHealth: |
    function evaluate()
      local hs = {}
      hs.status = "Healthy"
      hs.message = ""
      local reported = {}
      for _, resource in ipairs(resources) do
        local labels = resource.metadata.labels or {}
        local summary = resource.report.summary
        local artifact = resource.report.artifact
        local workload = (labels["trivy-operator.resource.kind"] or "") .. "/" ..
          (labels["trivy-operator.resource.namespace"] or "") .. "/" ..
          (labels["trivy-operator.resource.name"] or "")
        local status = "Healthy"
        if summary.criticalCount > 0 then
          status = "Degraded"
        end
        local message = string.format("%s %s:%s critical=%d high=%d medium=%d",
          workload, artifact.repository, artifact.tag or "", summary.criticalCount,
          summary.highCount, summary.mediumCount)
        table.insert(reported, {resource = resource, status = status, message = message})
      end
      hs.resources = reported
      return hs
    end
```

```
kubectl apply -f yaml/09-vulnerability-summary.yaml
```

**A bug found while writing this, and the workaround.** The table stays empty:

```
sveltosctl show resources --kind VulnerabilityReport
```
```
┌─────────┬──────┬───────────┬──────┬─────────┐
│ CLUSTER │ KIND │ NAMESPACE │ NAME │ MESSAGE │
└─────────┴──────┴───────────┴──────┴─────────┘
```

In the log of the Sveltos agent of the managed cluster (`kubectl --kubeconfig $C1 logs -n projectsveltos deploy/sveltos-agent-manager`) there is this error, repeated every 3 seconds:

```
E1231 09:38:17.347635       1 watchers.go:739] "Failed to create informer" err="no matches for kind \"VulnerabilityReport\" in version \"aquasecurity.github.io/v1alpha1\"" gvk="aquasecurity.github.io/
```

The agent did not notice that Trivy Operator installed new CRDs after the agent started. It was reported as [sveltos-agent#6](https://github.com/projectsveltos/sveltos-agent/issues/6), and a fix is in [sveltos-agent#7](https://github.com/projectsveltos/sveltos-agent/pull/7). Until it is released, restart the agent after the CRDs of the tool you want to collect from exist:

```
for c in cluster1 cluster2 cluster3; do
  kubectl --kubeconfig kubeconfigs/$c.kubeconfig rollout restart deployment/sveltos-agent-manager -n projectsveltos
done
```

This only matters when the CRDs are installed after the agent started, which is the case when a ClusterProfile installs the tool.

After the restart the reports flow. Which clusters run the `payments` image, and how bad is each version?

```
sveltosctl show resources --kind VulnerabilityReport --namespace payments
```
```
┌───────────────┬────────────────────────────────────────────┬───────────┬──────────────────────────────────────┬────────────────────────────────────────────────────────────────────────────────────────────┐
│    CLUSTER    │                    KIND                    │ NAMESPACE │                 NAME                 │                                          MESSAGE                                           │
├───────────────┼────────────────────────────────────────────┼───────────┼──────────────────────────────────────┼────────────────────────────────────────────────────────────────────────────────────────────┤
│ demo/cluster1 │ VulnerabilityReport.aquasecurity.github.io │ payments  │ replicaset-payments-54d46f6b7b-nginx │ ReplicaSet/payments/payments-54d46f6b7b library/nginx:1.27.5 critical=9 high=50 medium=35  │
│ demo/cluster2 │ VulnerabilityReport.aquasecurity.github.io │ payments  │ replicaset-payments-5f6c8794-nginx   │ ReplicaSet/payments/payments-5f6c8794 library/nginx:1.25.5 critical=18 high=68 medium=58   │
│ demo/cluster3 │ VulnerabilityReport.aquasecurity.github.io │ payments  │ replicaset-payments-6c69b65f76-nginx │ ReplicaSet/payments/payments-6c69b65f76 library/nginx:1.25.5 critical=18 high=68 medium=58 │
└───────────────┴────────────────────────────────────────────┴───────────┴──────────────────────────────────────┴────────────────────────────────────────────────────────────────────────────────────────────┘
```

`cluster1` runs `nginx:1.27.5` with 9 critical findings, `cluster2` and `cluster3` run `nginx:1.25.5` with 18. The version skew from section 5 now has a number next to it. The `Degraded` entries are listed as unhealthy resources, so the whole list for a cluster is one command:

```
sveltosctl show unhealthy-resources --cluster cluster2 | grep critical-vulnerabilities | sed -E 's/ +/ /g'
```
```
│ demo/cluster2 │ HealthCheck/critical-vulnerabilities │ VulnerabilityReport.aquasecurity.github.io │ ingress-nginx │ replicaset-ingress-nginx-controller-75496dd668-controller │ Degraded │ ReplicaSet/ingress-nginx/ingress-nginx-controller-75496dd668 ingress-nginx/controller:v1.14.5 critical=4 high=47 medium=18 │
│ demo/cluster2 │ HealthCheck/critical-vulnerabilities │ VulnerabilityReport.aquasecurity.github.io │ kube-system │ daemonset-kindnet-kindnet-cni │ Degraded │ DaemonSet/kube-system/kindnet kindest/kindnetd:v20260820-69b56db7 critical=2 high=13 medium=6 │
│ demo/cluster2 │ HealthCheck/critical-vulnerabilities │ VulnerabilityReport.aquasecurity.github.io │ kube-system │ replicaset-coredns-559f6c778d-coredns │ Degraded │ ReplicaSet/kube-system/coredns-559f6c778d coredns/coredns:v1.14.6 critical=1 high=16 medium=5 │
│ demo/cluster2 │ HealthCheck/critical-vulnerabilities │ VulnerabilityReport.aquasecurity.github.io │ payments │ replicaset-payments-5f6c8794-nginx │ Degraded │ ReplicaSet/payments/payments-5f6c8794 library/nginx:1.25.5 critical=18 high=68 medium=58 │
│ demo/cluster2 │ HealthCheck/critical-vulnerabilities │ VulnerabilityReport.aquasecurity.github.io │ tools │ replicaset-podinfo-664d7cc475-podinfo │ Degraded │ ReplicaSet/tools/podinfo-664d7cc475 stefanprodan/podinfo:6.7.0 critical=7 high=40 medium=24 │
│ demo/cluster2 │ HealthCheck/critical-vulnerabilities │ VulnerabilityReport.aquasecurity.github.io │ web │ replicaset-web-687486bb76-web │ Degraded │ ReplicaSet/web/web-687486bb76 library/nginx:1.27.5 critical=9 high=50 medium=35 │
```

(The spaces were squeezed to fit. Findings in the system components, such as `kindnet` and `coredns`, show up too.) The `ClusterHealthCheck` in the file can notify a channel in the same way as in section 6.

![Vulnerabilities](images/07-vulnerabilities.gif)

**On a fleet.** The scanner is deployed like any other add-on, so a new cluster gets it without anyone doing anything, and a single table answers "where is the image with the critical CVE". The same pattern works for any tool that writes its results as custom resources: Sveltos deploys it and collects a summary, and the tool stays the expert.

## What Sveltos does not do (yet)

* **There is no built-in image inventory view.** The recipe in section 5 works and covers workloads Sveltos did not deploy, but `show resources` has no filter by image: you use `grep`, and a deduplicated "image X is in N clusters" view does not exist.
* **Sveltos is not an audit store.** It shows the current state and recent changes. If you need to keep this information for months, export it. The drift history records what drifted and when, not who did it.
* **No scanner, no SBOM generator, no vulnerability database.** Section 7 uses Trivy Operator for that and uses Sveltos to deploy it and to bring the results together.
* **No list of images before deployment.** Sveltos does not list the images a chart will use before deploying it, so everything above looks at what is running.

## Clean up

```
./cleanup.sh
```

This deletes the four kind clusters and the `kubeconfigs` directory.

## Files

| File | Purpose |
|------|---------|
| `setup.sh` | Creates the kind clusters, installs Sveltos, registers the managed clusters |
| `cleanup.sh` | Deletes the kind clusters and the kubeconfig files |
| `yaml/01-cert-manager.yaml`, `yaml/02-ingress-nginx.yaml` | ClusterProfiles that deploy two charts |
| `yaml/03-outdated-kubernetes.yaml` | Classifier that labels clusters older than 1.36 |
| `yaml/04-web-app.yaml` | A Deployment deployed with drift detection |
| `yaml/05-image-inventory.yaml`, `yaml/06-image-digests.yaml` | HealthChecks that report images and digests |
| `yaml/07-image-policy.yaml` | HealthCheck that reports images breaking the rules |
| `yaml/08-trivy-operator.yaml`, `yaml/09-vulnerability-summary.yaml` | Trivy Operator and the HealthCheck that summarizes its reports |
| `tapes/*.tape` | [vhs](https://github.com/charmbracelet/vhs) scripts that record the GIFs in `images/`. Run them from this directory with the clusters up and `SVELTOSCTL_BIN` set to the directory that holds `sveltosctl` |
| `images/*.svg` | Sources of the diagrams (`architecture`, `fleet-why` and the `ask-*` scenes) and their `.png` exports |

## Where to go next

* [ClusterProfile](https://docs.projectsveltos.io/main/addons/addons/)
* [Drift detection](https://docs.projectsveltos.io/main/features/configuration_drift/)
* [Classifier](https://docs.projectsveltos.io/main/features/classifier/classifier/)
* [HealthCheck and ClusterHealthCheck](https://docs.projectsveltos.io/main/features/health_checks/health_checks/)
* [Other demos](../README.md)
