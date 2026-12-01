#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
kubectl delete csr jane --ignore-not-found >/dev/null 2>&1
