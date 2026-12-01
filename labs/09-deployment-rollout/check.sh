#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-09
NEW_IMG=$(lab_state_get NEW_IMG);     NEW_IMG=${NEW_IMG:-$IMG_NGINX}
NEW_CAUSE=$(lab_state_get NEW_CAUSE); NEW_CAUSE=${NEW_CAUSE:-upgrade to ${IMG_NGINX##*:}}
BAD_IMG=$(lab_state_get BAD_IMG);     BAD_IMG=${BAD_IMG:-${IMG_NGINX%:*}:9.9.9-cka}
BAD_CAUSE=$(lab_state_get BAD_CAUSE); BAD_CAUSE=${BAD_CAUSE:-upgrade to 9.9.9-cka}
HIST="$LAB_WORK/history.txt"

check_eq "strategy type is RollingUpdate" \
  "$(kget '{.spec.strategy.type}' -n "$NS" deploy web)" "RollingUpdate"
check_eq "rollingUpdate.maxSurge is 1" \
  "$(kget '{.spec.strategy.rollingUpdate.maxSurge}' -n "$NS" deploy web)" "1"
mu=$(kget '{.spec.strategy.rollingUpdate.maxUnavailable}' -n "$NS" deploy web); [[ "$mu" == "0%" ]] && mu=0
check_eq "rollingUpdate.maxUnavailable is 0" "$mu" "0"

check_eq "web runs image $NEW_IMG" \
  "$(kget '{.spec.template.spec.containers[0].image}' -n "$NS" deploy web)" "$NEW_IMG"
check "rollout of web is complete" kubectl -n "$NS" rollout status deploy/web --timeout=30s
check_eq "replicas / available / updated" \
  "$(kget '{.spec.replicas}/{.status.availableReplicas}/{.status.updatedReplicas}' -n "$NS" deploy web)" "4/4/4"

imgs=$(kget '{.items[*].spec.containers[*].image}' -n "$NS" pods)
check_eq "no Pod uses $BAD_IMG" "$(tr ' ' '\n' <<<"$imgs" | grep -cxF "$BAD_IMG")" "0"

check_eq "current change-cause is '$NEW_CAUSE'" \
  "$(kget '{.metadata.annotations.kubernetes\.io/change-cause}' -n "$NS" deploy web)" "$NEW_CAUSE"
check_contains "rollout history shows '$NEW_CAUSE'" \
  "$(kubectl -n "$NS" rollout history deploy/web 2>/dev/null)" "$NEW_CAUSE"

# The broken release must have happened (a ReplicaSet with the bad image exists)
bad_rs=$(kubectl -n "$NS" get rs -o jsonpath='{range .items[*]}{.spec.template.spec.containers[0].image}{"|"}{.metadata.annotations.kubernetes\.io/change-cause}{"\n"}{end}' 2>/dev/null \
  | awk -F'|' -v img="$BAD_IMG" '$1 == img {print $2; exit}')
check "broken rollout to $BAD_IMG was performed (its ReplicaSet exists)" \
  'kubectl -n "$NS" get rs -o jsonpath="{.items[*].spec.template.spec.containers[0].image}" | tr " " "\n" | grep -qxF "$BAD_IMG"'
check_eq "broken revision recorded change-cause '$BAD_CAUSE'" "$bad_rs" "$BAD_CAUSE"

rev=$(kget '{.metadata.annotations.deployment\.kubernetes\.io/revision}' -n "$NS" deploy web)
check_contains "history.txt contains '$NEW_CAUSE'" "$(cat "$HIST" 2>/dev/null)" "$NEW_CAUSE"
check_eq "history.txt was saved after the rollback (latest revision listed)" \
  "$(awk '$1 ~ /^[0-9]+$/ {r = $1} END {print r}' "$HIST" 2>/dev/null)" "${rev:-<deployment has no revision>}"

summary
