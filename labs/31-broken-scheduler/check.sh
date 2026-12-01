#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access
CP=$(lab_state_get CP); CP=${CP:-$(control_plane_node)}

check "scheduler manifest runs the 'kube-scheduler' binary" \
  'node_exec "$CP" "grep -Eq \"^\s*- kube-scheduler\s*\$\" /etc/kubernetes/manifests/kube-scheduler.yaml"'
check "scheduler manifest uses --kubeconfig=/etc/kubernetes/scheduler.conf" \
  'node_exec "$CP" "grep -q -- \"--kubeconfig=/etc/kubernetes/scheduler.conf\" /etc/kubernetes/manifests/kube-scheduler.yaml"'
check "kube-scheduler pod is Ready" \
  'kubectl -n kube-system wait --for=condition=Ready pod -l component=kube-scheduler --timeout=30s'
check_eq "Deployment app has 2 available replicas" \
  "$(kget '{.status.availableReplicas}' -n cka-31 deploy app)" "2"
check_eq "Deployment app was not recreated (same UID)" \
  "$(kget '{.metadata.uid}' -n cka-31 deploy app)" "$(lab_state_get APP_UID)"

summary
