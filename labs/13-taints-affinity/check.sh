#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-13
N1=$(lab_state_get NODE1); N1=${N1:-$(first_worker)}
N2=$(lab_state_get NODE2); N2=${N2:-$(second_worker)}
[[ -n "$N1" && "$N1" != "$N2" ]] || skip "This lab needs at least two schedulable (worker) nodes"

# Node names of Running, non-terminating Pods matching a label selector
running_nodes() {
  kubectl -n "$NS" get pods -l "$1" \
    -o jsonpath='{range .items[*]}{.status.phase}{" "}{.spec.nodeName}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' 2>/dev/null \
    | awk '$1 == "Running" && NF == 2 {print $2}'
}
# tolerates <jsonpath-to-podspec> <kubectl get args...>  -> 0 if it tolerates dedicated=db:NoSchedule
tolerates() {
  local p=$1; shift
  kget "{range $p.tolerations[*]}{.key}|{.operator}|{.value}|{.effect}{\"\\n\"}{end}" "$@" \
    | awk -F'|' '($1 == "dedicated" && ($2 == "Exists" || $3 == "db") && ($4 == "" || $4 == "NoSchedule")) ||
                 ($1 == "" && $2 == "Exists") {f = 1} END {exit !f}'
}
pods_up() { [[ $(running_nodes app=db | wc -l) -ge 2 && $(running_nodes app=cache | wc -l) -ge 2 ]] && \
            [[ "$(kget '{.status.phase}' -n "$NS" pod nosched)" == Running ]]; }

# ---- nodes ---------------------------------------------------------------------
check_eq "node $N1 has label disktype=ssd" "$(kget '{.metadata.labels.disktype}' node "$N1")" "ssd"
check_eq "only $N1 carries disktype=ssd" \
  "$(kubectl get nodes -l disktype=ssd -o jsonpath='{.items[*].metadata.name}' 2>/dev/null)" "$N1"
check_contains "node $N1 has taint dedicated=db:NoSchedule" \
  "$(kget '{range .spec.taints[*]}{.key}={.value}:{.effect} {end}' node "$N1")" "dedicated=db:NoSchedule"

wait_until 30 pods_up

# ---- db ------------------------------------------------------------------------
check "db tolerates dedicated=db:NoSchedule" tolerates .spec.template.spec -n "$NS" deploy db
check_contains "db uses required nodeAffinity on disktype=ssd" \
  "$(kget '{.spec.template.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms[*].matchExpressions[?(@.key=="disktype")].values[*]}' -n "$NS" deploy db)" "ssd"
check_eq "2 db Pods Running, all on $N1" "$(running_nodes app=db | sort | xargs)" "$N1 $N1"

# ---- cache ---------------------------------------------------------------------
check_contains "cache has required podAntiAffinity on kubernetes.io/hostname" \
  "$(kget '{.spec.template.spec.affinity.podAntiAffinity.requiredDuringSchedulingIgnoredDuringExecution[*].topologyKey}' -n "$NS" deploy cache)" \
  "kubernetes.io/hostname"
check_contains "cache has preferred podAffinity to app=db" \
  "$(kget '{.spec.template.spec.affinity.podAffinity.preferredDuringSchedulingIgnoredDuringExecution[*].podAffinityTerm.labelSelector.matchLabels.app} {.spec.template.spec.affinity.podAffinity.preferredDuringSchedulingIgnoredDuringExecution[*].podAffinityTerm.labelSelector.matchExpressions[*].values[*]}' -n "$NS" deploy cache)" \
  "db"
check "cache tolerates dedicated=db:NoSchedule (may run on $N1)" tolerates .spec.template.spec -n "$NS" deploy cache
cache_nodes=$(running_nodes app=cache)
check_eq "2 cache Pods Running on 2 different nodes" \
  "$(grep -c . <<<"$cache_nodes")/$(sort -u <<<"$cache_nodes" | grep -c .)" "2/2"

# ---- nosched -------------------------------------------------------------------
check "Pod nosched exists and has no toleration for the dedicated taint" \
  'exists -n "$NS" pod nosched && ! tolerates .spec -n "$NS" pod nosched'
ns_node=$(kget '{.spec.nodeName}' -n "$NS" pod nosched)
check "Pod nosched is Running and not on $N1 (on: ${ns_node:-none})" \
  '[[ "$(kget "{.status.phase}" -n "$NS" pod nosched)" == Running && -n "$ns_node" && "$ns_node" != "$N1" ]]'

summary
