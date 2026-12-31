# Records images/07-vulnerabilities.gif. Run after tapes/06-image-policy.tape, once
# Trivy Operator (yaml/08-trivy-operator.yaml) has scanned the clusters.
Output images/07-vulnerabilities.gif

Set Shell "bash"
Set FontSize 12
Set Width 1700
Set Height 760
Set Padding 16
Set TypingSpeed 25ms
Set Theme "Dracula"

Hide
Type "export PS1='$ ' C1=kubeconfigs/cluster1.kubeconfig KUBECONFIG=$PWD/kubeconfigs/mgmt.kubeconfig PATH=$SVELTOSCTL_BIN:$PATH && clear"
Enter
Show

Type "sed -n '1,/^---/p' yaml/09-vulnerability-summary.yaml"
Enter
Sleep 12s

Type "clear && kubectl apply -f yaml/09-vulnerability-summary.yaml"
Enter
Sleep 2s

Hide
Sleep 45s
Show

Type "clear && sveltosctl show resources --kind VulnerabilityReport 2>&1 | grep -v '^[EI][0-9]'"
Enter
Sleep 5s

Type "kubectl --kubeconfig $C1 logs -n projectsveltos deploy/sveltos-agent-manager --tail=300 | grep -m1 'no matches' | cut -c1-200"
Enter
Sleep 5s

Type "for c in cluster1 cluster2 cluster3; do kubectl --kubeconfig kubeconfigs/$c.kubeconfig rollout restart deployment/sveltos-agent-manager -n projectsveltos; done"
Enter
Sleep 3s

Hide
Sleep 100s
Show

Type "clear && sveltosctl show unhealthy-resources 2>&1 | grep -E 'CLUSTER|critical-vulnerabilities'"
Enter
Sleep 12s
