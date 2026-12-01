A new developer **jane** (group `dev-team`) needs read-only access to Pods in namespace `cka-01`.
A private key and a certificate signing request have already been generated:

    {{WORK}}/jane.key
    {{WORK}}/jane.csr

1. Create a Kubernetes `CertificateSigningRequest` named **jane** from `jane.csr`
   - signer: `kubernetes.io/kube-apiserver-client`
   - usage: `client auth`, expiration: 1 day (86400 s)
2. Approve the CSR and save the issued certificate to `{{WORK}}/jane.crt`.
3. In namespace `cka-01` create a Role **pod-reader** that allows `get`, `list`, `watch` on `pods`
   and `get` on `pods/log`.
4. Create a RoleBinding **jane-pod-reader** that binds `pod-reader` to the user `jane`.
5. Create a kubeconfig file `{{WORK}}/jane.kubeconfig` with a user `jane` (embedded key + cert),
   the current cluster, and a context **jane@cka** (default namespace `cka-01`) set as current-context.

jane must NOT be able to delete pods or read pods in other namespaces.
