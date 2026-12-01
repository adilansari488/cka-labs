#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-22
DOMAIN=$(lab_state_get CLUSTER_DOMAIN); DOMAIN=${DOMAIN:-cluster.local}
SUF="cka-22.svc.$DOMAIN"

svc_eps() {
  kubectl -n "$NS" get endpointslices -l "kubernetes.io/service-name=$1" \
    -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' 2>/dev/null | sort -u | xargs
}
IP0=$(kget '{.status.podIP}' -n "$NS" pod db-0)
IP1=$(kget '{.status.podIP}' -n "$NS" pod db-1)
IP2=$(kget '{.status.podIP}' -n "$NS" pod db-2)
POD_IPS=$(printf '%s\n' "$IP0" "$IP1" "$IP2" | grep . | sort -u | xargs)

# ----------------------------------------------------------------- objects
check_eq "Service db is headless (clusterIP None)" "$(kget '{.spec.clusterIP}' -n "$NS" svc db)" "None"
check_eq "StatefulSet db serviceName is db" "$(kget '{.spec.serviceName}' -n "$NS" sts db)" "db"
check_eq "StatefulSet db podManagementPolicy is Parallel" \
  "$(kget '{.spec.podManagementPolicy}' -n "$NS" sts db)" "Parallel"
check_eq "StatefulSet db has no volumeClaimTemplates" \
  "$(kget '{.metadata.name}:{.spec.volumeClaimTemplates[*].metadata.name}' -n "$NS" sts db)" "db:"
check_eq "StatefulSet db: 3 replicas, 3 ready" \
  "$(kget '{.spec.replicas}/{.status.readyReplicas}' -n "$NS" sts db)" "3/3"
check_eq "Service db endpoints = the 3 db pods" "$(svc_eps db)" "${POD_IPS:-<no db pods>}"
check "Service db-read is a ClusterIP Service with a virtual IP" \
  '[[ "$(kget "{.spec.type}" -n "$NS" svc db-read)" == ClusterIP && "$(kget "{.spec.clusterIP}" -n "$NS" svc db-read)" =~ ^[0-9a-f.:]+$ ]]'
check_eq "Service db-read endpoints = the 3 db pods" "$(svc_eps db-read)" "${POD_IPS:-<no db pods>}"

# ----------------------------------------------------------------- DNS
check "DNS: db-0/db-1/db-2.db.$SUF resolve to their pod IPs" \
  probe_pod "$NS" "" sh -c "nslookup db-0.db.$SUF 2>&1 | grep -qwF '${IP0:-x}' &&
                            nslookup db-1.db.$SUF 2>&1 | grep -qwF '${IP1:-x}' &&
                            nslookup db-2.db.$SUF 2>&1 | grep -qwF '${IP2:-x}'"
check "DNS: db.$SUF returns one A record per pod (3)" \
  probe_pod "$NS" "" sh -c "out=\$(nslookup db.$SUF 2>&1);
    echo \"\$out\" | grep -qwF '${IP0:-x}' && echo \"\$out\" | grep -qwF '${IP1:-x}' && echo \"\$out\" | grep -qwF '${IP2:-x}'"
READ_IP=$(kget '{.spec.clusterIP}' -n "$NS" svc db-read)
check "DNS: db-read.$SUF returns its ClusterIP" \
  probe_pod "$NS" "" sh -c "nslookup db-read.$SUF 2>&1 | grep -qwF '${READ_IP:-x}'"
check "HTTP db-read:80 answers" http_check "$NS" "http://db-read"

# ----------------------------------------------------------------- file
FQDN=$(tr -d '[:space:]' 2>/dev/null <"$LAB_WORK/pod1-fqdn.txt")
check_eq "pod1-fqdn.txt contains the FQDN of the second pod" "${FQDN%.}" "db-1.db.$SUF"

summary
