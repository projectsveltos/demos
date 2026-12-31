# Records images/05-images.gif. Run after tapes/04-drift.tape.
Output images/05-images.gif

Set Shell "bash"
Set FontSize 11
Set Width 1800
Set Height 760
Set Padding 16
Set TypingSpeed 25ms
Set Theme "Dracula"

Hide
Type "export PS1='$ ' KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig PATH=$SVELTOSCTL_BIN:$PATH && clear"
Enter
Type "for c in cluster1 cluster2 cluster3; do kubectl --kubeconfig kubeconfigs/$c.kubeconfig create namespace payments; done"
Enter
Type "kubectl --kubeconfig kubeconfigs/cluster1.kubeconfig create deployment payments -n payments --image=nginx:1.27.5"
Enter
Type "kubectl --kubeconfig kubeconfigs/cluster2.kubeconfig create deployment payments -n payments --image=nginx:1.25.5"
Enter
Type "kubectl --kubeconfig kubeconfigs/cluster3.kubeconfig create deployment payments -n payments --image=nginx:1.25.5"
Enter
Sleep 3s
Type "clear"
Enter
Show

Type "sed -n '1,/^---/p' yaml/05-image-inventory.yaml"
Enter
Sleep 12s

Type "clear && kubectl apply -f yaml/05-image-inventory.yaml"
Enter
Sleep 2s

Hide
Sleep 80s
Show

Type "clear && sveltosctl show resources 2>&1 | grep -E 'nginx:1.25.5|CLUSTER'"
Enter
Sleep 8s

Type "clear && sveltosctl show resources --kind Deployment --namespace payments 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 8s

Type "clear && kubectl apply -f yaml/06-image-digests.yaml"
Enter
Sleep 2s

Hide
Sleep 70s
Show

Type "clear && sveltosctl show resources --kind Pod --namespace payments 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 10s
