# Records images/04-drift.gif. Run after tapes/03-kubernetes-versions.tape.
Output images/04-drift.gif

Set Shell "bash"
Set FontSize 13
Set Width 1500
Set Height 600
Set Padding 16
Set TypingSpeed 30ms
Set Theme "Dracula"

Hide
Type "export PS1='$ ' C1=kubeconfigs/cluster1.kubeconfig KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig PATH=$SVELTOSCTL_BIN:$PATH && clear"
Enter
Show

Type "tail -n 14 yaml/04-web-app.yaml"
Enter
Sleep 6s

Type "clear && kubectl apply -f yaml/04-web-app.yaml"
Enter
Sleep 2s

Hide
Sleep 75s
Show

Type "clear && kubectl --kubeconfig $C1 get deployment web -n web -o wide"
Enter
Sleep 3s

Type "kubectl --kubeconfig $C1 set image deployment/web web=nginx:latest -n web"
Enter
Sleep 1s
Type "kubectl --kubeconfig $C1 scale deployment/web -n web --replicas=5"
Enter
Sleep 2s

Hide
Sleep 45s
Show

Type "clear && sveltosctl show drift-history 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 6s

Type "kubectl --kubeconfig $C1 get deployment web -n web -o wide"
Enter
Sleep 4s
