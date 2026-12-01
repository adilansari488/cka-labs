#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

DEFAULT_SC=$(kubectl get sc -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}{" "}{.metadata.annotations.storageclass\.beta\.kubernetes\.io/is-default-class}{"\n"}{end}' 2>/dev/null |
  awk '{for (i = 2; i <= NF; i++) if ($i == "true") { print $1; exit }}')
[[ -n "$DEFAULT_SC" ]] || die "No default StorageClass found - run: cluster/addons.sh local-path"

ensure_ns cka-25 || die "could not create namespace cka-25"
lab_state_set DEFAULT_SC "$DEFAULT_SC"
lab_state_set NGINX "$IMG_NGINX"
lab_state_set BUSYBOX "$IMG_BUSYBOX"
