#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
# Remove the lab's node label + taint from every node (ignore "not found" errors)
for n in $(kubectl get nodes -o jsonpath='{.items[*].metadata.name}' 2>/dev/null); do
  kubectl label node "$n" disktype- >/dev/null 2>&1
  kubectl taint node "$n" dedicated- >/dev/null 2>&1
done
exit 0
