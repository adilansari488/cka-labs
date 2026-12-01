#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
has_node_access || exit 0
NODE=$(lab_state_get NODE 2>/dev/null); NODE=${NODE:-$(first_worker)}
[[ -n "$NODE" ]] || exit 0
SNIP=$(<"$LAB_DIR/node-snippet.sh")
# Only remove manifests that define pod "static-web" in namespace "cka-08"
node_exec "$NODE" "$SNIP
lab_manifests | while read -r f; do rm -f \"\$f\"; done" >/dev/null 2>&1
exit 0
