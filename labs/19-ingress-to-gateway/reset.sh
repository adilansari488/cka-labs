#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
# Placeholder GatewayClass (only exists if setup had to create it)
kubectl delete gatewayclass cka-19-gc --ignore-not-found >/dev/null 2>&1
exit 0
