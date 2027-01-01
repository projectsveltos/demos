# Records images/06-image-policy.gif. Run after tapes/05-images.tape.
Output images/06-image-policy.gif

Set Shell "bash"
Set FontSize 12
Set Width 1600
Set Height 700
Set Padding 16
Set TypingSpeed 25ms
Set Theme "Dracula"

Hide
Type "export PS1='$ ' KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig PATH=$SVELTOSCTL_BIN:$PATH && clear"
Enter
Type "kubectl --kubeconfig kubeconfigs/cluster1.kubeconfig create namespace batch-jobs && kubectl --kubeconfig kubeconfigs/cluster1.kubeconfig create deployment report -n batch-jobs --image=busybox:latest -- sleep 3600"
Enter
Type "kubectl --kubeconfig kubeconfigs/cluster2.kubeconfig create namespace tools && kubectl --kubeconfig kubeconfigs/cluster2.kubeconfig create deployment podinfo -n tools --image=ghcr.io/stefanprodan/podinfo:6.7.0"
Enter
Sleep 3s
Type "clear"
Enter
Show

Type "sed -n '16,46p' yaml/07-image-policy.yaml"
Enter
Sleep 12s

Type "clear && kubectl apply -f yaml/07-image-policy.yaml"
Enter
Sleep 2s

Hide
Sleep 75s
Show

Type "clear && sveltosctl show unhealthy-resources 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 10s
