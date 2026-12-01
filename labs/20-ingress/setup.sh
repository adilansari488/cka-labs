#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-20

ensure_ns "$NS"
kubectl -n "$NS" delete ingress --all >/dev/null 2>&1
kubectl -n "$NS" delete secret app-tls --ignore-not-found >/dev/null 2>&1
kubectl -n "$NS" apply -f - >/dev/null <<YAML || die "could not create lab workloads"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app1
spec:
  replicas: 1
  selector:
    matchLabels: {app: app1}
  template:
    metadata:
      labels: {app: app1}
    spec:
      containers:
      - name: nginx
        image: $IMG_NGINX
        ports:
        - containerPort: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app2
spec:
  replicas: 1
  selector:
    matchLabels: {app: app2}
  template:
    metadata:
      labels: {app: app2}
    spec:
      containers:
      - name: httpd
        image: $IMG_HTTPD
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: app1
spec:
  selector: {app: app1}
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: app2
spec:
  selector: {app: app2}
  ports:
  - port: 80
    targetPort: 80
YAML

# ----------------------------------------------------------------- IngressClass to use
# default class -> "nginx" if present -> first class -> "nginx"
classes=$(kubectl get ingressclass -o jsonpath='{range .items[*]}{.metadata.name}|{.metadata.annotations.ingressclass\.kubernetes\.io/is-default-class}{"\n"}{end}' 2>/dev/null)
IC=$(awk -F'|' '$2=="true" {print $1; exit}' <<<"$classes")
[[ -z "$IC" ]] && grep -q '^nginx|' <<<"$classes" && IC=nginx
[[ -z "$IC" ]] && IC=$(head -1 <<<"$classes" | cut -d'|' -f1)
lab_state_set INGRESSCLASS "${IC:-nginx}"
if [[ -z "$classes" ]]; then
  lab_state_set ICNOTE " (no IngressClass/controller exists in this cluster, so only the specs are graded)"
else
  lab_state_set ICNOTE ""
fi

# ----------------------------------------------------------------- certificate files
mkdir -p "$LAB_WORK"
crt="$LAB_WORK/apps.crt" key="$LAB_WORK/apps.key" host=apps.cka.local
made=0
if command -v openssl >/dev/null 2>&1; then
  if openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj "/CN=$host" -addext "subjectAltName=DNS:$host" \
       -keyout "$key" -out "$crt" >/dev/null 2>&1 ||
     openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj "/CN=$host" \
       -keyout "$key" -out "$crt" >/dev/null 2>&1; then made=1; fi
fi
if (( ! made )); then
  cp "$LAB_DIR/static-tls.crt" "$crt" || die "no TLS material"
  cp "$LAB_DIR/static-tls.key" "$key" || die "no TLS material"
fi

kubectl -n "$NS" rollout status deploy/app1 --timeout=120s >/dev/null || die "Deployment app1 not ready"
kubectl -n "$NS" rollout status deploy/app2 --timeout=120s >/dev/null || die "Deployment app2 not ready"
