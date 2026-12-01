#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-27
C='{.spec.template.spec.containers[?(@.name=="api")]'

# "<pod> <restartCounts>" for pods that are not terminating
restarts() {
  kubectl -n $NS get pods "$@" -o jsonpath='{range .items[*]}{.metadata.name}{" "}{range .status.containerStatuses[*]}{.restartCount}{","}{end}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null |
    awk 'NF <= 2' | sort
}
# liveness port, resolving a named port to its containerPort
liveness_port() {
  local p; p=$(kget "$C.livenessProbe.httpGet.port}" -n $NS deploy api)
  if [[ -n "$p" && ! "$p" =~ ^[0-9]+$ ]]; then
    p=$(kget "$C.ports[?(@.name==\"$p\")].containerPort}" -n $NS deploy api)
  fi
  echo "$p"
}

kubectl -n $NS rollout status deploy/api --timeout=25s >/dev/null 2>&1
kubectl -n $NS wait --for=condition=Ready pod/oom --timeout=15s >/dev/null 2>&1

check_eq "Deployment api was not deleted/recreated" "$(kget '{.metadata.uid}' -n $NS deploy api)" "$(lab_state_get API_UID)"
CM_NAME=$(kget "$C.env[?(@.name==\"LOG_LEVEL\")].valueFrom.configMapKeyRef.name}" -n $NS deploy api)
CM_KEY=$(kget "$C.env[?(@.name==\"LOG_LEVEL\")].valueFrom.configMapKeyRef.key}" -n $NS deploy api)
check_eq "LOG_LEVEL still comes from ConfigMap api-config" "$CM_NAME" "api-config"
check "the referenced ConfigMap key '${CM_KEY:-?}' exists in api-config" \
  '[[ -n "$CM_KEY" ]] && kubectl -n cka-27 get cm api-config -o go-template="{{range \$k, \$v := .data}}{{\$k}}{{\"\\n\"}}{{end}}" | grep -qxF -- "$CM_KEY"'
check_eq "liveness probe is still an HTTP GET probe" \
  "$([[ -n "$(kget "$C.livenessProbe.httpGet}" -n $NS deploy api)" ]] && echo yes)" "yes"
check_eq "liveness probe targets the nginx port (80)" "$(liveness_port)" "80"
check_eq "Deployment api: 2 replicas updated, ready and available" \
  "$(kget '{.status.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.status.availableReplicas}' -n $NS deploy api)" "2/2/2/2"
check_eq "api container sees LOG_LEVEL=debug" "$(kubectl -n $NS exec deploy/api -c api -- printenv LOG_LEVEL 2>/dev/null)" "debug"
check_eq "pod oom memory limit is 128Mi" \
  "$(kget '{.spec.containers[0].resources.limits.memory}' -n $NS pod oom)" "128Mi"
check_contains "pod oom command unchanged (still allocates 80M)" \
  "$(kget '{.spec.containers[0].command[*]}' -n $NS pod oom)" "bs=80M count=1"
check_eq "pod oom is Ready" "$(kget '{.status.conditions[?(@.type=="Ready")].status}' -n $NS pod oom)" "True"

info "Watching restart counts for 12s..."
A1=$(restarts -l app=api); O1=$(restarts --field-selector metadata.name=oom)
sleep 12
A2=$(restarts -l app=api); O2=$(restarts --field-selector metadata.name=oom)
check "api pods did not restart during the observation window" '[[ -n "$A1" && "$A1" == "$A2" ]]'
check "pod oom did not restart during the observation window" '[[ -n "$O1" && "$O1" == "$O2" ]]'

summary
