```bash
# On {{CP}} ({{CP_ACCESS}}), as root.  Package versions in pkgs.k8s.io look like {{TARGET_NUM}}-1.1
# (find them with: apt-cache madison kubeadm   |   dnf list --showduplicates kubeadm --disableexcludes=kubernetes)

# 1. kubeadm first
##  apt
apt-mark unhold kubeadm
apt-get update && apt-get install -y kubeadm='{{TARGET_NUM}}-*'
apt-mark hold kubeadm
##  dnf / yum
dnf install -y kubeadm-'{{TARGET_NUM}}-*' --disableexcludes=kubernetes

kubeadm version -o short                      # {{TARGET}}
kubeadm upgrade plan                          # shows what will change
kubeadm upgrade apply {{TARGET}}              # answer y; upgrades static pods, kube-proxy, CoreDNS, certs

# 2. Drain, then kubelet + kubectl
export KUBECONFIG=/etc/kubernetes/admin.conf  # if root has no kubeconfig (or run kubectl from your workstation)
kubectl drain {{CP}} --ignore-daemonsets --delete-emptydir-data
##  apt
apt-mark unhold kubelet kubectl
apt-get install -y kubelet='{{TARGET_NUM}}-*' kubectl='{{TARGET_NUM}}-*'
apt-mark hold kubelet kubectl
##  dnf / yum
dnf install -y kubelet-'{{TARGET_NUM}}-*' kubectl-'{{TARGET_NUM}}-*' --disableexcludes=kubernetes

systemctl daemon-reload
systemctl restart kubelet

# 3. Back in service
kubectl uncordon {{CP}}
kubectl get nodes                              # {{CP}} Ready, VERSION {{TARGET}}
kubectl -n kube-system get pods -l tier=control-plane
```

Worker nodes (not required here, but asked in the exam) - one at a time:
```bash
# on the worker:   upgrade kubeadm package (as above), then
kubeadm upgrade node                           # updates the local kubelet config
# from a machine with kubectl:
kubectl drain <worker> --ignore-daemonsets --delete-emptydir-data
# on the worker:   upgrade kubelet + kubectl packages, systemctl daemon-reload && systemctl restart kubelet
kubectl uncordon <worker>
```

Key lessons:
- Order: **kubeadm -> `kubeadm upgrade apply` -> drain -> kubelet/kubectl -> restart kubelet -> uncordon**.
  Additional control plane nodes use `kubeadm upgrade node` instead of `apply`.
- Only one minor version at a time (1.32 -> 1.33); pkgs.k8s.io has **one repo per minor**, so
  a minor upgrade first needs the repo URL changed (`/etc/apt/sources.list.d/kubernetes.list`
  or `/etc/yum.repos.d/kubernetes.repo`).
- Packages are held (apt) / excluded (dnf) so they are never upgraded by accident.

Docs: https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/
and https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/change-package-repository/
