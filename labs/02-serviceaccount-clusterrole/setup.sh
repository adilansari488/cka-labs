#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

kubectl delete clusterrole cka-02-deploy-manager --ignore-not-found >/dev/null 2>&1
ensure_ns cka-02 || die "could not create namespace cka-02"

# Something worth protecting: a Secret the bot must NOT be able to read
kubectl -n cka-02 create secret generic db-credentials \
  --from-literal=username=admin --from-literal=password=s3cr3t \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null || die "could not create secret"

mkdir -p "$LAB_WORK"
lab_state_set IMAGE "$IMG_BUSYBOX"
