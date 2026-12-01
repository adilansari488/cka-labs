#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-15
# Native sidecars: beta + enabled by default since 1.29 (GA in 1.33)
minor=$(kubectl version -o json 2>/dev/null | sed -n 's/.*"minor": *"\([0-9]*\).*/\1/p' | tail -1)
if [[ -n "$minor" ]] && (( minor < 29 )); then
  skip "Native sidecar containers need Kubernetes >= 1.29 (server is 1.$minor)"
fi

ensure_ns "$NS"
kubectl -n "$NS" delete deploy app --ignore-not-found >/dev/null 2>&1

# Quoted heredoc: keep $(date) literal; image substituted with sed
sed "s#__IMG__#$IMG_BUSYBOX#" <<'YAML' | kubectl apply -f - >/dev/null || die "could not create deployment app"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app
  namespace: cka-15
  labels: {app: app}
spec:
  replicas: 1
  selector:
    matchLabels: {app: app}
  template:
    metadata:
      labels: {app: app}
    spec:
      containers:
      - name: app
        image: __IMG__
        command:
        - sh
        - -c
        - |
          trap 'exit 0' TERM
          while true; do
            echo "$(date '+%F %T') heartbeat from app" >> /var/log/app/app.log
            sleep 2
          done
        volumeMounts:
        - name: logs
          mountPath: /var/log/app
      volumes:
      - name: logs
        emptyDir: {}
YAML

lab_state_set IMG "$IMG_BUSYBOX"
lab_state_set APP_CMD_SUM "$(kget '{.spec.template.spec.containers[?(@.name=="app")].command}' -n "$NS" deploy app | md5sum | cut -c1-32)"
kubectl -n "$NS" rollout status deploy/app --timeout=120s >/dev/null 2>&1 || warn "deployment app is not ready yet"
