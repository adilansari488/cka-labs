```yaml
# kubectl apply -f - <<'YAML'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: shop-gw
  namespace: cka-19
spec:
  gatewayClassName: {{GWCLASS}}
  listeners:
  - name: http
    protocol: HTTP
    port: 80
    hostname: shop.cka.local
  - name: https
    protocol: HTTPS
    port: 443
    hostname: shop.cka.local
    tls:
      mode: Terminate
      certificateRefs:
      - name: shop-tls
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop-route
  namespace: cka-19
spec:
  parentRefs:
  - name: shop-gw
    sectionName: https          # attach to one listener only
  hostnames: ["shop.cka.local"]
  rules:
  - matches:
    - path: {type: PathPrefix, value: /cart}
    backendRefs:
    - {name: cart, port: 80}
  - matches:
    - path: {type: PathPrefix, value: /}
    backendRefs:
    - {name: web, port: 80}
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: shop-redirect
  namespace: cka-19
spec:
  parentRefs:
  - name: shop-gw
    sectionName: http
  hostnames: ["shop.cka.local"]
  rules:
  - filters:
    - type: RequestRedirect
      requestRedirect:
        scheme: https
        statusCode: 301          # default is 302
# YAML
```
```bash
kubectl -n cka-19 get gateway,httproute
kubectl -n cka-19 delete ingress shop
```

Mapping Ingress → Gateway API:

| Ingress | Gateway API |
|---|---|
| `ingressClassName` | `Gateway.spec.gatewayClassName` (the Gateway is a separate object) |
| `spec.tls[]` | HTTPS listener `tls.certificateRefs` (TLS terminates at the Gateway) |
| `rules[].host` | `HTTPRoute.spec.hostnames` (+ optional listener `hostname`) |
| `pathType: Prefix` / `Exact` | `path.type: PathPrefix` / `Exact` |
| `backend.service.port.number` | `backendRefs[].port` |
| controller-specific annotations (ssl-redirect, rewrite...) | portable `filters` (RequestRedirect, URLRewrite, header modifiers...) |

Tip: the `ingress2gateway` tool (kubernetes-sigs) converts Ingress manifests automatically.
Expect to fix the names and `sectionName`s afterwards.

Key lesson: if `shop-route` were also attached to the `http` listener, a plain HTTP request for
`/cart` would match its longer prefix and skip the redirect. Use `sectionName` to bind a route
to one listener.

Docs: https://gateway-api.sigs.k8s.io/guides/migrating-from-ingress/ ·
https://gateway-api.sigs.k8s.io/guides/http-redirect-rewrite/
