```bash
cd {{WORK}}/policies
cat netpol-*.yaml
```
How to tell the candidates apart:
- **Too permissive**: `namespaceSelector` and `podSelector` are two **separate** list items under
  `from:` (two dashes). They are OR'ed, so the policy allows every pod in `cka-17-frontend` *plus*
  every `app=frontend` pod in `cka-17-backend`, on **all** ports.
- **Broken**: the selectors are combined correctly, but `namespaceSelector` uses the label
  `name: cka-17-frontend`, which no namespace has. It matches nothing and blocks frontend as well.
  Check with `kubectl get ns --show-labels`: only `kubernetes.io/metadata.name` is set automatically.
- **Correct**: one `from` item that has both selectors (AND) plus `ports: TCP 80`. Here that's
  **{{CORRECT_FILE}}**.

```bash
kubectl apply -f {{WORK}}/policies/{{CORRECT_FILE}}

# 2. default deny ingress in the backend
kubectl apply -f - <<YAML
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: cka-17-backend
spec:
  podSelector: {}
  policyTypes: [Ingress]
YAML

# 3. default deny egress in the frontend + DNS + api exceptions
kubectl apply -f - <<YAML
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-egress
  namespace: cka-17-frontend
spec:
  podSelector: {}
  policyTypes: [Egress]
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - {protocol: UDP, port: 53}
    - {protocol: TCP, port: 53}
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: cka-17-backend
      podSelector:
        matchLabels:
          app: api
    ports:
    - {protocol: TCP, port: 80}
YAML

# verify
kubectl -n cka-17-frontend exec frontend -- wget -qO- -T 3 http://api.cka-17-backend   # works
kubectl -n cka-17-other exec tester -- wget -qO- -T 3 http://api.cka-17-backend        # times out
```

Key lessons:
- Items in a `from`/`to` list are OR'ed. Selectors inside one item are AND'ed. Watch the dashes.
- Egress policies apply to the pod IP **after** Service DNAT, so the api rule targets the
  pods, not the Service. Without the DNS exception, name resolution breaks first.
- NetworkPolicy needs a CNI that enforces it (kindnet on kind ≥ 0.24, Calico, Cilium, VPC CNI
  with network policy enabled...). Otherwise policies are accepted and silently ignored.

Docs: https://kubernetes.io/docs/concepts/services-networking/network-policies/
