#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-12

# ---- quantity helpers (local) -------------------------------------------------
# cpu_m <qty>  -> millicores ("" if not parseable)
cpu_m() {
  awk -v q="$1" 'BEGIN {
    if (q ~ /^[0-9.]+m$/) { sub(/m$/, "", q); printf "%g\n", q; exit }
    if (q ~ /^[0-9.]+$/)  { printf "%g\n", q * 1000; exit } }'
}
# mem_mi <qty> -> MiB ("" if not parseable)
mem_mi() {
  awk -v q="$1" 'BEGIN {
    n = q; sub(/[A-Za-z]+$/, "", n); u = substr(q, length(n) + 1)
    f["Ki"] = 1/1024; f["Mi"] = 1; f["Gi"] = 1024; f["Ti"] = 1048576
    f["k"] = 1000/1048576; f["M"] = 1e6/1048576; f["G"] = 1e9/1048576; f[""] = 1/1048576
    if (n !~ /^[0-9.]+$/ || !(u in f)) exit
    printf "%g\n", n * f[u] }'
}
# between <value> <lo> <hi>
between() { awk -v v="$1" -v lo="$2" -v hi="$3" 'BEGIN { exit !(v != "" && v + 0 >= lo && v + 0 <= hi) }'; }
le() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a != "" && b != "" && a + 0 <= b + 0) }'; }

# ---- LimitRange ---------------------------------------------------------------
lr_pair() { # <default|defaultRequest|max> -> "<cpu>m/<mem>Mi"
  local c m
  c=$(kget "{.spec.limits[?(@.type==\"Container\")].$1.cpu}" -n "$NS" limitrange defaults)
  m=$(kget "{.spec.limits[?(@.type==\"Container\")].$1.memory}" -n "$NS" limitrange defaults)
  echo "$(cpu_m "$c")m/$(mem_mi "$m")Mi"
}
check_eq "LimitRange defaults: default (limits) cpu/memory"   "$(lr_pair default)"        "200m/256Mi"
check_eq "LimitRange defaults: defaultRequest cpu/memory"     "$(lr_pair defaultRequest)" "100m/128Mi"
check_eq "LimitRange defaults: max cpu/memory (800m/1Gi)"     "$(lr_pair max)"            "800m/1024Mi"

# ---- Deployment template --------------------------------------------------------
check_eq "Deployment wordpress was not recreated (same UID)" \
  "$(kget '{.metadata.uid}' -n "$NS" deploy wordpress)" "$(lab_state_get WP_UID || echo '<lab not started>')"
check_eq "ResourceQuota compute-quota unchanged (pods/req.cpu/req.mem/lim.cpu/lim.mem)" \
  "$(kget '{.spec.hard.pods}/{.spec.hard.requests\.cpu}/{.spec.hard.requests\.memory}/{.spec.hard.limits\.cpu}/{.spec.hard.limits\.memory}' -n "$NS" resourcequota compute-quota)" \
  "5/1/1Gi/2/2Gi"

res() { # <containers|initContainers> <name> -> "reqcpu/reqmem/limcpu/limmem" (raw)
  kget "{.spec.template.spec.$1[?(@.name==\"$2\")].resources.requests.cpu}/{.spec.template.spec.$1[?(@.name==\"$2\")].resources.requests.memory}/{.spec.template.spec.$1[?(@.name==\"$2\")].resources.limits.cpu}/{.spec.template.spec.$1[?(@.name==\"$2\")].resources.limits.memory}" \
    -n "$NS" deploy wordpress
}
MAIN=$(res containers wordpress)
INIT=$(res initContainers init-wp)
IFS=/ read -r rc rm lc lm <<<"$MAIN"
check "container wordpress requests: cpu 250m-333m, memory 256Mi-341Mi (got $rc/$rm)" \
  'between "$(cpu_m "$rc")" 250 333 && between "$(mem_mi "$rm")" 256 341.34'
check_eq "container wordpress limits cpu/memory" "$(cpu_m "$lc")m/$(mem_mi "$lm")Mi" "600m/600Mi"
check_eq "init container init-wp has the same requests/limits as wordpress" "$INIT" "$MAIN"

# ---- Runtime -------------------------------------------------------------------
avail3() { [[ "$(kget '{.spec.replicas}/{.status.availableReplicas}' -n "$NS" deploy wordpress)" == "3/3" ]]; }
wait_until 30 avail3
check_eq "wordpress replicas/available" \
  "$(kget '{.spec.replicas}/{.status.availableReplicas}' -n "$NS" deploy wordpress)" "3/3"

running_explicit=$(kubectl -n "$NS" get pods -l app=wordpress -o jsonpath='{range .items[*]}{.status.phase}{"|"}{.spec.containers[?(@.name=="wordpress")].resources.requests.cpu}{"/"}{.spec.containers[?(@.name=="wordpress")].resources.requests.memory}{"|"}{.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null \
  | awk -F'|' -v want="$rc/$rm" '$1 == "Running" && $3 == "" && $2 == want' | wc -l)
check_eq "Running wordpress Pods using the explicit requests ($rc/$rm)" "$running_explicit" "3"

quota_report() {
  local r used hard bad=""
  for r in requests.cpu limits.cpu requests.memory limits.memory; do
    used=$(kget "{.status.used.${r/./\\.}}" -n "$NS" resourcequota compute-quota)
    hard=$(kget "{.status.hard.${r/./\\.}}" -n "$NS" resourcequota compute-quota)
    if [[ $r == *cpu ]]; then le "$(cpu_m "$used")" "$(cpu_m "$hard")" || bad+="$r=$used>$hard "
    else le "$(mem_mi "$used")" "$(mem_mi "$hard")" || bad+="$r=$used>$hard "; fi
  done
  echo "${bad:-ok}"
}
check_eq "ResourceQuota usage within hard limits" "$(quota_report)" "ok"

summary
