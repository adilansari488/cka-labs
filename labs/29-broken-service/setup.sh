#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

ensure_ns cka-29 || die "could not create namespace cka-29"
# web: selector mismatch (webapp vs web), targetPort 8080 (nginx listens on 80),
#      readiness probe on /healthz (nginx answers 404) -> pods never Ready
# api: targetPort refers to a port name that the pods don't define
cat <<YAML | kubectl apply -f - >/dev/null || die "could not create lab objects"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: cka-29
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web
      tier: frontend
  template:
    metadata:
      labels:
        app: web
        tier: frontend
    spec:
      containers:
      - name: nginx
        image: $IMG_NGINX
        ports:
        - name: http
          containerPort: 80
        readinessProbe:
          httpGet:
            path: /healthz
            port: 80
          periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: cka-29
spec:
  selector:
    app: webapp
    tier: frontend
  ports:
  - name: http
    port: 80
    targetPort: 8080
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: cka-29
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: httpd
        image: $IMG_HTTPD
        ports:
        - name: http
          containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: api
  namespace: cka-29
spec:
  selector:
    app: api
  ports:
  - name: http
    port: 8080
    targetPort: api-http
YAML
