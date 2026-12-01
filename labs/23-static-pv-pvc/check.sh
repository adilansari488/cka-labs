#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NODE=$(lab_state_get NODE); HOST=$(lab_state_get NODE_HOST)
MSG="hello from cka-23"

# give freshly created pods a moment
kubectl -n cka-23 wait --for=condition=Ready pod/writer pod/reader --timeout=20s >/dev/null 2>&1

check_eq "PV cka-23-pv capacity is 1Gi" "$(kget '{.spec.capacity.storage}' pv cka-23-pv)" "1Gi"
check_eq "PV cka-23-pv access mode ReadWriteOnce" "$(kget '{.spec.accessModes[*]}' pv cka-23-pv)" "ReadWriteOnce"
check_eq "PV cka-23-pv reclaim policy Retain" "$(kget '{.spec.persistentVolumeReclaimPolicy}' pv cka-23-pv)" "Retain"
check_eq "PV cka-23-pv storageClassName manual" "$(kget '{.spec.storageClassName}' pv cka-23-pv)" "manual"
check_eq "PV cka-23-pv hostPath /mnt/cka-23 (DirectoryOrCreate)" \
  "$(kget '{.spec.hostPath.path} {.spec.hostPath.type}' pv cka-23-pv)" "/mnt/cka-23 DirectoryOrCreate"
check_contains "PV cka-23-pv has required nodeAffinity to $NODE" \
  " $(kget '{.spec.nodeAffinity.required.nodeSelectorTerms[*].matchExpressions[*].values[*]}' pv cka-23-pv) " " $HOST "
check_eq "PVC data requests 500Mi" "$(kget '{.spec.resources.requests.storage}' -n cka-23 pvc data)" "500Mi"
check_eq "PVC data is Bound to cka-23-pv" \
  "$(kget '{.status.phase}/{.spec.volumeName}' -n cka-23 pvc data)" "Bound/cka-23-pv"
check_eq "PV cka-23-pv is Bound to cka-23/data" \
  "$(kget '{.status.phase}/{.spec.claimRef.namespace}/{.spec.claimRef.name}' pv cka-23-pv)" "Bound/cka-23/data"
check_eq "pod writer Running on $NODE using PVC data" \
  "$(kget '{.status.phase}/{.spec.nodeName}/{.spec.volumes[*].persistentVolumeClaim.claimName}' -n cka-23 pod writer)" \
  "Running/$NODE/data"
check_eq "writer: /data/message.txt has the expected content" \
  "$(kubectl -n cka-23 exec writer -- cat /data/message.txt 2>/dev/null)" "$MSG"
check_eq "pod reader Running on $NODE using PVC data" \
  "$(kget '{.status.phase}/{.spec.nodeName}/{.spec.volumes[*].persistentVolumeClaim.claimName}' -n cka-23 pod reader)" \
  "Running/$NODE/data"
check "reader: /input is mounted read-only (write attempt fails)" \
  '[[ "$(kget "{.status.phase}" -n cka-23 pod reader)" == Running ]] && ! kubectl -n cka-23 exec reader -- touch /input/.cka-rw-test'
check_eq "reader: /input/message.txt has the expected content" \
  "$(kubectl -n cka-23 exec reader -- cat /input/message.txt 2>/dev/null)" "$MSG"

summary
