#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

ensure_ns cka-06 || die "could not create namespace cka-06"
[[ "$IMG_NGINX_OLD" == *:* && "$IMG_NGINX" == *:* ]] || die "IMG_NGINX / IMG_NGINX_OLD must include a tag"

B="$LAB_WORK/base"
rm -rf "$LAB_WORK/base" "$LAB_WORK/overlays"
mkdir -p "$B" "$LAB_WORK/overlays" || die "cannot create $B"

cat >"$B/deployment.yaml" <<YAML
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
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
      - name: api
        image: $IMG_NGINX_OLD
        ports:
        - containerPort: 80
YAML

cat >"$B/service.yaml" <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: api
  labels:
    app: api
spec:
  selector:
    app: api
  ports:
  - port: 80
    targetPort: 80
YAML

cat >"$B/kustomization.yaml" <<'YAML'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- service.yaml
YAML

kubectl kustomize "$B" >/dev/null 2>&1 || die "base does not build"
lab_state_set BASE_SUM "$(cat "$B"/deployment.yaml "$B"/service.yaml "$B"/kustomization.yaml | cksum)"
lab_state_set BASE_REPO "${IMG_NGINX_OLD%:*}"
lab_state_set NEW_REPO "${IMG_NGINX%:*}"
lab_state_set NEW_TAG "${IMG_NGINX##*:}"
lab_state_set NEW_IMAGE "$IMG_NGINX"
