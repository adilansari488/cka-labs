#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
# Nothing to undo: a kubeadm upgrade cannot be rolled back (no supported downgrade path).
# The runner clears the lab state; the next `./cka start 04` picks a new target version.
exit 0
