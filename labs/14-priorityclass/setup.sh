#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-14
# PriorityClass values are immutable -> recreate for idempotency
bash "$LAB_DIR/reset.sh"

cat <<YAML | kubectl apply -f - >/dev/null || die "could not create PriorityClasses"
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: cka-14-low
value: 1000
globalDefault: false
description: "CKA lab 14 - batch / low priority"
---
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: cka-14-medium
value: 500000
globalDefault: false
description: "CKA lab 14 - normal services"
YAML

ensure_ns "$NS"
kubectl -n "$NS" create deployment critical-app --image="$IMG_NGINX" --replicas=1 \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null || die "could not create deployment critical-app"
lab_state_set APP_UID "$(kget '{.metadata.uid}' -n "$NS" deploy critical-app)"
