#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-16
NODEPORT=$(lab_state_get NODEPORT); NODEPORT=${NODEPORT:-30080}

# sorted, space-separated endpoint addresses of a Service (EndpointSlices)
svc_eps() {
  kubectl -n "$NS" get endpointslices -l "kubernetes.io/service-name=$1" \
    -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' 2>/dev/null | sort -u | xargs
}
pod_ips() {
  kubectl -n "$NS" get pods -l "$1" --field-selector=status.phase=Running \
    -o jsonpath='{range .items[*]}{.status.podIP}{"\n"}{end}' 2>/dev/null | sort -u | xargs
}
SHOP_IPS=$(pod_ips app=shop)
LEGACY_IP=$(kget '{.status.podIP}' -n "$NS" pod legacy)

# 1. shop
check_eq "Service shop is type ClusterIP" "$(kget '{.spec.type}' -n "$NS" svc shop)" "ClusterIP"
check_eq "Service shop port is 8080" "$(kget '{.spec.ports[0].port}' -n "$NS" svc shop)" "8080"
check_eq "Service shop targetPort is the named port 'http'" \
  "$(kget '{.spec.ports[0].targetPort}' -n "$NS" svc shop)" "http"
check_eq "Service shop endpoints = the shop pods" "$(svc_eps shop)" "${SHOP_IPS:-<no shop pods>}"

# 2. shop-np
check_eq "Service shop-np is type NodePort" "$(kget '{.spec.type}' -n "$NS" svc shop-np)" "NodePort"
check_eq "Service shop-np port 80 / nodePort $NODEPORT" \
  "$(kget '{.spec.ports[0].port}/{.spec.ports[0].nodePort}' -n "$NS" svc shop-np)" "80/$NODEPORT"
check_eq "Service shop-np endpoints = the shop pods" "$(svc_eps shop-np)" "${SHOP_IPS:-<no shop pods>}"

# 3. legacy-svc
check_eq "Service legacy-svc port 8000 -> targetPort 80" \
  "$(kget '{.spec.ports[0].port}->{.spec.ports[0].targetPort}' -n "$NS" svc legacy-svc)" "8000->80"
check_eq "Service legacy-svc endpoint is the legacy pod" "$(svc_eps legacy-svc)" "${LEGACY_IP:-<no legacy pod>}"

# 4. endpoints file
F="$LAB_WORK/endpoints.txt"
FILE_IPS=$( { grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' "$F" 2>/dev/null || true; } | sort -u | xargs)
check_eq "endpoints.txt lists the shop endpoint IPs" "$FILE_IPS" "${SHOP_IPS:-<no shop pods>}"

# Live traffic
check "HTTP shop.cka-16:8080 answers (from a pod)" http_check "$NS" "http://shop.cka-16:8080"
NP_CIP=$(kget '{.spec.clusterIP}' -n "$NS" svc shop-np)
check "HTTP shop-np ClusterIP:80 answers" http_check "$NS" "http://${NP_CIP:-0.0.0.0}:80"
check "HTTP legacy-svc:8000 answers" http_check "$NS" "http://legacy-svc:8000"
if [[ "$CKA_ENV" == kind ]]; then
  NODE_IP=$(kget '{.status.addresses[?(@.type=="InternalIP")].address}' node "$(first_worker)")
  check "HTTP <nodeIP>:$NODEPORT answers (NodePort)" http_check "$NS" "http://${NODE_IP%% *}:$NODEPORT"
fi

summary
