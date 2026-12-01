#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

# SCs flagged default via the GA or the legacy beta annotation
default_scs() {
  kubectl get sc -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}{" "}{.metadata.annotations.storageclass\.beta\.kubernetes\.io/is-default-class}{"\n"}{end}' 2>/dev/null |
    awk '{for (i = 2; i <= NF; i++) if ($i == "true") { print $1; break }}'
}

# Leftover from an interrupted run must not be mistaken for the cluster default
kubectl delete sc cka-24-fast --ignore-not-found >/dev/null 2>&1

DEFAULTS=$(default_scs | xargs)
[[ -n "$DEFAULTS" ]] || die "No default StorageClass found - run: cluster/addons.sh local-path"
DEFAULT_SC=${DEFAULTS%% *}
PROVISIONER=$(kget '{.provisioner}' sc "$DEFAULT_SC")
[[ -n "$PROVISIONER" ]] || die "Could not read the provisioner of StorageClass $DEFAULT_SC"

ensure_ns cka-24 || die "could not create namespace cka-24"
lab_state_set DEFAULT_SC "$DEFAULT_SC"
lab_state_set ORIG_DEFAULTS "$DEFAULTS"
lab_state_set PROVISIONER "$PROVISIONER"
