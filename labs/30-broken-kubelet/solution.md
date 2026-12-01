```bash
kubectl get nodes                               # {{NODE}} NotReady
kubectl describe node {{NODE}} | grep -A8 Conditions   # "Kubelet stopped posting node status"

# on the node: {{NODE_ACCESS}}
systemctl status kubelet                        # inactive (dead), disabled
systemctl enable --now kubelet
systemctl status kubelet                        # activating (auto-restart) -> keeps crashing
journalctl -u kubelet -n 30 --no-pager
#   ... unable to load client CA file {{BROKEN_CA}}: open ...: no such file or directory

grep -n clientCAFile /var/lib/kubelet/config.yaml
ls $(dirname {{ORIG_CA}})                      # the cluster CA is {{ORIG_CA}}
sed -i 's#clientCAFile: .*#clientCAFile: {{ORIG_CA}}#' /var/lib/kubelet/config.yaml
systemctl restart kubelet
systemctl is-enabled kubelet; systemctl is-active kubelet   # enabled / active

kubectl get nodes -w                             # {{NODE}} Ready after a few seconds
```

Key lessons:
- `NotReady` + "Kubelet stopped posting node status" -> go to the node and look at the kubelet:
  `systemctl status kubelet`, `journalctl -u kubelet`.
- kubelet reads `/var/lib/kubelet/config.yaml` (KubeletConfiguration) and the flags in
  `/var/lib/kubelet/kubeadm-flags.env` / the systemd drop-in `10-kubeadm.conf`.
- `systemctl start` fixes it now, `systemctl enable` makes it survive a reboot - you need both.
- Docs: https://kubernetes.io/docs/tasks/debug/debug-cluster/#example-debugging-a-down-unreachable-node
  and https://kubernetes.io/docs/reference/config-api/kubelet-config.v1beta1/
