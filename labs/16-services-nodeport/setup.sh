#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-16

ensure_ns "$NS"
kubectl -n "$NS" apply -f - >/dev/null <<YAML || die "could not create lab workloads"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
  labels: {app: shop}
spec:
  replicas: 2
  selector:
    matchLabels: {app: shop}
  template:
    metadata:
      labels: {app: shop, tier: web}
    spec:
      containers:
      - name: nginx
        image: $IMG_NGINX
        ports:
        - name: http
          containerPort: 80
---
apiVersion: v1
kind: Pod
metadata:
  name: legacy
  labels: {app: legacy, gen: v1}
spec:
  containers:
  - name: httpd
    image: $IMG_HTTPD
    ports:
    - containerPort: 80
YAML

# The scenario starts without any Service
kubectl -n "$NS" delete svc --all >/dev/null 2>&1

# Pick a free NodePort (30080 preferred; kind-config.yaml maps it to the host)
used=" $(kubectl get svc -A -o jsonpath='{range .items[*]}{range .spec.ports[*]}{.nodePort}{" "}{end}{end}' 2>/dev/null) "
port=30080
while [[ "$used" == *" $port "* ]]; do
  port=$((port + 1))
  (( port > 32767 )) && port=30000
  (( port == 30079 )) && die "no free NodePort found in 30000-32767"
done
lab_state_set NODEPORT "$port"

kubectl -n "$NS" rollout status deploy/shop --timeout=120s >/dev/null || die "Deployment shop not ready"
wait_pods_ready "$NS" app=legacy 120 || die "Pod legacy not ready"
