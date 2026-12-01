#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-22

ensure_ns "$NS"
lab_state_set IMAGE "$IMG_NGINX"

# cluster domain: kubelet config -> Corefile -> cluster.local
node=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
domain=$(kubectl get --raw "/api/v1/nodes/$node/proxy/configz" --request-timeout=10s 2>/dev/null |
         grep -o '"clusterDomain":"[^"]*"' | cut -d'"' -f4)
[[ -z "$domain" ]] && domain=$(kget '{.data.Corefile}' -n kube-system cm coredns | awk '$1 == "kubernetes" {print $2; exit}')
domain=${domain%.}
lab_state_set CLUSTER_DOMAIN "${domain:-cluster.local}"
