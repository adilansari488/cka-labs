The team is moving from Ingress to Gateway API. Namespace `cka-19` has an Ingress **shop**
(host `shop.cka.local`, TLS Secret `shop-tls`, `/cart` → `cart:80`, `/` → `web:80`, and the
annotation `nginx.ingress.kubernetes.io/ssl-redirect: "true"`). A copy of its manifest is in
`{{WORK}}/shop-ingress.yaml`. Use the GatewayClass **{{GWCLASS}}**{{GWNOTE}}.

1. Create a Gateway **shop-gw** in `cka-19` with two listeners, both for hostname `shop.cka.local`:
   - `http`: HTTP, port 80
   - `https`: HTTPS, port 443, TLS mode Terminate with the Secret `shop-tls`
2. Create an HTTPRoute **shop-route** attached **only to the `https` listener** of `shop-gw`,
   hostname `shop.cka.local`, with the same routing as the Ingress (path prefixes `/cart` → `cart:80`,
   `/` → `web:80`).
3. Create an HTTPRoute **shop-redirect** attached **only to the `http` listener**, hostname
   `shop.cka.local`, that redirects every request to `https` with status code **301**
   (this replaces the ssl-redirect annotation).
4. When the Gateway resources are in place, delete the Ingress `shop`. Keep the Services and the Secret.
