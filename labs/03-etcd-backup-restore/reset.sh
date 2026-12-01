#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
has_node_access || exit 0
CP=$(lab_state_get CP 2>/dev/null); CP=${CP:-$(control_plane_node)}
[[ -n "$CP" ]] || exit 0

# 1. Put the original manifests back (only if setup took a backup)
changed=$(node_exec "$CP" '
M=/etc/kubernetes/manifests
c=0
if [ -f /root/.cka-03-kube-apiserver.yaml.bak ]; then
  [ -f $M/kube-apiserver.yaml ] || { cp /root/.cka-03-kube-apiserver.yaml.bak $M/kube-apiserver.yaml; c=1; }
  rm -f /root/.cka-03-kube-apiserver.yaml.bak
fi
if [ -f /root/.cka-03-etcd.yaml.bak ]; then
  cmp -s /root/.cka-03-etcd.yaml.bak $M/etcd.yaml || { cp /root/.cka-03-etcd.yaml.bak $M/etcd.yaml; c=1; }
  rm -f /root/.cka-03-etcd.yaml.bak
fi
echo $c' 2>/dev/null)

etcd_off_restore_dir() {
  node_exec "$CP" 'export PATH=/usr/local/bin:$PATH; id=$(crictl ps --name "^etcd$" --state running -q 2>/dev/null | head -1)
[ -n "$id" ] && ! crictl inspect "$id" 2>/dev/null | grep -q etcd-restore' >/dev/null 2>&1
}
apiserver_ready() { [[ "$(kubectl get --raw=/readyz --request-timeout=5s 2>/dev/null)" == ok ]]; }

if [[ "$changed" == 1 ]]; then
  info "Restoring the original etcd data dir on $CP (control plane restarts, ~1-2 min)..."
  wait_until 180 etcd_off_restore_dir || warn "etcd on $CP has not restarted from its original data dir yet"
  # The API server's watch cache still holds the restored revisions - restart it to rebuild from etcd
  node_exec "$CP" 'export PATH=/usr/local/bin:$PATH; for id in $(crictl ps --name "^kube-apiserver$" -q 2>/dev/null); do crictl stop "$id"; done' >/dev/null 2>&1
  sleep 5
fi
wait_until 180 apiserver_ready || warn "kube-apiserver is not ready yet - check the manifests on $CP"

# 2. Remove lab files; the restore dir only if etcd no longer uses it
node_exec "$CP" '
export PATH=/usr/local/bin:$PATH
rm -rf /opt/cka-03
if ! grep -q etcd-restore /etc/kubernetes/manifests/etcd.yaml 2>/dev/null; then
  id=$(crictl ps --name "^etcd$" --state running -q 2>/dev/null | head -1)
  if [ -z "$id" ] || ! crictl inspect "$id" 2>/dev/null | grep -q etcd-restore; then rm -rf /var/lib/etcd-restore; fi
else
  echo "etcd.yaml still uses /var/lib/etcd-restore - left it in place" >&2
fi' >/dev/null || warn "could not clean up /opt/cka-03 or /var/lib/etcd-restore on $CP"
exit 0
