#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

rand() { od -An -N"$1" -tx1 /dev/urandom | tr -d ' \n'; }
TOKEN=$(rand 6); CRASH=$(rand 4)
[[ -n "$TOKEN" && -n "$CRASH" ]] || die "could not generate random tokens"

ensure_ns cka-32 || die "could not create namespace cka-32"

burner() { # name cpu-limit
  cat <<YAML
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: $1
  namespace: cka-32
spec:
  replicas: 1
  selector:
    matchLabels:
      app: $1
  template:
    metadata:
      labels:
        app: $1
        group: workers
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: worker
        image: $IMG_BUSYBOX
        command: ["sh", "-c", "while true; do :; done"]
        resources:
          requests:
            cpu: 10m
            memory: 8Mi
          limits:
            cpu: $2
            memory: 32Mi
YAML
}

{
  burner worker-a 50m
  burner worker-b 300m
  burner worker-c 150m
  sed -e "s|__TOKEN__|$TOKEN|g" -e "s|__CRASH__|$CRASH|g" \
      -e "s|__BUSYBOX__|$IMG_BUSYBOX|g" -e "s|__NGINX__|$IMG_NGINX|g" <<'YAML'
---
apiVersion: v1
kind: Pod
metadata:
  name: multi
  namespace: cka-32
spec:
  terminationGracePeriodSeconds: 5
  containers:
  - name: app
    image: __NGINX__
  - name: audit
    image: __BUSYBOX__
    command:
    - sh
    - -c
    - |
      trap 'exit 0' TERM
      i=0
      while true; do
        i=$((i + 1))
        echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) audit event=$i user=admin action=login AUDIT-TOKEN=__TOKEN__"
        sleep 5
      done
---
apiVersion: v1
kind: Pod
metadata:
  name: crasher
  namespace: cka-32
spec:
  containers:
  - name: crasher
    image: __BUSYBOX__
    command:
    - sh
    - -c
    - |
      n=$(( $(cat /state/count 2>/dev/null || echo 0) + 1 ))
      echo "$n" > /state/count
      echo "starting worker (attempt $n)"
      echo "reading /etc/worker/config.yaml"
      echo "fatal: config missing __CRASH__"
      exit 3
    volumeMounts:
    - name: state
      mountPath: /state
  volumes:
  - name: state
    emptyDir: {}
YAML
} | kubectl apply -f - >/dev/null || die "could not create lab objects"

lab_state_set TOKEN "$TOKEN"
lab_state_set CRASH "$CRASH"

# kubectl wait -l fails at once if no pod matches yet -> wait for the ReplicaSets to create them
wait_until 60 '(( $(kubectl -n cka-32 get pods -l group=workers -o name | wc -l) >= 3 ))'
wait_pods_ready cka-32 group=workers 180 || warn "worker pods are not Ready yet"
wait_until 90 '[[ "$(kget "{.status.containerStatuses[0].restartCount}" -n cka-32 pod crasher)" =~ ^[1-9] ]]' ||
  warn "crasher has not restarted yet - wait a little before task 3"
kubectl top nodes >/dev/null 2>&1 || warn "metrics-server not available - install it with: cluster/addons.sh metrics-server"
exit 0
