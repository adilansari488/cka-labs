#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-28
NODE=$(lab_state_get NODE); NODE2=$(lab_state_get NODE2); DEFAULT_SC=$(lab_state_get DEFAULT_SC)
HOST2=$(kget '{.metadata.labels.kubernetes\.io/hostname}' node "$NODE2")

kubectl -n $NS wait --for=condition=Ready pod/analytics pod/fast-io pod/reserved pod/cache --timeout=30s >/dev/null 2>&1

# a)
check_eq "analytics requests cpu 100m" "$(kget '{.spec.containers[0].resources.requests.cpu}' -n $NS pod analytics)" "100m"
check_eq "analytics is Running" "$(kget '{.status.phase}' -n $NS pod analytics)" "Running"
# b)
check_eq "fast-io still has nodeSelector cka28-disk=ssd" \
  "$(kget '{.spec.nodeSelector.cka28-disk}' -n $NS pod fast-io)" "ssd"
check_eq "node $NODE is labelled cka28-disk=ssd" "$(kget '{.metadata.labels.cka28-disk}' node "$NODE")" "ssd"
check_eq "fast-io is Running on $NODE" "$(kget '{.status.phase}/{.spec.nodeName}' -n $NS pod fast-io)" "Running/$NODE"
# c)
check_contains "taint cka-28=reserved:NoSchedule still on $NODE2" \
  "$(kget '{range .spec.taints[*]}{.key}={.value}:{.effect}{" "}{end}' node "$NODE2")" "cka-28=reserved:NoSchedule"
check_contains "reserved still requires node $NODE2 (nodeAffinity)" \
  " $(kget '{.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[*].matchExpressions[*].values[*]}' -n $NS pod reserved) " " $HOST2 "
check_eq "reserved is Running on $NODE2" "$(kget '{.status.phase}/{.spec.nodeName}' -n $NS pod reserved)" "Running/$NODE2"
# d)
check_eq "PVC cache-pvc is Bound" "$(kget '{.status.phase}' -n $NS pvc cache-pvc)" "Bound"
check_eq "PVC cache-pvc: 1Gi, ReadWriteOnce, class $DEFAULT_SC" \
  "$(kget '{.spec.resources.requests.storage} {.spec.accessModes[*]} {.spec.storageClassName}' -n $NS pvc cache-pvc)" \
  "1Gi ReadWriteOnce $DEFAULT_SC"
check_eq "cache is Running with PVC cache-pvc" \
  "$(kget '{.status.phase}/{.spec.volumes[*].persistentVolumeClaim.claimName}' -n $NS pod cache)" "Running/cache-pvc"

summary
