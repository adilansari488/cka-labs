#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_env kubeadm
CP=$(lab_state_get CP); TARGET=$(lab_state_get TARGET); PKG=$(lab_state_get PKG)
[[ -n "$CP" && -n "$TARGET" ]] || die "Lab state missing - run: ./cka start 04"

# img_tag <jsonpath-to-image> <kubectl get args...>  -> image tag (digest stripped)
img_tag() { local i; i=$(kget "$@"); i=${i%@*}; [[ -n "$i" ]] && echo "${i##*:}"; }
POD_IMG='{.spec.containers[0].image}'
DS_IMG='{.spec.template.spec.containers[0].image}'

for c in kube-apiserver kube-controller-manager kube-scheduler; do
  check_eq "$c image is $TARGET" "$(img_tag "$POD_IMG" -n kube-system pod "$c-$CP")" "$TARGET"
done
check_eq "kubeadm-config ClusterConfiguration kubernetesVersion is $TARGET" \
  "$(kget '{.data.ClusterConfiguration}' -n kube-system configmap kubeadm-config | awk '/^kubernetesVersion:/ {print $2}')" "$TARGET"
if exists -n kube-system daemonset kube-proxy; then
  check_eq "kube-proxy DaemonSet image is $TARGET (kubeadm upgrade apply)" \
    "$(img_tag "$DS_IMG" -n kube-system daemonset kube-proxy)" "$TARGET"
fi

out=$(node_exec "$CP" '
echo "KUBEADM=$(kubeadm version -o short 2>/dev/null)"
echo "KUBECTL=$(kubectl version --client 2>/dev/null | sed -n "s/^Client Version: *//p")"
echo "HOLD=$(apt-mark showhold 2>/dev/null | sort | tr "\n" " ")"' 2>/dev/null)
field() { sed -n "s/^$1=//p" <<<"$out" | head -1; }

check_eq "kubeadm binary on $CP is $TARGET" "$(field KUBEADM)" "$TARGET"
check_eq "kubectl binary on $CP is $TARGET" "$(field KUBECTL)" "$TARGET"
check_eq "kubelet on $CP reports $TARGET" "$(kget '{.status.nodeInfo.kubeletVersion}' node "$CP")" "$TARGET"
check_eq "node $CP is Ready" "$(kget '{.status.conditions[?(@.type=="Ready")].status}' node "$CP")" "True"
sched=$(kget '{.metadata.name}/{.spec.unschedulable}' node "$CP")
case "$sched" in
  "$CP/" | "$CP/false") sched=schedulable ;;
  "$CP/true") sched=cordoned ;;
  *) sched="node not found" ;;
esac
check_eq "node $CP is schedulable (uncordoned)" "$sched" "schedulable"
check "all control-plane pods in kube-system are Ready" \
  kubectl -n kube-system wait --for=condition=Ready pod -l tier=control-plane --timeout=30s
if [[ "$PKG" == apt ]]; then
  check_eq "kubeadm, kubectl and kubelet packages are on hold again" \
    "$(field HOLD | tr ' ' '\n' | grep -xE 'kubeadm|kubectl|kubelet' | sort | xargs)" "kubeadm kubectl kubelet"
fi

summary
