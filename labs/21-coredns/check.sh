#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-21 KS=kube-system
B_SEL="$CKA_STATE_DIR/lab-21-kube-dns-selector.json"
DOMAIN=$(lab_state_get CLUSTER_DOMAIN); DOMAIN=${DOMAIN:-cluster.local}
DNS_IP=$(lab_state_get DNS_IP)
DNS_UID=$(lab_state_get DNS_UID)
COREDNS_UID=$(lab_state_get COREDNS_UID)

# resolves <name> <ip>  - nslookup from a temp pod in cka-21 must return <ip>
resolves() { probe_pod "$NS" "" sh -c "nslookup '$1' 2>&1 | grep -qwF '$2'"; }

# ----------------------------------------------------------------- 1. root cause
SEL=$(kget '{.spec.selector}' -n "$KS" svc kube-dns)
if [[ -s "$B_SEL" ]]; then
  check_eq "kube-dns Service selector restored" "$SEL" "$(<"$B_SEL")"
else
  check_eq "kube-dns Service selector restored" "$(kget '{.spec.selector.k8s-app}' -n "$KS" svc kube-dns)" "kube-dns"
fi
check_eq "kube-dns Service not recreated (same UID)" \
  "$(kget '{.metadata.uid}' -n "$KS" svc kube-dns)" "${DNS_UID:-<lab-not-started>}"
check_eq "coredns Deployment not recreated (same UID)" \
  "$(kget '{.metadata.uid}' -n "$KS" deploy coredns)" "${COREDNS_UID:-<lab-not-started>}"
check_contains "kube-dns Service has ready CoreDNS endpoints" \
  " $(kget '{range .items[*].endpoints[*]}{.conditions.ready} {end}' -n "$KS" endpointslices -l kubernetes.io/service-name=kube-dns)" " true"

# ----------------------------------------------------------------- 2. hosts entry
COREFILE=$(kget '{.data.Corefile}' -n "$KS" cm coredns)
check "Corefile has a hosts entry 10.10.10.10 legacy.cka.internal" \
  'grep -Eq "^[[:space:]]*10\.10\.10\.10[[:space:]]+(.*[[:space:]])?legacy\.cka\.internal([[:space:]]|$)" <<<"$COREFILE"'

# ----------------------------------------------------------------- live DNS
K8S_IP=$(kget '{.spec.clusterIP}' -n default svc kubernetes)
WEB_IP=$(kget '{.spec.clusterIP}' -n "$NS" svc web)
check "DNS: kubernetes.default.svc.$DOMAIN resolves" resolves "kubernetes.default.svc.$DOMAIN" "${K8S_IP:-x}"
check "DNS: web.cka-21.svc.$DOMAIN resolves" resolves "web.cka-21.svc.$DOMAIN" "${WEB_IP:-x}"
check "DNS: legacy.cka.internal resolves to 10.10.10.10" resolves legacy.cka.internal 10.10.10.10
check "HTTP http://web (short name) works from cka-21" http_check "$NS" "http://web"

# ----------------------------------------------------------------- 3. files
check_eq "dns-ip.txt contains the kube-dns ClusterIP" \
  "$(tr -d '[:space:]' 2>/dev/null <"$LAB_WORK/dns-ip.txt")" "${DNS_IP:-<lab-not-started>}"
FQDN=$(tr -d '[:space:]' 2>/dev/null <"$LAB_WORK/fqdn.txt")
check_eq "fqdn.txt contains the FQDN of Service web" "${FQDN%.}" "web.cka-21.svc.$DOMAIN"

summary
