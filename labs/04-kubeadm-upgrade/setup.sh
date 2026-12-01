#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_env kubeadm

CP=$(control_plane_node)
[[ -n "$CP" ]] || die "No control-plane node found"
node_exec "$CP" 'command -v kubeadm' >/dev/null 2>&1 || die "cannot run kubeadm on $CP (check SSH access: ./cka env)"

# a > b ?  (version strings without leading v)
ver_gt() { [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" == "$1" ]]; }
minor()  { local v=${1#v}; v=${v#*.}; echo "${v%%.*}"; }

# Current cluster version = kube-apiserver image tag on the control plane
img=$(kget '{.spec.containers[0].image}' -n kube-system pod "kube-apiserver-$CP"); img=${img%@*}
CUR=${img##*:}; CUR=${CUR#v}
[[ "$CUR" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "could not determine the cluster version from kube-apiserver image '$img'"
CUR_MINOR=$(minor "$CUR")

# Package manager + kubeadm versions available in the node's repo
out=$(node_exec "$CP" '
if command -v apt-get >/dev/null 2>&1; then P=apt
elif command -v dnf >/dev/null 2>&1; then P=dnf
elif command -v yum >/dev/null 2>&1; then P=yum
else P=unknown; fi
echo "PKG=$P"
case $P in
  apt) apt-get update -qq >/dev/null 2>&1 || true
       apt-cache madison kubeadm 2>/dev/null | cut -d"|" -f2 | tr -d " " | sed "s/^/AVAIL=/" ;;
  dnf|yum) $P -q list --showduplicates --disableexcludes=all kubeadm 2>/dev/null \
       | grep "^kubeadm" | tr -s " " | cut -d" " -f2 | sed "s/^/AVAIL=/" ;;
esac' 2>/dev/null)
PKG=$(sed -n 's/^PKG=//p' <<<"$out" | head -1)
[[ "$PKG" == apt || "$PKG" == dnf || "$PKG" == yum ]] || die "unsupported package manager on $CP (need apt, dnf or yum)"

if [[ -n "${CKA_UPGRADE_TARGET:-}" ]]; then
  T=${CKA_UPGRADE_TARGET#v}
  [[ "$T" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "CKA_UPGRADE_TARGET must look like 1.33.2 (got '$CKA_UPGRADE_TARGET')"
  ver_gt "$T" "$CUR" || die "CKA_UPGRADE_TARGET $T is not newer than the current version $CUR"
  (( $(minor "$T") <= CUR_MINOR + 1 )) || die "kubeadm can only upgrade one minor version at a time ($CUR -> $T)"
else
  T=""
  while read -r v; do
    v=${v#*:}; v=${v%%-*}                       # strip epoch and package revision
    [[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || continue
    (( $(minor "$v") <= CUR_MINOR + 1 )) || continue
    ver_gt "$v" "$CUR" || continue
    if [[ -z "$T" ]] || ver_gt "$v" "$T"; then T=$v; fi
  done < <(sed -n 's/^AVAIL=//p' <<<"$out")
  if [[ -z "$T" ]]; then
    N="1.$((CUR_MINOR + 1))"; C="1.$CUR_MINOR"
    skip "No kubeadm package newer than v$CUR is available on $CP.
       Switch the pkgs.k8s.io repo on $CP to the next minor (v$N), then run ./cka start 04 again:
         apt: sudo sed -i 's#/v$C/#/v$N/#' /etc/apt/sources.list.d/kubernetes.list && sudo apt-get update
         dnf: sudo sed -i 's#/v$C/#/v$N/#g' /etc/yum.repos.d/kubernetes.repo
       (or export CKA_UPGRADE_TARGET=<version> if you know a version that is available)"
  fi
fi

lab_state_set CP "$CP"
lab_state_set CP_ACCESS "$(node_access_hint "$CP")"
lab_state_set CURRENT "v$CUR"
lab_state_set TARGET "v$T"
lab_state_set TARGET_NUM "$T"
lab_state_set PKG "$PKG"
