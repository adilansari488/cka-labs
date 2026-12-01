#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
has_node_access || exit 0
NODE=$(lab_state_get NODE 2>/dev/null); NODE=${NODE:-$(first_worker)}
[[ -n "$NODE" ]] || exit 0

RESTORE=$(cat <<'EOS'
B=/root/.cka-30-config.yaml.bak
changed=0
if [ -f "$B" ]; then cp -p "$B" /var/lib/kubelet/config.yaml && rm -f "$B" && changed=1; fi
systemctl is-enabled -q kubelet || systemctl enable kubelet
if [ "$changed" = 1 ] || ! systemctl is-active -q kubelet; then systemctl restart kubelet; fi
EOS
)
node_exec "$NODE" "$RESTORE" >/dev/null 2>&1 || warn "could not restore kubelet on $NODE"
wait_until 120 '[[ "$(kget "{.status.conditions[?(@.type==\"Ready\")].status}" node "$NODE")" == True ]]' ||
  warn "node $NODE is not Ready yet - check: systemctl status kubelet"
exit 0
