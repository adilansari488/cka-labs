#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access

node_ready() { kget '{.status.conditions[?(@.type=="Ready")].status}' node "$1"; }

NODE=$(first_worker)
[[ -n "$NODE" ]] || die "No node found"
[[ "$(node_ready "$NODE")" == True ]] || die "Node $NODE is not Ready before the lab starts - fix that first"
node_exec "$NODE" true >/dev/null 2>&1 || die "Cannot reach node $NODE ($(node_access_hint "$NODE"))"

lab_state_set NODE "$NODE"
lab_state_set NODE_ACCESS "$(node_access_hint "$NODE")"
lab_state_set NODE_UID "$(kget '{.metadata.uid}' node "$NODE")"
ensure_ns cka-30 || die "could not create namespace cka-30"

# Fault 1: clientCAFile -> a file that doesn't exist (kubelet exits at start-up)
# Fault 2: kubelet stopped and disabled
# The original value is read from the (first) backup, never assumed.
BREAK=$(cat <<'EOS'
set -e
C=/var/lib/kubelet/config.yaml
B=/root/.cka-30-config.yaml.bak
test -f "$C"
[ -f "$B" ] || cp -p "$C" "$B"
ORIG=$(awk '/clientCAFile:/ {print $2; exit}' "$B" | tr -d "\"'")
if [ -z "$ORIG" ] || [ ! -f "$ORIG" ]; then echo "clientCAFile not found in $B" >&2; exit 1; fi
BROKEN="$(dirname "$ORIG")/kubelet-ca.crt"
[ ! -e "$BROKEN" ] || BROKEN="$(dirname "$ORIG")/kubelet-client-ca.pem"
sed -i "s#\(clientCAFile:\).*#\1 $BROKEN#" "$C"
systemctl disable kubelet >/dev/null 2>&1
systemctl stop kubelet
echo "ORIG=$ORIG"
echo "BROKEN=$BROKEN"
echo "SHA=$(sha256sum "$ORIG" | cut -d' ' -f1)"
EOS
)
OUT=$(node_exec "$NODE" "$BREAK") || die "could not break kubelet on $NODE"
lab_state_set ORIG_CA "$(sed -n 's/^ORIG=//p' <<<"$OUT")"
lab_state_set BROKEN_CA "$(sed -n 's/^BROKEN=//p' <<<"$OUT")"
lab_state_set CA_SHA "$(sed -n 's/^SHA=//p' <<<"$OUT")"

info "Waiting for $NODE to become NotReady (can take ~1 min)..."
wait_until 120 '[[ "$(node_ready "$NODE")" != True ]]' || warn "$NODE still reports Ready - give it a minute"
