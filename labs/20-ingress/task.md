Namespace `cka-20` has two Services, **app1** and **app2** (both port 80). A certificate and key for
`apps.cka.local` are in `{{WORK}}/apps.crt` and `{{WORK}}/apps.key`.

1. Create a TLS Secret **app-tls** in `cka-20` from these two files.
2. Create an Ingress **apps** in `cka-20`:
   - ingressClassName: `{{INGRESSCLASS}}`{{ICNOTE}}
   - annotation `nginx.ingress.kubernetes.io/rewrite-target: /`
   - TLS for host `apps.cka.local` using the Secret `app-tls`
   - host `apps.cka.local`:
     - `/app1`, pathType **Prefix** → `app1:80`
     - `/app2`, pathType **Exact**  → `app2:80`
   - default backend: `app1:80`
