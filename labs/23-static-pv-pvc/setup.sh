#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NODE=$(first_worker)
[[ -n "$NODE" ]] || die "No schedulable node found"
HOST=$(kget '{.metadata.labels.kubernetes\.io/hostname}' node "$NODE")
[[ -n "$HOST" ]] || die "Node $NODE has no kubernetes.io/hostname label"

# Leftovers from an interrupted run
kubectl delete pv cka-23-pv --ignore-not-found --wait=false >/dev/null 2>&1

ensure_ns cka-23 || die "could not create namespace cka-23"
lab_state_set NODE "$NODE"
lab_state_set NODE_HOST "$HOST"
lab_state_set BUSYBOX "$IMG_BUSYBOX"
