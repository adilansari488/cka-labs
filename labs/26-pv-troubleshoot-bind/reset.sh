#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
kubectl -n cka-26 delete pod --all --now --ignore-not-found >/dev/null 2>&1
kubectl -n cka-26 delete pvc --all --ignore-not-found --timeout=60s >/dev/null 2>&1
kubectl delete pv cka-26-pv cka-26-old --ignore-not-found --timeout=60s >/dev/null 2>&1 || warn "lab 26 PVs not deleted yet"
NODE=$(lab_state_get NODE 2>/dev/null)
if [[ -n "$NODE" ]] && has_node_access; then
  node_exec "$NODE" 'rm -rf /mnt/cka-26' >/dev/null 2>&1 || true
fi
exit 0
