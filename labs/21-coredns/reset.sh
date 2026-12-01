#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
KS=kube-system
B_SEL="$CKA_STATE_DIR/lab-21-kube-dns-selector.json"
B_CORE="$CKA_STATE_DIR/lab-21-Corefile"
B_SVC_YAML="$CKA_STATE_DIR/lab-21-kube-dns-svc.yaml"
B_CM_YAML="$CKA_STATE_DIR/lab-21-coredns-cm.yaml"

[[ -s "$B_SEL" || -s "$B_CORE" ]] || exit 0   # lab never set up (or already restored)
rc=0

if [[ -s "$B_SEL" ]]; then
  if kubectl -n "$KS" patch svc kube-dns --type=json \
       -p "[{\"op\":\"replace\",\"path\":\"/spec/selector\",\"value\":$(<"$B_SEL")}]" >/dev/null; then
    rm -f "$B_SEL"
  else
    warn "could not restore the kube-dns selector (backup kept: $B_SEL)"; rc=1
  fi
fi

if [[ -s "$B_CORE" ]]; then
  # build {"Corefile": "..."} with proper JSON escaping by letting kubectl render it
  data=$(kubectl create configmap coredns --from-file=Corefile="$B_CORE" --dry-run=client -o jsonpath='{.data}')
  if [[ "$(kget '{.data.Corefile}' -n "$KS" cm coredns)" == "$(<"$B_CORE")" ]]; then
    rm -f "$B_CORE"
  elif [[ -n "$data" ]] && kubectl -n "$KS" patch cm coredns --type=merge -p "{\"data\":$data}" >/dev/null; then
    rm -f "$B_CORE"
    kubectl -n "$KS" rollout restart deploy/coredns >/dev/null 2>&1
    kubectl -n "$KS" rollout status deploy/coredns --timeout=120s >/dev/null 2>&1 || warn "coredns not fully rolled out yet"
  else
    warn "could not restore the coredns Corefile (backup kept: $B_CORE)"; rc=1
  fi
fi

(( rc == 0 )) && rm -f "$B_SVC_YAML" "$B_CM_YAML"
exit $rc
