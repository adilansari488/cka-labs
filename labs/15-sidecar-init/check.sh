#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-15
D=(-n "$NS" deploy app)
ic()  { kget "{.spec.template.spec.initContainers[?(@.name==\"$1\")]$2}" "${D[@]}"; }
mc()  { kget "{.spec.template.spec.containers[?(@.name==\"$1\")]$2}" "${D[@]}"; }

check_eq "initContainers order" "$(kget '{.spec.template.spec.initContainers[*].name}' "${D[@]}")" "init-config log-shipper"
check_eq "regular containers: only 'app'" "$(kget '{.spec.template.spec.containers[*].name}' "${D[@]}")" "app"
check_eq "init-config is a regular init container (no restartPolicy)" "$(ic init-config .restartPolicy)" ""
check_eq "log-shipper is a native sidecar (restartPolicy: Always)" "$(ic log-shipper .restartPolicy)" "Always"
LS_CMD="$(ic log-shipper '.command[*]') $(ic log-shipper '.args[*]')"
check "log-shipper runs 'tail -F /var/log/app/app.log' (got: $(tr -s "[:space:]" " " <<<"$LS_CMD"))" \
  '[[ "$LS_CMD" == *tail* && "$LS_CMD" == *-F* && "$LS_CMD" == */var/log/app/app.log* ]]'
check_eq "log-shipper and app mount volume 'logs' at /var/log/app" \
  "$(ic log-shipper '.volumeMounts[?(@.mountPath=="/var/log/app")].name')/$(mc app '.volumeMounts[?(@.mountPath=="/var/log/app")].name')" \
  "logs/logs"
check_eq "init-config and app mount emptyDir volume 'config' at /config" \
  "$(ic init-config '.volumeMounts[?(@.mountPath=="/config")].name')/$(mc app '.volumeMounts[?(@.mountPath=="/config")].name')/$(kget '{.spec.template.spec.volumes[?(@.name=="config")].emptyDir}' "${D[@]}" | grep -q . && echo emptyDir)" \
  "config/config/emptyDir"
check_eq "app container command unchanged" \
  "$(mc app .command | md5sum | cut -c1-32)" "$(lab_state_get APP_CMD_SUM || echo '<lab not started>')"

check "rollout of app is complete" kubectl -n "$NS" rollout status deploy/app --timeout=30s
POD=$(kubectl -n "$NS" get pods -l app=app \
  -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null \
  | awk 'NF == 1 {print $1}' | tail -1)
check_eq "Pod ${POD:-?}: init-config completed" \
  "$(kget '{.status.initContainerStatuses[?(@.name=="init-config")].state.terminated.reason}' -n "$NS" pod "$POD")" "Completed"
check_eq "Pod ${POD:-?}: app ready / log-shipper ready" \
  "$(kget '{.status.containerStatuses[?(@.name=="app")].ready}/{.status.initContainerStatuses[?(@.name=="log-shipper")].ready}' -n "$NS" pod "$POD")" \
  "true/true"
ship_logs() { kubectl -n "$NS" logs "$POD" -c log-shipper --tail=20 2>/dev/null | grep -q heartbeat; }
wait_until 10 ship_logs
check "kubectl logs -c log-shipper shows the app's heartbeat lines" ship_logs
check_eq "exec: /config/app.conf in container app" \
  "$(kubectl -n "$NS" exec "$POD" -c app -- cat /config/app.conf 2>/dev/null)" "mode=prod"

summary
