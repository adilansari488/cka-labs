#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-09
NEW_TAG=${IMG_NGINX##*:}
BAD_IMG="${IMG_NGINX%:*}:9.9.9-cka"

ensure_ns "$NS"
# Idempotent: start from a fresh revision history
kubectl -n "$NS" delete deploy web --ignore-not-found --cascade=foreground --timeout=60s >/dev/null 2>&1

kubectl -n "$NS" create deployment web --image="$IMG_NGINX_OLD" --replicas=4 >/dev/null \
  || die "could not create deployment web"
kubectl -n "$NS" annotate deploy web kubernetes.io/change-cause="initial release ${IMG_NGINX_OLD##*:}" >/dev/null \
  || die "could not annotate deployment web"

info "Waiting for web to roll out..."
kubectl -n "$NS" rollout status deploy/web --timeout=180s >/dev/null 2>&1 \
  || warn "web is not fully available yet (image pull?) - give it a minute before you start"

lab_state_set CONTAINER "$(kget '{.spec.template.spec.containers[0].name}' -n "$NS" deploy web)"
lab_state_set OLD_IMG "$IMG_NGINX_OLD"
lab_state_set NEW_IMG "$IMG_NGINX"
lab_state_set NEW_CAUSE "upgrade to $NEW_TAG"
lab_state_set BAD_IMG "$BAD_IMG"
lab_state_set BAD_CAUSE "upgrade to 9.9.9-cka"
