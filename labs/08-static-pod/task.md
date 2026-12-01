Create a **static Pod** on node **{{NODE}}** (access: `{{NODE_ACCESS}}`).

1. Find the directory the kubelet on {{NODE}} watches for static Pod manifests. Do not assume the
   default - look it up in the kubelet's configuration.
2. Place a manifest there for a Pod with:
   - name `static-web`, namespace `cka-08`, label `tier=static`
   - one container named `web`, image `{{IMAGE}}`, containerPort `80`
   - resource request `cpu: 50m`
3. Verify from `kubectl` that the mirror Pod `static-web-{{NODE}}` is Running in `cka-08`.

Do not create the Pod through the API server (`kubectl apply/run`) - the kubelet must run it.
