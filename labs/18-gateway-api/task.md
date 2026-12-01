Namespace `cka-18` has two Deployments with Services, **web** (port 80) and **api** (port 80),
and a TLS Secret **web-tls** for `web.cka.local`. The Gateway API CRDs are installed. Use the
GatewayClass **{{GWCLASS}}**{{GWNOTE}}.

1. Create a Gateway **web-gw** in `cka-18` (gatewayClassName `{{GWCLASS}}`) with two listeners:
   - `http`: protocol HTTP, port 80
   - `https`: protocol HTTPS, port 443, hostname `web.cka.local`, TLS mode **Terminate**
     using the Secret `web-tls`
2. Create an HTTPRoute **web-route** attached to `web-gw` for the hostname `web.cka.local`:
   - path prefix `/api` → Service `api` port 80
   - path prefix `/`    → Service `web` port 80
3. Create an HTTPRoute **canary** attached to `web-gw` for the hostname `web.cka.local` with a single
   rule: requests that carry the header `x-canary: true` (exact match) are split
   **80 %** to `web:80` and **20 %** to `api:80`.

All resources must be in namespace `cka-18`.
