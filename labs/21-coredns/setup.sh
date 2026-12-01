#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-21
KS=kube-system
# Backups live in the state dir (not in the scratch dir the user works in) and are only
# (re)written when the cluster is in its original state, so a failed reset never loses them.
B_SEL="$CKA_STATE_DIR/lab-21-kube-dns-selector.json"
B_CORE="$CKA_STATE_DIR/lab-21-Corefile"
B_SVC_YAML="$CKA_STATE_DIR/lab-21-kube-dns-svc.yaml"
B_CM_YAML="$CKA_STATE_DIR/lab-21-coredns-cm.yaml"

exists -n "$KS" svc kube-dns   || die "Service kube-system/kube-dns not found - unsupported DNS setup"
exists -n "$KS" deploy coredns || die "Deployment kube-system/coredns not found - unsupported DNS setup"
exists -n "$KS" cm coredns     || die "ConfigMap kube-system/coredns not found - unsupported DNS setup"

sel=$(kget '{.spec.selector}' -n "$KS" svc kube-dns)
corefile=$(kget '{.data.Corefile}' -n "$KS" cm coredns)
[[ "$sel" == *'"k8s-app"'* ]] || die "kube-dns selector has no k8s-app key ($sel) - unsupported DNS setup"

if [[ "$sel" != *kube-dnz* && "$corefile" != *cka.internal* ]]; then
  printf '%s' "$sel" >"$B_SEL"
  kget '{.data.Corefile}' -n "$KS" cm coredns >"$B_CORE"
  kubectl -n "$KS" get svc kube-dns -o yaml >"$B_SVC_YAML" 2>/dev/null
  kubectl -n "$KS" get cm coredns -o yaml >"$B_CM_YAML" 2>/dev/null
elif [[ ! -s "$B_SEL" || ! -s "$B_CORE" ]]; then
  die "kube-dns/coredns look modified by a previous run but no backup exists in $CKA_STATE_DIR - restore them manually"
fi
[[ -s "$B_SEL" && -s "$B_CORE" ]] || die "could not back up the DNS configuration"

# cluster domain: kubelet config -> Corefile -> cluster.local
node=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
domain=$(kubectl get --raw "/api/v1/nodes/$node/proxy/configz" --request-timeout=10s 2>/dev/null |
         grep -o '"clusterDomain":"[^"]*"' | cut -d'"' -f4)
[[ -z "$domain" ]] && domain=$(awk '$1 == "kubernetes" {print $2; exit}' "$B_CORE")
domain=${domain%.}
lab_state_set CLUSTER_DOMAIN "${domain:-cluster.local}"
lab_state_set DNS_IP "$(kget '{.spec.clusterIP}' -n "$KS" svc kube-dns)"
lab_state_set DNS_UID "$(kget '{.metadata.uid}' -n "$KS" svc kube-dns)"
lab_state_set COREDNS_UID "$(kget '{.metadata.uid}' -n "$KS" deploy coredns)"

# ----------------------------------------------------------------- workloads
ensure_ns "$NS"
kubectl -n "$NS" apply -f - >/dev/null <<YAML || die "could not create lab workloads"
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 1
  selector:
    matchLabels: {app: web}
  template:
    metadata:
      labels: {app: web}
    spec:
      containers:
      - name: nginx
        image: $IMG_NGINX
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  selector: {app: web}
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: client
spec:
  replicas: 1
  selector:
    matchLabels: {app: client}
  template:
    metadata:
      labels: {app: client}
    spec:
      containers:
      - name: busybox
        image: $IMG_BUSYBOX
        command: ["sh", "-c", "sleep 1d"]
YAML
kubectl -n "$NS" rollout status deploy/web --timeout=120s >/dev/null || die "Deployment web not ready"
kubectl -n "$NS" rollout status deploy/client --timeout=120s >/dev/null || die "Deployment client not ready"

# ----------------------------------------------------------------- the fault
kubectl -n "$KS" patch svc kube-dns --type=json \
  -p '[{"op":"replace","path":"/spec/selector/k8s-app","value":"kube-dnz"}]' >/dev/null \
  || die "could not modify the kube-dns Service"
warn "Cluster DNS is now broken for the WHOLE cluster. './cka reset 21' restores it."
