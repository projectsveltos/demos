# Records images/demo.gif. Run setup.sh first and create cluster3 (see README),
# then, from this directory: vhs demo.tape
Output images/demo.gif

Set Shell "bash"
Set FontSize 12
Set Width 1400
Set Height 420
Set Padding 16
Set TypingSpeed 35ms
Set Theme "Dracula"

Hide
Type "export PS1='$ ' && export KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig && clear"
Enter
Show

# 1. Two clusters are registered, both labeled env=demo
Type "kubectl get sveltoscluster -n demo --show-labels"
Enter
Sleep 4s

# 2. One ClusterProfile selects them by label and installs a Helm chart
Type "clear && cat clusterprofile.yaml"
Enter
Sleep 7s

# 3. Apply it, then wait for both clusters
Type "clear && kubectl apply -f clusterprofile.yaml"
Enter
Sleep 2s

Hide
Type "until [ $(sveltosctl show addons 2>/dev/null | grep -c demo/cluster) -eq 2 ]; do sleep 2; done; echo RE''ADY"
Enter
Wait+Screen@180s /READY/
Type "clear"
Enter
Show

Type "sveltosctl show addons"
Enter
Sleep 7s

# 4. Register a third cluster with a different label: nothing is deployed
Type "clear && sveltosctl register cluster --namespace=demo --cluster=cluster3 \"
Enter
Type "    --kubeconfig=kubeconfigs/cluster3.internal.kubeconfig --labels=env=staging; echo"
Enter
Sleep 3s
Type "kubectl get sveltoscluster -n demo --show-labels"
Enter
Sleep 4s

# 5. Change the label: cert-manager follows
Type "clear && kubectl label sveltoscluster cluster3 -n demo env=demo --overwrite"
Enter
Sleep 2s

Hide
Type "until [ $(sveltosctl show addons 2>/dev/null | grep -c demo/cluster) -eq 3 ]; do sleep 2; done; echo RE''ADY3"
Enter
Wait+Screen@180s /READY3/
Type "clear"
Enter
Show

Type "sveltosctl show addons"
Enter
Sleep 9s
