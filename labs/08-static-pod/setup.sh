#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access

NODE=$(first_worker)
[[ -n "$NODE" ]] || die "no node found"
SNIP=$(<"$LAB_DIR/node-snippet.sh")

spp=$(node_exec "$NODE" "$SNIP
echo \"\$SPP\"" 2>/dev/null) || die "cannot reach node $NODE ($(node_access_hint "$NODE"))"
[[ -n "$spp" ]] || die "kubelet on $NODE has no staticPodPath configured"
# make sure the directory exists (kubeadm/kind create it, but be safe)
node_exec "$NODE" "mkdir -p '$spp'" >/dev/null || die "cannot create $spp on $NODE"

ensure_ns cka-08 || die "could not create namespace cka-08"
lab_state_set NODE "$NODE"
lab_state_set NODE_ACCESS "$(node_access_hint "$NODE")"
lab_state_set IMAGE "$IMG_NGINX"
