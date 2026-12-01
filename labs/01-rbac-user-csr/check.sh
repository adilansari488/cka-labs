#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

check_eq "CSR 'jane' uses signer kube-apiserver-client" \
  "$(kget '{.spec.signerName}' csr jane)" "kubernetes.io/kube-apiserver-client"
check_contains "CSR 'jane' is Approved" "$(kget '{.status.conditions[*].type}' csr jane)" "Approved"
check "CSR 'jane' has an issued certificate" '[[ -n "$(kget "{.status.certificate}" csr jane)" ]]'
check "jane.crt exists and has CN=jane" \
  'openssl x509 -in "$LAB_WORK/jane.crt" -noout -subject | grep -Eq "CN ?= ?jane"'
check "Role pod-reader exists in cka-01" exists -n cka-01 role pod-reader
check "RoleBinding jane-pod-reader -> Role pod-reader" \
  '[[ "$(kget "{.roleRef.kind}/{.roleRef.name}" -n cka-01 rolebinding jane-pod-reader)" == "Role/pod-reader" ]]'
check_eq "jane can list pods in cka-01"   "$(kubectl auth can-i list pods -n cka-01 --as jane)" "yes"
check_eq "jane can watch pods in cka-01"  "$(kubectl auth can-i watch pods -n cka-01 --as jane)" "yes"
check_eq "jane can get pods/log in cka-01" "$(kubectl auth can-i get pods --subresource=log -n cka-01 --as jane)" "yes"
check_eq "jane cannot delete pods in cka-01" "$(kubectl auth can-i delete pods -n cka-01 --as jane)" "no"
check_eq "jane cannot list pods in default"  "$(kubectl auth can-i list pods -n default --as jane)" "no"

KC="$LAB_WORK/jane.kubeconfig"
check_eq "kubeconfig current-context is jane@cka" \
  "$(kubectl --kubeconfig "$KC" config current-context 2>/dev/null)" "jane@cka"
check_eq "context jane@cka default namespace is cka-01" \
  "$(kubectl --kubeconfig "$KC" config view -o jsonpath='{.contexts[?(@.name=="jane@cka")].context.namespace}' 2>/dev/null)" "cka-01"
if [[ "$CKA_ENV" != managed ]]; then
  check "kubeconfig works: 'kubectl get pods' as jane" 'kubectl --kubeconfig "$KC" get pods -n cka-01'
else
  echo "  ${DIM}(managed cluster: skipping live client-cert login test)${NC}"
fi

summary
