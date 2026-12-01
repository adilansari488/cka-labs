#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
DEFAULT_SC=$(lab_state_get DEFAULT_SC)
NS=cka-25

kubectl -n $NS wait --for=condition=Ready pod/web-0 pod/web-1 --timeout=30s >/dev/null 2>&1

check_eq "Service web is headless (clusterIP None)" "$(kget '{.spec.clusterIP}' -n $NS svc web)" "None"
check_eq "StatefulSet web uses serviceName web" "$(kget '{.spec.serviceName}' -n $NS sts web)" "web"
check_eq "volumeClaimTemplate 'data': ReadWriteOnce, 1Gi" \
  "$(kget '{.spec.volumeClaimTemplates[?(@.metadata.name=="data")].spec.accessModes[*]} {.spec.volumeClaimTemplates[?(@.metadata.name=="data")].spec.resources.requests.storage}' -n $NS sts web)" \
  "ReadWriteOnce 1Gi"
check_eq "nginx container mounts 'data' at /usr/share/nginx/html" \
  "$(kget '{.spec.template.spec.containers[*].volumeMounts[?(@.name=="data")].mountPath}' -n $NS sts web)" \
  "/usr/share/nginx/html"
check_eq "PVC retention policy whenScaled=Retain, whenDeleted=Delete" \
  "$(kget '{.spec.persistentVolumeClaimRetentionPolicy.whenScaled}/{.spec.persistentVolumeClaimRetentionPolicy.whenDeleted}' -n $NS sts web)" \
  "Retain/Delete"
check_eq "StatefulSet web scaled to 2 replicas, 2 ready" \
  "$(kget '{.spec.replicas}/{.status.readyReplicas}' -n $NS sts web)" "2/2"
check "pod web-2 is gone" '! kubectl -n cka-25 get pod web-2'
for i in 0 1; do
  check_eq "PVC data-web-$i Bound (class $DEFAULT_SC)" \
    "$(kget '{.status.phase} {.spec.storageClassName}' -n $NS pvc data-web-$i)" "Bound $DEFAULT_SC"
done
check_eq "PVC data-web-2 retained after scale-down (still Bound)" \
  "$(kget '{.status.phase}' -n $NS pvc data-web-2)" "Bound"
for i in 0 1; do
  check_eq "web-$i: index.html on the volume contains 'web-$i'" \
    "$(kubectl -n $NS exec web-$i -- cat /usr/share/nginx/html/index.html 2>/dev/null)" \
    "web-$i"
done
check "http://web-1.web serves 'web-1' (headless DNS)" \
  probe_pod $NS "" sh -c 'wget -q -O - -T 4 http://web-1.web | grep -qx web-1'

summary
