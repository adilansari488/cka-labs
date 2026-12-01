#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
for n in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  kubectl label nodes "$n" cka28-disk- >/dev/null 2>&1
  kubectl taint nodes "$n" cka-28- >/dev/null 2>&1
done
exit 0
