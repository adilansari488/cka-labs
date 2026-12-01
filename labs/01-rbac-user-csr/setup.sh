#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

ensure_ns cka-01
kubectl delete csr jane --ignore-not-found >/dev/null

mkdir -p "$LAB_WORK"
openssl genrsa -out "$LAB_WORK/jane.key" 2048 2>/dev/null
openssl req -new -key "$LAB_WORK/jane.key" -subj "/CN=jane/O=dev-team" -out "$LAB_WORK/jane.csr" 2>/dev/null

kubectl -n cka-01 create deployment web --image="$IMG_NGINX" --replicas=1 >/dev/null
lab_state_set CONTEXT "$(kubectl config current-context)"
