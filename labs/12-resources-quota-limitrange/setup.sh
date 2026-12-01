#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-12
ensure_ns "$NS"
kubectl -n "$NS" delete limitrange --all >/dev/null 2>&1
kubectl -n "$NS" delete deploy wordpress --ignore-not-found >/dev/null 2>&1

cat <<YAML | kubectl apply -f - >/dev/null || die "could not create the ResourceQuota"
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: $NS
spec:
  hard:
    pods: "5"
    requests.cpu: "1"
    requests.memory: 1Gi
    limits.cpu: "2"
    limits.memory: 2Gi
YAML
sleep 2   # let quota admission see the new quota before Pods are attempted

cat <<YAML | kubectl apply -f - >/dev/null || die "could not create deployment wordpress"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: wordpress
  namespace: $NS
  labels: {app: wordpress}
spec:
  replicas: 3
  selector:
    matchLabels: {app: wordpress}
  template:
    metadata:
      labels: {app: wordpress}
    spec:
      initContainers:
      - name: init-wp
        image: $IMG_BUSYBOX
        command: ["sh", "-c", "echo preparing wordpress; sleep 1"]
      containers:
      - name: wordpress
        image: $IMG_HTTPD
        ports:
        - containerPort: 80
YAML

lab_state_set WP_UID "$(kget '{.metadata.uid}' -n "$NS" deploy wordpress)"
