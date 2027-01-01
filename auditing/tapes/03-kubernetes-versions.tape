# Records images/03-kubernetes-versions.gif. Run after tapes/02-outdated-charts.tape.
Output images/03-kubernetes-versions.gif

Set Shell "bash"
Set FontSize 13
Set Width 1500
Set Height 520
Set Padding 16
Set TypingSpeed 30ms
Set Theme "Dracula"

Hide
Type "export PS1='$ ' KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig PATH=$SVELTOSCTL_BIN:$PATH && clear"
Enter
Show

Type "kubectl get sveltosclusters -n demo -L projectsveltos.io/k8s-version"
Enter
Sleep 4s

Type "clear && cat yaml/03-outdated-kubernetes.yaml"
Enter
Sleep 5s

Type "clear && kubectl apply -f yaml/03-outdated-kubernetes.yaml"
Enter
Sleep 2s

Hide
Sleep 60s
Show

Type "clear && kubectl get sveltosclusters -n demo -L projectsveltos.io/k8s-version -L kubernetes"
Enter
Sleep 4s

Type "sveltosctl show classifier-labels 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 8s
