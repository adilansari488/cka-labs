#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_node_access
NS=cka-08
NODE=$(lab_state_get NODE); NODE=${NODE:-$(first_worker)}
[[ -n "$NODE" ]] || die "cannot determine the lab node - run: ./cka start 08"
IMAGE=$(lab_state_get IMAGE); IMAGE=${IMAGE:-$IMG_NGINX}
POD="static-web-$NODE"
SNIP=$(<"$LAB_DIR/node-snippet.sh")

files=$(node_exec "$NODE" "$SNIP
lab_manifests" 2>/dev/null)
check "a manifest for static-web (namespace cka-08) is in the kubelet's staticPodPath on $NODE" '[[ -n "$files" ]]'

check "mirror pod $POD exists in cka-08" exists -n $NS pod "$POD"
check_eq "$POD is a mirror pod (kubernetes.io/config.mirror annotation)" \
  "$([[ -n "$(kget '{.metadata.annotations.kubernetes\.io/config\.mirror}' -n $NS pod "$POD")" ]] && echo present || echo missing)" "present"
check_eq "$POD comes from a file (kubernetes.io/config.source)" \
  "$(kget '{.metadata.annotations.kubernetes\.io/config\.source}' -n $NS pod "$POD")" "file"
check_eq "$POD runs on $NODE" "$(kget '{.spec.nodeName}' -n $NS pod "$POD")" "$NODE"
check "$POD is Running and Ready" kubectl -n $NS wait --for=condition=Ready pod "$POD" --timeout=30s
check_eq "label tier=static" "$(kget '{.metadata.labels.tier}' -n $NS pod "$POD")" "static"
check_eq "container web uses image $IMAGE" \
  "$(kget '{.spec.containers[?(@.name=="web")].image}' -n $NS pod "$POD")" "$IMAGE"
check_eq "container web exposes containerPort 80" \
  "$(kget '{.spec.containers[?(@.name=="web")].ports[*].containerPort}' -n $NS pod "$POD")" "80"
check_eq "container web requests cpu 50m" \
  "$(kget '{.spec.containers[?(@.name=="web")].resources.requests.cpu}' -n $NS pod "$POD")" "50m"

summary
