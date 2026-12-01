```bash
# 1. ServiceAccount
kubectl -n cka-02 create serviceaccount deploy-bot

# 2. ClusterRole - two rules with different verbs => YAML (kubectl create only takes one verb set)
cat <<YAML | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: cka-02-deploy-manager
rules:
- apiGroups: ["apps"]
  resources: ["deployments"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list"]
YAML
#   tip: generate the first rule with
#   kubectl create clusterrole cka-02-deploy-manager --verb=get,list,watch,create,update,patch,delete \
#     --resource=deployments.apps --dry-run=client -o yaml > cr.yaml   and add the pods rule by hand

# 3. RoleBinding (namespaced!) that references a ClusterRole
kubectl -n cka-02 create rolebinding deploy-bot-binding \
  --clusterrole=cka-02-deploy-manager --serviceaccount=cka-02:deploy-bot

# 4. Deployment running as the SA
kubectl -n cka-02 create deployment bot --image={{IMAGE}} -- sleep 3600
kubectl -n cka-02 set serviceaccount deployment bot deploy-bot
#   (or add spec.template.spec.serviceAccountName: deploy-bot in YAML)

# 5. No automatic token for the default SA
kubectl -n cka-02 patch serviceaccount default -p '{"automountServiceAccountToken": false}'

# 6. Verify + save the answer
kubectl auth can-i create deployments -n cka-02 --as=system:serviceaccount:cka-02:deploy-bot   # yes
kubectl auth can-i list deployments  -n default --as=system:serviceaccount:cka-02:deploy-bot   # no
kubectl auth can-i list secrets -n cka-02 --as=system:serviceaccount:cka-02:deploy-bot \
  > {{WORK}}/secrets-access.txt                                                               # no
kubectl auth can-i --list -n cka-02 --as=system:serviceaccount:cka-02:deploy-bot             # overview
```

Key lessons:
- A **RoleBinding** may reference a **ClusterRole**: the permissions then apply only in the
  RoleBinding's namespace. This lets you define a role once and grant it per namespace.
- ServiceAccount user names have the form `system:serviceaccount:<namespace>:<name>`.
- `kubectl auth can-i` prints `no` (and exits 1) when denied - redirect stdout, not the exit code.
- `automountServiceAccountToken: false` can be set on the ServiceAccount or on the Pod spec
  (the Pod setting wins).

Docs: https://kubernetes.io/docs/reference/access-authn-authz/rbac/#rolebinding-and-clusterrolebinding
and https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/
