```yaml
# kubectl apply -f - <<'YAML'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gw
  namespace: cka-18
spec:
  gatewayClassName: {{GWCLASS}}
  listeners:
  - name: http
    protocol: HTTP
    port: 80
  - name: https
    protocol: HTTPS
    port: 443
    hostname: web.cka.local
    tls:
      mode: Terminate
      certificateRefs:
      - kind: Secret
        name: web-tls
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-route
  namespace: cka-18
spec:
  parentRefs:
  - name: web-gw
  hostnames: ["web.cka.local"]
  rules:
  - matches:
    - path: {type: PathPrefix, value: /api}
    backendRefs:
    - name: api
      port: 80
  - matches:
    - path: {type: PathPrefix, value: /}
    backendRefs:
    - name: web
      port: 80
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: canary
  namespace: cka-18
spec:
  parentRefs:
  - name: web-gw
  hostnames: ["web.cka.local"]
  rules:
  - matches:
    - headers:
      - type: Exact
        name: x-canary
        value: "true"          # quote it, otherwise YAML makes it a boolean and the API rejects it
    backendRefs:
    - name: web
      port: 80
      weight: 80
    - name: api
      port: 80
      weight: 20
# YAML
```

```bash
kubectl -n cka-18 get gateway,httproute
kubectl -n cka-18 describe gateway web-gw          # listener conditions, attachedRoutes
kubectl -n cka-18 get httproute web-route -o yaml   # status.parents[].conditions (Accepted, ResolvedRefs)
# With a real controller (e.g. Envoy Gateway) and an address:
#   curl -H 'Host: web.cka.local' http://<gateway-address>/api/
```

Key lessons:
- With no `sectionName` in `parentRefs` the route attaches to every listener whose hostname matches.
- `weight` is relative, so 80/20 is the same split as 4/1. A backendRef without a weight gets weight 1.
- If several rules match, the longest path prefix wins over header matches. `/api` still goes to
  `api` even when the canary header is set.
- A Gateway that stays `Accepted: Unknown (Pending)` means no controller implements its GatewayClass.

Docs: https://gateway-api.sigs.k8s.io/guides/http-routing/ ·
https://gateway-api.sigs.k8s.io/guides/traffic-splitting/ · https://gateway-api.sigs.k8s.io/guides/tls/
