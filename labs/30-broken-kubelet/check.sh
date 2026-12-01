#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access
NODE=$(lab_state_get NODE); NODE=${NODE:-$(first_worker)}

node_ready() { kget '{.status.conditions[?(@.type=="Ready")].status}' node "$1"; }
CA_SCRIPT=$(cat <<'EOS'
f=$(awk '/clientCAFile:/ {print $2; exit}' /var/lib/kubelet/config.yaml | tr -d "\"'")
[ -n "$f" ] && [ -f "$f" ] && sha256sum "$f" | cut -d' ' -f1
EOS
)

wait_until 30 '[[ "$(node_ready "$NODE")" == True ]]'

check_eq "node $NODE is Ready" "$(node_ready "$NODE")" "True"
check_eq "node $NODE was not deleted / re-joined" "$(kget '{.metadata.uid}' node "$NODE")" "$(lab_state_get NODE_UID)"
check_eq "kubelet is active on $NODE" "$(node_exec "$NODE" 'systemctl is-active kubelet' 2>/dev/null)" "active"
check_eq "kubelet is enabled on $NODE (starts after reboot)" \
  "$(node_exec "$NODE" 'systemctl is-enabled kubelet' 2>/dev/null)" "enabled"
check_eq "kubelet clientCAFile points to the cluster CA" \
  "$(node_exec "$NODE" "$CA_SCRIPT" 2>/dev/null)" "$(lab_state_get CA_SHA)"
check_eq "node $NODE is schedulable (not cordoned)" "$(kget '{.spec.unschedulable}' node "$NODE")" ""

# The kubelet must actually run new pods on the node
POD=cka-30-probe-$RANDOM
kubectl -n cka-30 run "$POD" --image="$IMG_BUSYBOX" --restart=Never \
  --overrides="{\"spec\":{\"nodeName\":\"$NODE\"}}" --command -- true >/dev/null 2>&1
wait_until 30 '[[ "$(kget "{.status.phase}" -n cka-30 pod "$POD")" == Succeeded ]]'
check_eq "a new pod runs to completion on $NODE" "$(kget '{.status.phase}' -n cka-30 pod "$POD")" "Succeeded"
kubectl -n cka-30 delete pod "$POD" --now --wait=false >/dev/null 2>&1

summary
