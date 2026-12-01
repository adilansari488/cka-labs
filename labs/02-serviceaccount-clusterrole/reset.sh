#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
# Cluster-scoped leftovers: the ClusterRole and any ClusterRoleBinding pointing at it
for crb in $(kubectl get clusterrolebinding \
  -o jsonpath='{range .items[?(@.roleRef.name=="cka-02-deploy-manager")]}{.metadata.name}{"\n"}{end}' 2>/dev/null); do
  kubectl delete clusterrolebinding "$crb" --ignore-not-found >/dev/null 2>&1
done
kubectl delete clusterrole cka-02-deploy-manager --ignore-not-found >/dev/null 2>&1
exit 0
