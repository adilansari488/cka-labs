Pods in namespace `cka-21` (for example the Deployment `client`) can no longer resolve Service names
such as `web`. Other namespaces are affected too.

1. Find and fix the root cause so that cluster DNS works again.
   Do **not** delete or recreate the CoreDNS Deployment or the `kube-dns` Service.
2. Customize CoreDNS: the name **`legacy.cka.internal`** must resolve to **`10.10.10.10`** from any pod.
   Use the `hosts` plugin in the existing Corefile (ConfigMap `kube-system/coredns`) and make sure
   all other names still resolve as before. Make CoreDNS pick up the change.
3. Write the ClusterIP of the cluster DNS Service to `{{WORK}}/dns-ip.txt` and the fully qualified
   domain name of the Service `web` in `cka-21` to `{{WORK}}/fqdn.txt`.

Tip: `kubectl -n cka-21 exec deploy/client -- nslookup web` is a quick test.
