#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

SA=system:serviceaccount:cka-02:deploy-bot
NS=cka-02
can() { kubectl auth can-i "$@" --as="$SA" 2>/dev/null; }

check "ServiceAccount deploy-bot exists in cka-02" exists -n $NS serviceaccount deploy-bot
check "ClusterRole cka-02-deploy-manager exists" exists clusterrole cka-02-deploy-manager
check_eq "RoleBinding deploy-bot-binding -> ClusterRole cka-02-deploy-manager" \
  "$(kget '{.roleRef.kind}/{.roleRef.name}' -n $NS rolebinding deploy-bot-binding)" "ClusterRole/cka-02-deploy-manager"
check_eq "RoleBinding subject is ServiceAccount cka-02/deploy-bot" \
  "$(kget '{range .subjects[?(@.kind=="ServiceAccount")]}{.namespace}/{.name}{end}' -n $NS rolebinding deploy-bot-binding)" "cka-02/deploy-bot"
crbs=$(kubectl get clusterrolebinding \
  -o jsonpath='{range .items[?(@.roleRef.name=="cka-02-deploy-manager")]}{.metadata.name} {end}' 2>/dev/null) || crbs="<cannot list clusterrolebindings>"
check_eq "No ClusterRoleBinding references cka-02-deploy-manager" "${crbs% }" ""

missing=""
for v in get list watch create update patch delete; do
  [[ "$(can "$v" deployments.apps -n $NS)" == yes ]] || missing+="$v "
done
check_eq "deploy-bot has all 7 verbs on deployments in cka-02" "${missing% }" ""
check_eq "deploy-bot can list pods in cka-02"           "$(can list pods -n $NS)" "yes"
check_eq "deploy-bot cannot delete pods in cka-02"      "$(can delete pods -n $NS)" "no"
check_eq "deploy-bot cannot list secrets in cka-02"     "$(can list secrets -n $NS)" "no"
check_eq "deploy-bot cannot create deployments in default" "$(can create deployments.apps -n default)" "no"

check_eq "Deployment bot runs as ServiceAccount deploy-bot" \
  "$(kget '{.spec.template.spec.serviceAccountName}' -n $NS deploy bot)" "deploy-bot"
check_eq "Deployment bot has 1 available replica" \
  "$(kget '{.status.availableReplicas}' -n $NS deploy bot)" "1"
check_eq "default ServiceAccount has automountServiceAccountToken=false" \
  "$(kget '{.automountServiceAccountToken}' -n $NS serviceaccount default)" "false"
check_eq "secrets-access.txt contains the can-i answer" \
  "$(tr -d '[:space:]' 2>/dev/null <"$LAB_WORK/secrets-access.txt")" "no"

summary
