#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
PROVISIONER=$(lab_state_get PROVISIONER)

default_scs() {
  kubectl get sc -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}{" "}{.metadata.annotations.storageclass\.beta\.kubernetes\.io/is-default-class}{"\n"}{end}' 2>/dev/null |
    awk '{for (i = 2; i <= NF; i++) if ($i == "true") { print $1; break }}'
}

kubectl -n cka-24 wait --for=condition=Ready pod/app --timeout=30s >/dev/null 2>&1

check_eq "SC cka-24-fast provisioner is $PROVISIONER" "$(kget '{.provisioner}' sc cka-24-fast)" "$PROVISIONER"
check_eq "SC cka-24-fast reclaimPolicy Retain" "$(kget '{.reclaimPolicy}' sc cka-24-fast)" "Retain"
check_eq "SC cka-24-fast volumeBindingMode WaitForFirstConsumer" \
  "$(kget '{.volumeBindingMode}' sc cka-24-fast)" "WaitForFirstConsumer"
check_eq "SC cka-24-fast allowVolumeExpansion true" "$(kget '{.allowVolumeExpansion}' sc cka-24-fast)" "true"
check_eq "cka-24-fast is the one and only default StorageClass" "$(default_scs | xargs)" "cka-24-fast"
check_eq "PVC fast-pvc requests 1Gi" "$(kget '{.spec.resources.requests.storage}' -n cka-24 pvc fast-pvc)" "1Gi"
check_eq "PVC fast-pvc got storageClassName cka-24-fast" \
  "$(kget '{.spec.storageClassName}' -n cka-24 pvc fast-pvc)" "cka-24-fast"
check_eq "PVC fast-pvc is Bound" "$(kget '{.status.phase}' -n cka-24 pvc fast-pvc)" "Bound"
PV=$(kget '{.spec.volumeName}' -n cka-24 pvc fast-pvc)
check_eq "dynamically provisioned PV has reclaim policy Retain" \
  "$(kget '{.spec.persistentVolumeReclaimPolicy}' pv "${PV:-none}")" "Retain"
check_eq "pod app is Running with PVC fast-pvc" \
  "$(kget '{.status.phase}/{.spec.volumes[*].persistentVolumeClaim.claimName}' -n cka-24 pod app)" "Running/fast-pvc"
check "pod app can write to /usr/share/nginx/html" \
  kubectl -n cka-24 exec app -- sh -c 'echo ok > /usr/share/nginx/html/cka-24.txt'

summary
