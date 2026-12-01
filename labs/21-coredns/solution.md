```bash
# 1. Diagnose
kubectl -n cka-21 exec deploy/client -- nslookup web             # ;; connection timed out
kubectl -n cka-21 exec deploy/client -- cat /etc/resolv.conf     # nameserver = kube-dns ClusterIP
kubectl -n kube-system get pods -l k8s-app=kube-dns              # CoreDNS pods are Running...
kubectl -n kube-system get svc kube-dns -o wide                  # ...but SELECTOR is k8s-app=kube-dnz
kubectl -n kube-system get endpointslices -l kubernetes.io/service-name=kube-dns   # no endpoints

# Fix the selector (don't recreate the Service: its ClusterIP is baked into every pod's resolv.conf)
kubectl -n kube-system patch svc kube-dns -p '{"spec":{"selector":{"k8s-app":"kube-dns"}}}'
kubectl -n kube-system get endpointslices -l kubernetes.io/service-name=kube-dns   # CoreDNS pod IPs

# 2. hosts plugin
kubectl -n kube-system edit configmap coredns
```
Add the block inside the existing `.:53 { ... }` server block (for example before `prometheus`):
```
    hosts {
       10.10.10.10 legacy.cka.internal
       fallthrough
    }
```
```bash
kubectl -n kube-system rollout restart deployment coredns   # or wait for the `reload` plugin (~30-60 s)
kubectl -n kube-system rollout status deployment coredns
kubectl -n cka-21 exec deploy/client -- nslookup legacy.cka.internal

# 3. files
kubectl -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}' > {{WORK}}/dns-ip.txt
echo web.cka-21.svc.{{CLUSTER_DOMAIN}} > {{WORK}}/fqdn.txt
```

Key lessons:
- If DNS is broken but the CoreDNS pods are healthy, check the `kube-dns` Service selector and
  endpoints, then any NetworkPolicy, then the CoreDNS logs (`kubectl -n kube-system logs -l k8s-app=kube-dns`).
- Without `fallthrough` the `hosts` plugin answers NXDOMAIN for **every** name it doesn't know,
  so cluster DNS breaks.
- Service FQDN: `<svc>.<namespace>.svc.<cluster-domain>`. The cluster domain is in the kubelet
  config (`clusterDomain`) and on the `kubernetes` line of the Corefile.

Docs: https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/ ·
https://kubernetes.io/docs/tasks/administer-cluster/dns-custom-nameservers/ · https://coredns.io/plugins/hosts/
