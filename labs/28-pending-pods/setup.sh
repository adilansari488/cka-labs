#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

DEFAULT_SC=$(kubectl get sc -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}{" "}{.metadata.annotations.storageclass\.beta\.kubernetes\.io/is-default-class}{"\n"}{end}' 2>/dev/null |
  awk '{for (i = 2; i <= NF; i++) if ($i == "true") { print $1; exit }}')
[[ -n "$DEFAULT_SC" ]] || die "No default StorageClass found - run: cluster/addons.sh local-path"

NODE=$(first_worker); NODE2=$(second_worker)
[[ -n "$NODE" ]] || die "No schedulable node found"
HOST2=$(kget '{.metadata.labels.kubernetes\.io/hostname}' node "$NODE2")
[[ -n "$HOST2" ]] || die "Node $NODE2 has no kubernetes.io/hostname label"

# Remove leftovers of an earlier run
for n in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}'); do
  kubectl label nodes "$n" cka28-disk- >/dev/null 2>&1
  kubectl taint nodes "$n" cka-28- >/dev/null 2>&1
done
kubectl taint node "$NODE2" cka-28=reserved:NoSchedule --overwrite >/dev/null || die "could not taint $NODE2"

# Single-worker clusters: NODE == NODE2, so the other pods must tolerate the lab taint as well
EXTRA_TOL=""
[[ "$NODE" == "$NODE2" ]] && EXTRA_TOL='  tolerations:
  - {key: cka-28, operator: Equal, value: reserved, effect: NoSchedule}'

ensure_ns cka-28 || die "could not create namespace cka-28"
CMD='["sh", "-c", "trap '"'"'exit 0'"'"' TERM; while true; do sleep 1; done"]'
cat <<YAML | kubectl apply -f - >/dev/null || die "could not create lab pods"
apiVersion: v1
kind: Pod
metadata:
  name: analytics
  namespace: cka-28
spec:
$EXTRA_TOL
  containers:
  - name: main
    image: $IMG_BUSYBOX
    command: $CMD
    resources:
      requests:
        cpu: "500"
        memory: 32Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: fast-io
  namespace: cka-28
spec:
  nodeSelector:
    cka28-disk: ssd
$EXTRA_TOL
  containers:
  - name: main
    image: $IMG_BUSYBOX
    command: $CMD
---
apiVersion: v1
kind: Pod
metadata:
  name: reserved
  namespace: cka-28
spec:
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
        - matchExpressions:
          - key: kubernetes.io/hostname
            operator: In
            values: ["$HOST2"]
  containers:
  - name: main
    image: $IMG_BUSYBOX
    command: $CMD
---
apiVersion: v1
kind: Pod
metadata:
  name: cache
  namespace: cka-28
spec:
$EXTRA_TOL
  containers:
  - name: main
    image: $IMG_BUSYBOX
    command: $CMD
    volumeMounts:
    - name: cache
      mountPath: /cache
  volumes:
  - name: cache
    persistentVolumeClaim:
      claimName: cache-pvc
YAML

lab_state_set NODE "$NODE"
lab_state_set NODE2 "$NODE2"
lab_state_set DEFAULT_SC "$DEFAULT_SC"
