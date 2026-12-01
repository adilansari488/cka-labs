#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-11
H=(-n "$NS" horizontalpodautoscalers.v2.autoscaling php)

avail_ge2() { [[ "$(kget '{.status.availableReplicas}' -n "$NS" deploy php)" -ge 2 ]]; }
hpa_active() { [[ "$(kget '{.status.conditions[?(@.type=="ScalingActive")].status}' "${H[@]}")" == True ]]; }

check_eq "container php requests.cpu = 100m" \
  "$(kget '{.spec.template.spec.containers[?(@.name=="php")].resources.requests.cpu}' -n "$NS" deploy php)" "100m"
check_eq "container php limits.cpu = 200m" \
  "$(kget '{.spec.template.spec.containers[?(@.name=="php")].resources.limits.cpu}' -n "$NS" deploy php)" "200m"

check "HPA php exists" exists "${H[@]}"
check_eq "HPA scaleTargetRef" \
  "$(kget '{.spec.scaleTargetRef.kind}/{.spec.scaleTargetRef.name}' "${H[@]}")" "Deployment/php"
check_eq "HPA minReplicas/maxReplicas" "$(kget '{.spec.minReplicas}/{.spec.maxReplicas}' "${H[@]}")" "2/6"
check_eq "HPA cpu target (type/averageUtilization)" \
  "$(kget '{.spec.metrics[?(@.resource.name=="cpu")].resource.target.type}/{.spec.metrics[?(@.resource.name=="cpu")].resource.target.averageUtilization}' "${H[@]}")" \
  "Utilization/60"
check_eq "behavior.scaleDown.stabilizationWindowSeconds" \
  "$(kget '{.spec.behavior.scaleDown.stabilizationWindowSeconds}' "${H[@]}")" "120"
check_contains "behavior.scaleUp has policy Pods/2/60s" \
  "$(kget '{range .spec.behavior.scaleUp.policies[*]}{.type}/{.value}/{.periodSeconds} {end}' "${H[@]}")" "Pods/2/60"

wait_until 30 avail_ge2
check "Deployment php has >= 2 available replicas" avail_ge2

if kubectl top nodes >/dev/null 2>&1; then
  wait_until 30 hpa_active
  check "HPA condition ScalingActive=True (metrics flowing; re-run in ~1 min if Pods just restarted)" hpa_active
else
  echo "  ${DIM}(metrics-server not available: skipping the ScalingActive check - install it with cluster/addons.sh metrics-server)${NC}"
fi

summary
