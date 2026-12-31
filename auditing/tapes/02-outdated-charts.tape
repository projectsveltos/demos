# Records images/02-outdated-charts.gif. Run after tapes/01-deployed.tape.
Output images/02-outdated-charts.gif

Set Shell "bash"
Set FontSize 13
Set Width 1500
Set Height 360
Set Padding 16
Set TypingSpeed 30ms
Set Theme "Dracula"

Hide
Type "export PS1='$ ' KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig PATH=$SVELTOSCTL_BIN:$PATH && clear"
Enter
Show

Type "sveltosctl show helm-updates 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 8s
