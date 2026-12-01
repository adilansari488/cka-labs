#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NODE=$(first_worker)
[[ -n "$NODE" ]] || die "No schedulable node found"
HOST=$(kget '{.metadata.labels.kubernetes\.io/hostname}' node "$NODE")
[[ -n "$HOST" ]] || die "Node $NODE has no kubernetes.io/hostname label"

kubectl delete pv cka-26-pv cka-26-old --ignore-not-found --timeout=60s >/dev/null 2>&1
ensure_ns cka-26 || die "could not create namespace cka-26"
lab_state_set NODE "$NODE"

pv() { # name size class path
  cat <<YAML
apiVersion: v1
kind: PersistentVolume
metadata:
  name: $1
spec:
  capacity:
    storage: $2
  accessModes: ["ReadWriteOnce"]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: $3
  hostPath:
    path: $4
    type: DirectoryOrCreate
  nodeAffinity:
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values: ["$HOST"]
YAML
}

# --- 1. a Released PV: bind it to a claim, then delete the claim (Retain keeps the PV)
{ pv cka-26-old 1Gi archive /mnt/cka-26/old; cat <<'YAML'
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: old-data
  namespace: cka-26
spec:
  storageClassName: archive
  volumeName: cka-26-old
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 1Gi
YAML
} | kubectl apply -f - >/dev/null || die "could not create PV cka-26-old"
wait_until 60 '[[ "$(kget "{.status.phase}" -n cka-26 pvc old-data)" == Bound ]]' || die "PVC old-data did not bind"
kubectl -n cka-26 delete pvc old-data --timeout=60s >/dev/null || die "could not delete PVC old-data"
wait_until 60 '[[ "$(kget "{.status.phase}" pv cka-26-old)" == Released ]]' || die "PV cka-26-old did not become Released"

# --- 2. the PV for the logger + a PVC that cannot match it, and the new claim for the old data
{ pv cka-26-pv 2Gi slow /mnt/cka-26/logs; cat <<YAML
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: logs
  namespace: cka-26
spec:
  storageClassName: fast
  accessModes: ["ReadWriteMany"]
  resources:
    requests:
      storage: 5Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: logger
  namespace: cka-26
  labels:
    app: logger
spec:
  containers:
  - name: logger
    image: $IMG_BUSYBOX
    command: ["sh", "-c", "trap 'exit 0' TERM; while true; do date >> /var/log/app/app.log; sleep 5; done"]
    volumeMounts:
    - name: logs
      mountPath: /var/log/app
  volumes:
  - name: logs
    persistentVolumeClaim:
      claimName: logs
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: reuse
  namespace: cka-26
spec:
  storageClassName: archive
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 1Gi
YAML
} | kubectl apply -f - >/dev/null || die "could not create the lab objects"

lab_state_set PV_UID "$(kget '{.metadata.uid}' pv cka-26-pv)"
lab_state_set OLD_UID "$(kget '{.metadata.uid}' pv cka-26-old)"
