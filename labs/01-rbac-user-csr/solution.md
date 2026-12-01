```bash
cd {{WORK}}

# 1. CSR object
cat <<YAML | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: jane
spec:
  request: $(base64 -w0 < jane.csr)
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400
  usages:
  - client auth
YAML

# 2. Approve + extract the cert
kubectl certificate approve jane
kubectl get csr jane -o jsonpath='{.status.certificate}' | base64 -d > jane.crt

# 3 + 4. RBAC
kubectl -n cka-01 create role pod-reader --verb=get,list,watch --resource=pods
kubectl -n cka-01 patch role pod-reader --type=json \
  -p='[{"op":"add","path":"/rules/-","value":{"apiGroups":[""],"resources":["pods/log"],"verbs":["get"]}}]'
#   (or write the Role YAML with two rules)
kubectl -n cka-01 create rolebinding jane-pod-reader --role=pod-reader --user=jane

# Verify
kubectl auth can-i list pods -n cka-01 --as jane      # yes
kubectl auth can-i delete pods -n cka-01 --as jane    # no

# 5. kubeconfig
CLUSTER=$(kubectl config view --minify -o jsonpath='{.clusters[0].name}')
kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > ca.crt
SERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')

KC=jane.kubeconfig
kubectl --kubeconfig $KC config set-cluster $CLUSTER --server=$SERVER --certificate-authority=ca.crt --embed-certs
kubectl --kubeconfig $KC config set-credentials jane --client-key=jane.key --client-certificate=jane.crt --embed-certs
kubectl --kubeconfig $KC config set-context jane@cka --cluster=$CLUSTER --user=jane --namespace=cka-01
kubectl --kubeconfig $KC config use-context jane@cka
kubectl --kubeconfig $KC get pods
```

Notes:
- `kubectl create role` only accepts one rule set; multiple resources with *different* verbs need YAML or a patch.
- Docs: https://kubernetes.io/docs/reference/access-authn-authz/certificate-signing-requests/#normal-user
