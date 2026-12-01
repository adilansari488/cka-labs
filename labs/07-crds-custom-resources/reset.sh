#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
kubectl delete crd widgets.cka07.example.com sprockets.cka07.example.com gizmos.lab-cka07.example.com \
  gadgets.cka07.example.com --ignore-not-found --timeout=90s >/dev/null 2>&1
exit 0
