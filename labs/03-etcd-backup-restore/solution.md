```bash
# On the control plane ({{CP_ACCESS}}), as root

# 1. Find the TLS files etcd uses and take the backup
grep -E -- '--(trusted-ca-file|cert-file|key-file|listen-client-urls|data-dir)=' /etc/kubernetes/manifests/etcd.yaml
#   (kubeadm defaults: /etc/kubernetes/pki/etcd/ca.crt, server.crt, server.key)

etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  snapshot save /opt/cka-03/etcd-backup.db
etcdutl snapshot status /opt/cka-03/etcd-backup.db -w table     # verify it

# 2. Stop the API server (static pod) while etcd is restored
mv /etc/kubernetes/manifests/kube-apiserver.yaml /root/kube-apiserver.yaml

#    Restore into a NEW directory (it must not exist yet)
etcdutl snapshot restore /opt/cka-03/provided-snapshot.db --data-dir /var/lib/etcd-restore
#    (etcd <= 3.5 also accepts: etcdctl snapshot restore ... --data-dir ... ;
#     removed from etcdctl in 3.6 - use etcdutl)

#    Point the etcd-data hostPath volume at the restored directory
vi /etc/kubernetes/manifests/etcd.yaml
#   volumes:
#   - hostPath:
#       path: /var/lib/etcd-restore      # <- was /var/lib/etcd
#       type: DirectoryOrCreate
#     name: etcd-data
#   (Changing only the hostPath is enough: inside the container the data is still at /var/lib/etcd,
#    so --data-dir and the volumeMount can stay. Alternatively change all three consistently.)

#    kubelet notices the change and recreates etcd - wait for it
watch crictl ps --name etcd          # new container, STATE Running

# 3. Start the API server again and verify
mv /root/kube-apiserver.yaml /etc/kubernetes/manifests/
kubectl get --raw=/readyz            # ok (may take ~1 min)
kubectl -n cka-03 get configmaps     # keep-me present, delete-me gone
#    If something still looks stale, restart kube-controller-manager / kube-scheduler / kubelet as well.
```

Key lessons:
- Backup = `etcdctl snapshot save` (needs `--endpoints`, `--cacert`, `--cert`, `--key`);
  restore = `etcdutl snapshot restore --data-dir <new dir>`, then make the etcd static pod use it.
- The restore does not touch the running etcd - nothing changes until the manifest points at the
  new directory. Keep the old data dir until the restore is verified.
- Restoring rewinds etcd's revision; components that cache state (the API server watch cache,
  controllers) should be restarted. Newer etcdutl versions offer
  `--bump-revision <n> --mark-compacted` to make watchers resync cleanly.
- Never keep manifest backups inside `/etc/kubernetes/manifests/` - kubelet would run them.

Docs: https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#backing-up-an-etcd-cluster
and https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#restoring-an-etcd-cluster
