#!/usr/bin/env bash
# Optional cluster add-ons used by some labs.
#   cluster/addons.sh metrics-server   # kubectl top, HPA (labs 11, 32)
#   cluster/addons.sh gateway-api      # Gateway API CRDs (labs 18, 19)
#   cluster/addons.sh envoy-gateway    # a real Gateway API controller (needs helm)
#   cluster/addons.sh ingress-nginx    # an Ingress controller (labs 19, 20)
#   cluster/addons.sh local-path       # dynamic provisioner + default SC (kubeadm VMs without storage)
#   cluster/addons.sh calico           # CNI with NetworkPolicy (kind-config-calico.yaml / kubeadm)
#   cluster/addons.sh recommended      # metrics-server + gateway-api (+ local-path if no default SC)
set -euo pipefail
CKA_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
source "$CKA_ROOT/lib/common.sh"

GATEWAY_API_VERSION="${GATEWAY_API_VERSION:-v1.3.0}"
ENVOY_GATEWAY_VERSION="${ENVOY_GATEWAY_VERSION:-v1.4.0}"
INGRESS_NGINX_VERSION="${INGRESS_NGINX_VERSION:-controller-v1.12.1}"
LOCAL_PATH_VERSION="${LOCAL_PATH_VERSION:-v0.0.30}"
CALICO_VERSION="${CALICO_VERSION:-v3.28.2}"
CKA_ENV="${CKA_ENV:-$(detect_env)}"

metrics_server() {
  info "Installing metrics-server"
  kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
  if [[ "$CKA_ENV" != managed ]]; then
    # kind / kubeadm kubelets use self-signed serving certs
    kubectl -n kube-system patch deployment metrics-server --type=json \
      -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]' || true
  fi
  kubectl -n kube-system rollout status deploy/metrics-server --timeout=180s
}

gateway_api() {
  info "Installing Gateway API CRDs $GATEWAY_API_VERSION (standard channel)"
  kubectl apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/${GATEWAY_API_VERSION}/standard-install.yaml"
}

envoy_gateway() {
  require_cmd helm
  info "Installing Envoy Gateway $ENVOY_GATEWAY_VERSION"
  helm upgrade --install eg oci://docker.io/envoyproxy/gateway-helm --version "$ENVOY_GATEWAY_VERSION" \
    -n envoy-gateway-system --create-namespace
  kubectl -n envoy-gateway-system rollout status deploy/envoy-gateway --timeout=180s
  kubectl apply -f - <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: eg
spec:
  controllerName: gateway.envoyproxy.io/gatewayclass-controller
EOF
}

ingress_nginx() {
  info "Installing ingress-nginx"
  if [[ "$CKA_ENV" == kind ]]; then
    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/${INGRESS_NGINX_VERSION}/deploy/static/provider/kind/deploy.yaml
    kubectl label node "$(control_plane_node)" ingress-ready=true --overwrite
  else
    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/${INGRESS_NGINX_VERSION}/deploy/static/provider/cloud/deploy.yaml
  fi
  kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller --timeout=240s
}

local_path() {
  info "Installing local-path-provisioner $LOCAL_PATH_VERSION"
  kubectl apply -f "https://raw.githubusercontent.com/rancher/local-path-provisioner/${LOCAL_PATH_VERSION}/deploy/local-path-storage.yaml"
  if ! kubectl get sc -o jsonpath='{.items[*].metadata.annotations.storageclass\.kubernetes\.io/is-default-class}' | grep -q true; then
    kubectl patch sc local-path -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
  fi
}

calico() {
  info "Installing Calico $CALICO_VERSION"
  kubectl apply -f "https://raw.githubusercontent.com/projectcalico/calico/${CALICO_VERSION}/manifests/calico.yaml"
  kubectl -n kube-system rollout status ds/calico-node --timeout=300s
}

recommended() {
  metrics_server
  gateway_api
  if ! kubectl get sc -o jsonpath='{.items[*].metadata.annotations.storageclass\.kubernetes\.io/is-default-class}' | grep -q true; then
    local_path
  fi
}

[[ $# -ge 1 ]] || { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }
for a in "$@"; do
  case "$a" in
    metrics-server) metrics_server ;;
    gateway-api)    gateway_api ;;
    envoy-gateway)  envoy_gateway ;;
    ingress-nginx)  ingress_nginx ;;
    local-path)     local_path ;;
    calico)         calico ;;
    recommended)    recommended ;;
    *) die "unknown add-on: $a" ;;
  esac
done
ok "Done."
