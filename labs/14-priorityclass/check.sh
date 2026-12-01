#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-14
F="$LAB_WORK/pcs.txt"

# name -> value of every PriorityClass in the cluster
declare -A PCV=()
while read -r n v; do [[ -n "$n" ]] && PCV[$n]=$v; done < <(
  kubectl get priorityclasses -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.value}{"\n"}{end}' 2>/dev/null)

# Expected: highest user-defined value (excluding system-* and the answer itself) minus 1
EXP=$(for n in "${!PCV[@]}"; do echo "$n ${PCV[$n]}"; done |
  awk '$1 !~ /^system-/ && $1 != "cka-14-high" { if (max == "" || $2 + 0 > max + 0) max = $2 }
       END { if (max != "") print max - 1 }')

check "PriorityClass cka-14-high exists" exists priorityclass cka-14-high
check_eq "cka-14-high value = highest user-defined value - 1" "${PCV[cka-14-high]:-}" "$EXP"
check_eq "cka-14-high preemptionPolicy" \
  "$(kget '{.preemptionPolicy}' priorityclass cka-14-high)" "PreemptLowerPriority"
gd=$(kget '{.globalDefault}' priorityclass cka-14-high); gd=${gd:-false}
check_eq "cka-14-high is not globalDefault" "$gd" "false"

check_eq "critical-app uses priorityClassName cka-14-high" \
  "$(kget '{.spec.template.spec.priorityClassName}' -n "$NS" deploy critical-app)" "cka-14-high"
check_eq "critical-app was patched, not recreated (same UID)" \
  "$(kget '{.metadata.uid}' -n "$NS" deploy critical-app)" "$(lab_state_get APP_UID || echo '<lab not started>')"
check "critical-app rollout complete" kubectl -n "$NS" rollout status deploy/critical-app --timeout=30s
check_eq "Running critical-app Pods have .spec.priority = ${PCV[cka-14-high]:-?}" \
  "$(kubectl -n "$NS" get pods -l app=critical-app -o jsonpath='{range .items[*]}{.status.phase}{" "}{.spec.priority}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null \
     | awk '$1 == "Running" && NF == 2 {print $2}' | sort -u | xargs)" \
  "${PCV[cka-14-high]:-<cka-14-high missing>}"

# pcs.txt: every PriorityClass, sorted by value ascending
mapfile -t FNAMES < <(awk '{ n = $1; sub(/^priorityclass[^\/]*\//, "", n); if (n != "" && n != "NAME") print n }' "$F" 2>/dev/null)
check "pcs.txt exists and is not empty" test -s "$F"
missing=""
for n in "${!PCV[@]}"; do
  printf '%s\n' "${FNAMES[@]}" | grep -qxF "$n" || missing+="$n "
done
check_eq "pcs.txt lists all ${#PCV[@]} PriorityClasses (missing)" "${missing:-none}" "none"
order=ascending; prev=""
for n in "${FNAMES[@]}"; do
  v=${PCV[$n]:-}; [[ -z "$v" ]] && continue
  if [[ -n "$prev" ]] && (( v < prev )); then order="not ascending (at $n)"; break; fi
  prev=$v
done
(( ${#FNAMES[@]} == 0 )) && order="empty"
check_eq "pcs.txt is sorted by value" "$order" "ascending"

summary
