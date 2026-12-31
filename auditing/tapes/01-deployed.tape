# Records images/01-deployed.gif and images/01-deployed.txt. Run setup.sh first,
# then, from the auditing directory: vhs tapes/01-deployed.tape
Output images/01-deployed.gif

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

Type "kubectl get sveltosclusters -n demo"
Enter
Sleep 3s

Type "clear && cat yaml/01-cert-manager.yaml"
Enter
Sleep 6s

Type "clear && kubectl apply -f yaml/01-cert-manager.yaml -f yaml/02-ingress-nginx.yaml"
Enter
Sleep 3s

Hide
Sleep 75s
Show

Type "clear && sveltosctl show addons 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 8s
