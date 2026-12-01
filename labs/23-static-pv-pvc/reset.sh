#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
# Free the PV first (pods -> PVC), then delete it: Retain would leave it Released forever.
kubectl -n cka-23 delete pod --all --now --ignore-not-found >/dev/null 2>&1
kubectl -n cka-23 delete pvc --all --ignore-not-found --timeout=60s >/dev/null 2>&1
kubectl delete pv cka-23-pv --ignore-not-found --timeout=60s >/dev/null 2>&1 || warn "PV cka-23-pv not deleted yet"

NODE=$(lab_state_get NODE 2>/dev/null)
if [[ -n "$NODE" ]] && has_node_access; then
  node_exec "$NODE" 'rm -rf /mnt/cka-23' >/dev/null 2>&1 || true
fi
exit 0
