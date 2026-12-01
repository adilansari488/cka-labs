```bash
kubectl -n cka-31 get pods                         # Pending, no events from scheduler
kubectl -n cka-31 describe pod <pod>               # no "Scheduled" event at all -> scheduler problem
kubectl -n kube-system get pods | grep scheduler   # CrashLoopBackOff / RunContainerError / missing

# On the control plane ({{CP_ACCESS}})
crictl ps -a | grep scheduler
crictl logs <container-id>                          # or: journalctl -u kubelet | grep scheduler
cat /var/log/pods/kube-system_kube-scheduler-*/kube-scheduler/*.log

vi /etc/kubernetes/manifests/kube-scheduler.yaml
#   - kube-schedular                                  ->  - kube-scheduler
#   --kubeconfig=/etc/kubernetes/scheduler.config     ->  --kubeconfig=/etc/kubernetes/scheduler.conf
# (compare with the other control-plane manifests / `ls /etc/kubernetes/*.conf`)

# kubelet picks up the change automatically (static pod). Watch it come back:
watch crictl ps
kubectl -n kube-system get pods -l component=kube-scheduler
kubectl -n cka-31 get pods -o wide                   # now Running
```

Key lesson: a Pending pod with **no events at all** almost always means the scheduler isn't running.
Never keep backup copies of manifests inside `/etc/kubernetes/manifests/`.
