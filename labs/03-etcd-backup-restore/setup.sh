#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access

# ----------------------------------------------------------------- preconditions
ncp=$(kubectl get nodes -l node-role.kubernetes.io/control-plane -o name 2>/dev/null | grep -c .)
(( ncp == 1 )) || skip "This lab needs exactly one control-plane node (found $ncp) - HA etcd restores are out of scope."
CP=$(control_plane_node)
EPOD=$(kubectl -n kube-system get pods -l component=etcd --field-selector "spec.nodeName=$CP" \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
[[ -n "$EPOD" ]] || skip "No stacked etcd static pod on $CP (external etcd is not supported by this lab)."
node_exec "$CP" 'test -f /etc/kubernetes/manifests/etcd.yaml && test -f /etc/kubernetes/manifests/kube-apiserver.yaml' \
  || skip "No /etc/kubernetes/manifests/etcd.yaml on $CP (external etcd is not supported by this lab)."

IMG=$(kget '{.spec.containers[0].image}' -n kube-system pod "$EPOD")
IMG=${IMG%@*}; TAG=${IMG##*:}; VER=${TAG%%-*}; VER=${VER#v}
[[ "$VER" =~ ^3\.[0-9]+\.[0-9]+$ ]] || die "could not determine the etcd version from image '$IMG'"

lab_state_set CP "$CP"
lab_state_set CP_ACCESS "$(node_access_hint "$CP")"
lab_state_set ETCD_POD "$EPOD"
lab_state_set ETCD_VERSION "v$VER"

# ----------------------------------------------------------------- etcdctl / etcdutl on the node
INSTALL=$(cat <<'NODE'
set -e
export PATH=/usr/local/bin:$PATH
have() { command -v "$1" >/dev/null 2>&1; }
if have etcdctl && have etcdutl; then exit 0; fi
case "$(uname -m)" in
  x86_64|amd64) A=amd64 ;; aarch64|arm64) A=arm64 ;; ppc64le) A=ppc64le ;; s390x) A=s390x ;;
  *) echo "unsupported architecture $(uname -m)" >&2; exit 1 ;;
esac
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
F="etcd-v$VER-linux-$A.tar.gz"
got=""
for U in "https://github.com/etcd-io/etcd/releases/download/v$VER/$F" "https://storage.googleapis.com/etcd/v$VER/$F"; do
  if have curl; then curl -fsSL --retry 2 -o "$T/$F" "$U" && got=1 && break
  elif have wget; then wget -q -O "$T/$F" "$U" && got=1 && break
  fi
done
if [ -n "$got" ]; then
  tar -xzf "$T/$F" -C "$T"
  install -m 0755 "$T/etcd-v$VER-linux-$A/etcdctl" "$T/etcd-v$VER-linux-$A/etcdutl" /usr/local/bin/
  exit 0
fi
# Offline fallback: copy the binaries out of the running etcd container (containerd rootfs)
for d in /run/containerd/io.containerd.runtime.v2.task/k8s.io/*/rootfs/usr/local/bin; do
  if [ -x "$d/etcd" ] && [ -x "$d/etcdctl" ] && [ -x "$d/etcdutl" ]; then
    install -m 0755 "$d/etcdctl" "$d/etcdutl" /usr/local/bin/
    exit 0
  fi
done
echo "could not download etcd v$VER (no internet access from the node?)" >&2
exit 1
NODE
)
node_exec "$CP" "VER='$VER'
$INSTALL" >/dev/null || die "could not install etcdctl/etcdutl v$VER on $CP"

# ----------------------------------------------------------------- scenario
ensure_ns cka-03 || die "could not create namespace cka-03"
kubectl -n cka-03 delete configmap delete-me --ignore-not-found >/dev/null 2>&1
kubectl -n cka-03 create configmap keep-me --from-literal=note="restored from the provided snapshot" \
  --dry-run=client -o yaml | kubectl apply -f - >/dev/null || die "could not create ConfigMap keep-me"

node_exec "$CP" '
set -e
export PATH=/usr/local/bin:$PATH
M=/etc/kubernetes/manifests/etcd.yaml
if grep -q etcd-restore "$M"; then
  echo "$M already uses /var/lib/etcd-restore - point it back to the original data dir first" >&2; exit 1
fi
# Backups OUTSIDE the manifests dir (kubelet runs every file in there)
[ -f /root/.cka-03-etcd.yaml.bak ] || cp "$M" /root/.cka-03-etcd.yaml.bak
[ -f /root/.cka-03-kube-apiserver.yaml.bak ] || cp /etc/kubernetes/manifests/kube-apiserver.yaml /root/.cka-03-kube-apiserver.yaml.bak
arg() { grep -oE -- "--$1=[^\"[:space:]]+" "$M" | head -1 | cut -d= -f2-; }
rm -rf /opt/cka-03 /var/lib/etcd-restore
mkdir -p /opt/cka-03
etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert="$(arg trusted-ca-file)" --cert="$(arg cert-file)" --key="$(arg key-file)" \
  snapshot save /opt/cka-03/provided-snapshot.db
etcdutl snapshot status /opt/cka-03/provided-snapshot.db
' >/dev/null 2>&1 || die "could not take the provided snapshot on $CP"

# State after the snapshot: keep-me gone, delete-me present
kubectl -n cka-03 delete configmap keep-me >/dev/null || die "could not delete ConfigMap keep-me"
kubectl -n cka-03 create configmap delete-me --from-literal=note="must be gone after the restore" >/dev/null \
  || die "could not create ConfigMap delete-me"
