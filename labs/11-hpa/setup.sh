#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-11
ensure_ns "$NS"
kubectl -n "$NS" delete hpa php --ignore-not-found >/dev/null 2>&1

cat <<YAML | kubectl apply -f - >/dev/null || die "could not create deployment php"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: php
  namespace: $NS
  labels: {app: php}
spec:
  replicas: 1
  selector:
    matchLabels: {app: php}
  template:
    metadata:
      labels: {app: php}
    spec:
      containers:
      - name: php
        image: $IMG_NGINX
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: php
  namespace: $NS
spec:
  selector: {app: php}
  ports:
  - port: 80
    targetPort: 80
YAML
