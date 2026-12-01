#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access
CP=$(lab_state_get CP); CP=${CP:-$(control_plane_node)}
BK=/opt/cka-03/etcd-backup.db

# run a command as root on the control plane (etcd tools live in /usr/local/bin)
on_cp() { node_exec "$CP" "export PATH=/usr/local/bin:\$PATH; $1" >/dev/null 2>&1; }

# hostPath(s) mounted into the RUNNING etcd container (real runtime state, not the API's view)
running_etcd_mounts() {
  node_exec "$CP" 'export PATH=/usr/local/bin:$PATH; id=$(crictl ps --name "^etcd$" --state running -q 2>/dev/null | head -1)
[ -n "$id" ] && crictl inspect "$id" 2>/dev/null | grep -oE "\"hostPath\": *\"[^\"]*\"" | sed -E "s/.*\"([^\"]*)\"$/\1/" | sort -u' 2>/dev/null
}

ETCD_TLS='M=/etc/kubernetes/manifests/etcd.yaml
arg() { grep -oE -- "--$1=[^\"[:space:]]+" "$M" | head -1 | cut -d= -f2-; }
etcdctl --endpoints=https://127.0.0.1:2379 --cacert="$(arg trusted-ca-file)" --cert="$(arg cert-file)" --key="$(arg key-file)"'

check "etcd-backup.db exists and is a valid snapshot (etcdutl snapshot status)" \
  on_cp "etcdutl snapshot status $BK || etcdctl snapshot status $BK"
check "etcd-backup.db was taken from the live cluster (contains ConfigMap delete-me)" \
  on_cp "grep -aq /registry/configmaps/cka-03/delete-me $BK"
check "/var/lib/etcd-restore contains restored etcd data" \
  on_cp "test -d /var/lib/etcd-restore/member/snap && test -d /var/lib/etcd-restore/member/wal"
check "etcd manifest has a hostPath volume /var/lib/etcd-restore" \
  on_cp "grep -Eq '^[[:space:]]*path:[[:space:]]*/var/lib/etcd-restore/?[[:space:]]*\$' /etc/kubernetes/manifests/etcd.yaml"
check_contains "running etcd container mounts /var/lib/etcd-restore" \
  "$(running_etcd_mounts | sed 's#/$##')" "/var/lib/etcd-restore"
check "etcd endpoint is healthy" on_cp "$ETCD_TLS endpoint health"
check_eq "kube-apiserver /readyz is ok" "$(kubectl get --raw=/readyz --request-timeout=10s 2>/dev/null)" "ok"
check_eq "ConfigMap keep-me exists in cka-03 (restored)" \
  "$(kget '{.metadata.name}' -n cka-03 configmap keep-me --request-timeout=10s)" "keep-me"
check "ConfigMap delete-me no longer exists in cka-03" \
  '[[ "$(kubectl -n cka-03 get configmap delete-me --request-timeout=10s 2>&1)" == *NotFound* ]]'

summary
