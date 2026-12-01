#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
has_node_access || exit 0
CP=$(lab_state_get CP 2>/dev/null); CP=${CP:-$(control_plane_node)}
[[ -n "$CP" ]] || exit 0
node_exec "$CP" '
B=/root/.cka-31-kube-scheduler.yaml.bak
if [ -f "$B" ]; then cp "$B" /etc/kubernetes/manifests/kube-scheduler.yaml && rm -f "$B"; fi
' >/dev/null 2>&1
wait_until 120 'kubectl -n kube-system wait --for=condition=Ready pod -l component=kube-scheduler --timeout=5s' || \
  warn "kube-scheduler not Ready yet - check the manifest on $CP"
