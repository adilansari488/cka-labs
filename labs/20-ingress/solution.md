```bash
kubectl -n cka-20 create secret tls app-tls --cert={{WORK}}/apps.crt --key={{WORK}}/apps.key

# imperative (then add the default backend and check the pathTypes)
kubectl -n cka-20 create ingress apps --class={{INGRESSCLASS}} \
  --annotation=nginx.ingress.kubernetes.io/rewrite-target=/ \
  --rule="apps.cka.local/app1*=app1:80,tls=app-tls" \
  --rule="apps.cka.local/app2=app2:80" \
  --default-backend=app1:80
#   path ending in *  -> pathType Prefix, without * -> Exact
```
Or declaratively:
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: apps
  namespace: cka-20
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: {{INGRESSCLASS}}
  defaultBackend:
    service:
      name: app1
      port:
        number: 80
  tls:
  - hosts: [apps.cka.local]
    secretName: app-tls
  rules:
  - host: apps.cka.local
    http:
      paths:
      - path: /app1
        pathType: Prefix
        backend:
          service: {name: app1, port: {number: 80}}
      - path: /app2
        pathType: Exact
        backend:
          service: {name: app2, port: {number: 80}}
```
```bash
kubectl -n cka-20 describe ingress apps
# with ingress-nginx:  curl -k --resolve apps.cka.local:443:<controller-ip> https://apps.cka.local/app1
```

Key lessons:
- `Prefix` matches whole path elements: `/app1` matches `/app1` and `/app1/x` but not `/app10`.
  `Exact` matches only `/app2`.
- `ImplementationSpecific` means the controller decides, so avoid it in the exam unless asked.
- `rewrite-target` is an ingress-nginx annotation, and other controllers ignore it.
  Gateway API replaces annotations like this with the portable `URLRewrite` filter.
- `kubectl create ingress --rule="host/path*=svc:port,tls=secret"` saves a lot of YAML typing.

Docs: https://kubernetes.io/docs/concepts/services-networking/ingress/
