#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

ensure_ns cka-27 || die "could not create namespace cka-27"

# Faults in api: (1) ConfigMap key LOG_LEVEL doesn't exist (key is log_level) -> CreateContainerConfigError
#                (2) typo in the binary name -> StartError / CrashLoopBackOff
#                (3) liveness probe on port 8080 (nginx listens on 80) -> restarts every few seconds
# Fault in oom:  dd allocates an 80MiB buffer, limit is 32Mi -> OOMKilled
cat <<YAML | kubectl apply -f - >/dev/null || die "could not create lab objects"
apiVersion: v1
kind: ConfigMap
metadata:
  name: api-config
  namespace: cka-27
data:
  log_level: debug
  listen_port: "80"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: cka-27
spec:
  replicas: 2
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
        image: $IMG_NGINX
        command: ["ngnix", "-g", "daemon off;"]
        ports:
        - name: http
          containerPort: 80
        env:
        - name: LOG_LEVEL
          valueFrom:
            configMapKeyRef:
              name: api-config
              key: LOG_LEVEL
        livenessProbe:
          httpGet:
            path: /
            port: 8080
          initialDelaySeconds: 3
          periodSeconds: 3
          failureThreshold: 2
---
apiVersion: v1
kind: Pod
metadata:
  name: oom
  namespace: cka-27
  labels:
    app: oom
spec:
  containers:
  - name: loader
    image: $IMG_BUSYBOX
    command: ["sh", "-c", "echo loading cache; dd if=/dev/zero of=/dev/null bs=80M count=1 && echo cache loaded && trap 'exit 0' TERM && while true; do sleep 1; done"]
    resources:
      requests:
        memory: 16Mi
      limits:
        memory: 32Mi
YAML

lab_state_set API_UID "$(kget '{.metadata.uid}' -n cka-27 deploy api)"
lab_state_set BUSYBOX "$IMG_BUSYBOX"
