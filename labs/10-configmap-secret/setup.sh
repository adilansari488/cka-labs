#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

ensure_ns cka-10
mkdir -p "$LAB_WORK" || die "cannot create $LAB_WORK"
cat >"$LAB_WORK/app.properties" <<'PROPS'
log.level=debug
cache.size=256
feature.search=enabled
PROPS

lab_state_set IMG "$IMG_BUSYBOX"
