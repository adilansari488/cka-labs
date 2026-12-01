The cluster currently runs Kubernetes **{{CURRENT}}**. Upgrade the control plane node
**{{CP}}** (access: `{{CP_ACCESS}}`) to exactly **{{TARGET}}**.

1. Upgrade `kubeadm` on {{CP}} to {{TARGET}} and use it to upgrade the control plane components
   (kube-apiserver, kube-controller-manager, kube-scheduler, etcd if needed, kube-proxy, CoreDNS).
2. Drain {{CP}} before upgrading kubelet, then upgrade `kubelet` and `kubectl` on {{CP}} to
   {{TARGET}} and restart the kubelet.
3. Make {{CP}} schedulable again when you are done.
4. Pin the packages again so that a routine `apt upgrade` cannot move them (apt: `apt-mark hold`).

Do NOT upgrade the worker nodes. The node's package manager is `{{PKG}}`.

Note: an upgrade cannot be undone - `./cka reset 04` does not downgrade the cluster.
