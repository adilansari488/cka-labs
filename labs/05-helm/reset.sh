#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
command -v helm >/dev/null 2>&1 || exit 0
for r in web preview; do
  helm status "$r" -n cka-05 >/dev/null 2>&1 && helm uninstall "$r" -n cka-05 >/dev/null 2>&1
done
exit 0
