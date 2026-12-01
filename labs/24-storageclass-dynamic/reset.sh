#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

fast_pvs() {
  kubectl get pv -o jsonpath='{range .items[?(@.spec.storageClassName=="cka-24-fast")]}{.metadata.name}{"\n"}{end}' 2>/dev/null
}
default_scs() {
  kubectl get sc -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.metadata.annotations.storageclass\.kubernetes\.io/is-default-class}{" "}{.metadata.annotations.storageclass\.beta\.kubernetes\.io/is-default-class}{"\n"}{end}' 2>/dev/null |
    awk '{for (i = 2; i <= NF; i++) if ($i == "true") { print $1; break }}'
}

# Switch Retain -> Delete first so the provisioner also removes the backing volume
# (otherwise every run would leak a disk/EBS volume), then release it.
for pv in $(fast_pvs); do
  kubectl patch pv "$pv" -p '{"spec":{"persistentVolumeReclaimPolicy":"Delete"}}' >/dev/null 2>&1
done
kubectl -n cka-24 delete pod --all --now --ignore-not-found >/dev/null 2>&1
kubectl -n cka-24 delete pvc --all --ignore-not-found --timeout=60s >/dev/null 2>&1
wait_until 60 '[[ -z "$(fast_pvs)" ]]' || true
for pv in $(fast_pvs); do kubectl delete pv "$pv" --ignore-not-found --wait=false >/dev/null 2>&1; done
kubectl delete sc cka-24-fast --ignore-not-found >/dev/null 2>&1

# Restore the default flag on whatever was default before the lab
for sc in $(lab_state_get ORIG_DEFAULTS 2>/dev/null); do
  kubectl annotate sc "$sc" storageclass.kubernetes.io/is-default-class=true --overwrite >/dev/null 2>&1 ||
    warn "could not restore default annotation on StorageClass $sc"
done
[[ -n "$(default_scs)" ]] || warn "No default StorageClass left - set one with: kubectl annotate sc <name> storageclass.kubernetes.io/is-default-class=true"
exit 0
