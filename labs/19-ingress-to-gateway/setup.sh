#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-19
FALLBACK_GC=cka-19-gc
GATEWAY_API_VERSION="${GATEWAY_API_VERSION:-v1.3.0}"   # keep in sync with cluster/addons.sh

# ----------------------------------------------------------------- Gateway API CRDs
crds="gatewayclasses.gateway.networking.k8s.io gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io"
missing=0; for c in $crds; do exists crd "$c" || missing=1; done
if (( missing )); then
  info "Gateway API CRDs not found - installing $GATEWAY_API_VERSION (standard channel)"
  kubectl apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/${GATEWAY_API_VERSION}/standard-install.yaml" >/dev/null \
    || die "could not install the Gateway API CRDs (try: cluster/addons.sh gateway-api)"
  for c in $crds; do
    kubectl wait --for=condition=Established "crd/$c" --timeout=60s >/dev/null || die "CRD $c not established"
  done
fi

# ----------------------------------------------------------------- GatewayClass
# Prefer a real one (eg, then any Accepted class). Ignore other labs' placeholder classes.
classes=$(kubectl get gatewayclass -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' 2>/dev/null | grep -Ev '^cka-[0-9]+-gc$')
GC=""
if grep -qx eg <<<"$classes"; then GC=eg; fi
if [[ -z "$GC" ]]; then
  for c in $classes; do
    if [[ "$(kget '{.status.conditions[?(@.type=="Accepted")].status}' gatewayclass "$c")" == True ]]; then GC=$c; break; fi
  done
fi
[[ -z "$GC" ]] && GC=$(head -1 <<<"$classes")
if [[ -z "$GC" ]]; then
  kubectl apply -f - >/dev/null <<YAML || die "could not create GatewayClass $FALLBACK_GC"
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: $FALLBACK_GC
spec:
  controllerName: example.com/cka-none
  description: "CKA lab placeholder - no controller implements it (spec-only checks)"
YAML
  GC=$FALLBACK_GC
fi
lab_state_set GWCLASS "$GC"
if [[ "$GC" == "$FALLBACK_GC" ]]; then
  lab_state_set GWNOTE " (a placeholder created by this lab: no controller implements it, so only the specs are graded)"
else
  lab_state_set GWNOTE ""
fi

# ----------------------------------------------------------------- workloads
ensure_ns "$NS"
kubectl -n "$NS" apply -f - >/dev/null <<YAML || die "could not create lab workloads"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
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
  name: cart
spec:
  replicas: 1
  selector:
    matchLabels: {app: cart}
  template:
    metadata:
      labels: {app: cart}
    spec:
      containers:
      - name: httpd
        image: $IMG_HTTPD
        command: ["sh", "-c"]
        args:
        - mkdir -p /usr/local/apache2/htdocs/cart &&
          echo cart-backend > /usr/local/apache2/htdocs/index.html &&
          echo cart-backend > /usr/local/apache2/htdocs/cart/index.html &&
          exec httpd-foreground
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  selector: {app: web}
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: cart
spec:
  selector: {app: cart}
  ports:
  - port: 80
    targetPort: 80
YAML

# ----------------------------------------------------------------- TLS secret
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
host=shop.cka.local
made=0
if command -v openssl >/dev/null 2>&1; then
  if openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj "/CN=$host" -addext "subjectAltName=DNS:$host" \
       -keyout "$tmp/tls.key" -out "$tmp/tls.crt" >/dev/null 2>&1 ||
     openssl req -x509 -newkey rsa:2048 -nodes -days 365 -subj "/CN=$host" \
       -keyout "$tmp/tls.key" -out "$tmp/tls.crt" >/dev/null 2>&1; then made=1; fi
fi
if (( ! made )); then
  cp "$LAB_DIR/static-tls.crt" "$tmp/tls.crt" || die "no TLS material"
  cp "$LAB_DIR/static-tls.key" "$tmp/tls.key" || die "no TLS material"
fi
kubectl -n "$NS" create secret tls shop-tls --cert="$tmp/tls.crt" --key="$tmp/tls.key" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null || die "could not create secret shop-tls"

# ----------------------------------------------------------------- the Ingress to migrate
mkdir -p "$LAB_WORK"
cat >"$LAB_WORK/shop-ingress.yaml" <<'YAML'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: shop
  namespace: cka-19
  annotations:
    nginx.ingress.kubernetes.io/ssl-redirect: "true"      # plain HTTP -> HTTPS
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - shop.cka.local
    secretName: shop-tls
  rules:
  - host: shop.cka.local
    http:
      paths:
      - path: /cart
        pathType: Prefix
        backend:
          service:
            name: cart
            port:
              number: 80
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web
            port:
              number: 80
YAML
kubectl apply -f "$LAB_WORK/shop-ingress.yaml" >/dev/null || die "could not create Ingress shop"

kubectl -n "$NS" rollout status deploy/web --timeout=120s >/dev/null || die "Deployment web not ready"
kubectl -n "$NS" rollout status deploy/cart --timeout=120s >/dev/null || die "Deployment cart not ready"
