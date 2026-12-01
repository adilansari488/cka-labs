#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access

CP=$(control_plane_node)
[[ -n "$CP" ]] || die "No control-plane node found"
lab_state_set CP "$CP"
lab_state_set CP_ACCESS "$(node_access_hint "$CP")"

# Backups live OUTSIDE /etc/kubernetes/manifests (kubelet would run any file there)
node_exec "$CP" '
set -e
M=/etc/kubernetes/manifests/kube-scheduler.yaml
B=/root/.cka-31-kube-scheduler.yaml.bak
[ -f "$B" ] || cp "$M" "$B"
# Fault 1: wrong binary name.  Fault 2: wrong kubeconfig path.
sed -i -e "s#^\(\s*- \)kube-scheduler\s*\$#\1kube-schedular#" \
       -e "s#--kubeconfig=/etc/kubernetes/scheduler.conf#--kubeconfig=/etc/kubernetes/scheduler.config#" "$M"
' || die "could not modify scheduler manifest on $CP"

info "Waiting for the scheduler to go down..."
wait_until 90 '! kubectl -n kube-system get pods -l component=kube-scheduler -o jsonpath="{.items[*].status.containerStatuses[*].ready}" | grep -q true' || true
sleep 5

ensure_ns cka-31
kubectl -n cka-31 create deployment app --image="$IMG_NGINX" --replicas=2 >/dev/null
lab_state_set APP_UID "$(kget '{.metadata.uid}' -n cka-31 deploy app)"
