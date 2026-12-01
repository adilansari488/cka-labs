#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-29

# number of distinct ready pods in the EndpointSlices of a service (dual-stack safe)
ready_eps() {
  kubectl -n $NS get endpointslices -l "kubernetes.io/service-name=$1" \
    -o jsonpath='{range .items[*].endpoints[*]}{.conditions.ready} {.targetRef.name}{"\n"}{end}' 2>/dev/null |
    awk '$1 == "true" {print $2}' | sort -u | wc -l | tr -d ' '
}
slice_ports() {
  echo " $(kget '{.items[*].ports[*].port}' -n $NS endpointslices -l "kubernetes.io/service-name=$1") "
}

kubectl -n $NS rollout status deploy/web --timeout=25s >/dev/null 2>&1
kubectl -n $NS rollout status deploy/api --timeout=10s >/dev/null 2>&1

check_eq "web pod labels unchanged (app=web, tier=frontend)" \
  "$(kget '{.spec.template.metadata.labels.app},{.spec.template.metadata.labels.tier}' -n $NS deploy web)" "web,frontend"
check_eq "Service web selects app=web" "$(kget '{.spec.selector.app}' -n $NS svc web)" "web"
check_eq "Service web still listens on port 80" "$(kget '{.spec.ports[*].port}' -n $NS svc web)" "80"
check "web still has a readiness probe" '[[ -n "$(kget "{.spec.template.spec.containers[0].readinessProbe}" -n cka-29 deploy web)" ]]'
check_eq "Deployment web: 2/2 pods Ready" "$(kget '{.status.readyReplicas}/{.status.replicas}' -n $NS deploy web)" "2/2"
check_eq "Service web has 2 ready endpoints" "$(ready_eps web)" "2"
check_contains "Service web endpoints use port 80" "$(slice_ports web)" " 80 "
check "HTTP GET http://web (port 80) from a pod succeeds" http_check $NS "http://web:80/"
check_eq "api pod labels unchanged (app=api)" "$(kget '{.spec.template.metadata.labels.app}' -n $NS deploy api)" "api"
check_eq "Service api still listens on port 8080" "$(kget '{.spec.ports[*].port}' -n $NS svc api)" "8080"
check_eq "Service api has 1 ready endpoint" "$(ready_eps api)" "1"
check_contains "Service api endpoints use port 80" "$(slice_ports api)" " 80 "
check "HTTP GET http://api:8080 from a pod succeeds" http_check $NS "http://api:8080/"

summary
