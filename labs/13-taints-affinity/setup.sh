#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

N1=$(first_worker); N2=$(second_worker)
[[ -n "$N1" && -n "$N2" && "$N1" != "$N2" ]] || \
  skip "This lab needs at least two schedulable (worker) nodes - found: ${N1:-none}"

bash "$LAB_DIR/reset.sh"      # idempotent: no stale label/taint from an earlier run
ensure_ns cka-13

lab_state_set NODE1 "$N1"
lab_state_set NODE2 "$N2"
lab_state_set IMG_DB "$IMG_HTTPD"
lab_state_set IMG_CACHE "$IMG_NGINX"
lab_state_set IMG "$IMG_BUSYBOX"
