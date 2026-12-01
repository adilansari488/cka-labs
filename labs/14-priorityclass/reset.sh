#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
kubectl delete priorityclass cka-14-low cka-14-medium cka-14-high --ignore-not-found >/dev/null 2>&1
exit 0
