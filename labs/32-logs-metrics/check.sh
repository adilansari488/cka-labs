#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
W=$LAB_WORK
TOKEN=$(lab_state_get TOKEN); CRASH=$(lab_state_get CRASH)
TOP=$(kget '{.items[*].metadata.name}' -n cka-32 pods -l app=worker-b)
content() { [[ -f "$1" ]] && cat "$1"; }

check_eq "top-pod.txt names the pod with the highest CPU usage" \
  "$(content "$W/top-pod.txt" | sed 's#^pod/##' | xargs)" "$TOP"
check_contains "audit.log contains the audit container's log lines" "$(content "$W/audit.log")" "AUDIT-TOKEN=$TOKEN"
check "audit.log has only the 'audit' container (no nginx output)" \
  '[[ -s "$W/audit.log" ]] && ! grep -qE "docker-entrypoint|nginx" "$W/audit.log"'
check_contains "crash.log contains the crash message" "$(content "$W/crash.log")" "fatal: config missing $CRASH"
check_eq "crash.log holds the log of exactly one container run" \
  "$(grep -c 'starting worker' "$W/crash.log" 2>/dev/null)" "1"
check_eq "exit-code.txt contains the last exit code of crasher" "$(content "$W/exit-code.txt" | xargs)" "3"
check_contains "events.txt is the table output (has a REASON column)" "$(content "$W/events.txt" | head -1)" "REASON"
check_contains "events.txt contains the crasher BackOff events" "$(content "$W/events.txt" | grep crasher)" "BackOff"
check_contains "events.txt contains events of the worker pods" "$(content "$W/events.txt")" "worker-b"

summary
