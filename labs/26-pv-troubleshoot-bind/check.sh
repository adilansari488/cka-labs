#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NODE=$(lab_state_get NODE)

kubectl -n cka-26 wait --for=condition=Ready pod/logger --timeout=20s >/dev/null 2>&1

check_eq "PV cka-26-pv was not deleted/recreated" "$(kget '{.metadata.uid}' pv cka-26-pv)" "$(lab_state_get PV_UID)"
check_eq "PV cka-26-pv spec unchanged (2Gi, RWO, slow, Retain)" \
  "$(kget '{.spec.capacity.storage} {.spec.accessModes[*]} {.spec.storageClassName} {.spec.persistentVolumeReclaimPolicy}' pv cka-26-pv)" \
  "2Gi ReadWriteOnce slow Retain"
check_eq "PVC logs is Bound to cka-26-pv" \
  "$(kget '{.status.phase}/{.spec.volumeName}' -n cka-26 pvc logs)" "Bound/cka-26-pv"
check_eq "PV cka-26-pv claimRef is cka-26/logs" \
  "$(kget '{.spec.claimRef.namespace}/{.spec.claimRef.name}' pv cka-26-pv)" "cka-26/logs"
check_eq "pod logger Running on $NODE with PVC logs" \
  "$(kget '{.status.phase}/{.spec.nodeName}/{.spec.volumes[*].persistentVolumeClaim.claimName}' -n cka-26 pod logger)" \
  "Running/$NODE/logs"
check "logger writes to /var/log/app/app.log on the volume" \
  kubectl -n cka-26 exec logger -- test -s /var/log/app/app.log
check_eq "PV cka-26-old was not deleted/recreated (data kept)" \
  "$(kget '{.metadata.uid}' pv cka-26-old)" "$(lab_state_get OLD_UID)"
check_eq "PV cka-26-old still has reclaim policy Retain" \
  "$(kget '{.spec.persistentVolumeReclaimPolicy}' pv cka-26-old)" "Retain"
check_eq "PVC reuse is Bound to cka-26-old" \
  "$(kget '{.status.phase}/{.spec.volumeName}' -n cka-26 pvc reuse)" "Bound/cka-26-old"
check_eq "PV cka-26-old is Bound with claimRef cka-26/reuse" \
  "$(kget '{.status.phase}/{.spec.claimRef.namespace}/{.spec.claimRef.name}' pv cka-26-old)" "Bound/cka-26/reuse"

summary
