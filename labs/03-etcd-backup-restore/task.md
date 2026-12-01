**WARNING - this lab restarts etcd and the control plane on {{CP}}.** Restoring the snapshot rolls
the WHOLE cluster back to the moment the lab was started (anything created since then is lost).
Do not run it on a cluster you care about, and do not work on other labs at the same time.

Control plane node: **{{CP}}** - access: `{{CP_ACCESS}}` (work as root on that node).
`etcdctl` and `etcdutl` ({{ETCD_VERSION}}) are available in `/usr/local/bin`.
etcd listens on `https://127.0.0.1:2379`.

1. **Backup first:** take a snapshot of the running etcd and save it to
   `/opt/cka-03/etcd-backup.db`. Use the CA certificate, client/server certificate and key that
   the etcd static pod itself uses (look them up in its manifest).
2. A known-good snapshot is stored at `/opt/cka-03/provided-snapshot.db`.
   Restore it into the **new** data directory `/var/lib/etcd-restore` and reconfigure the etcd
   static pod so that etcd runs from that directory. Do not delete or modify the existing data in
   the original etcd data directory.
3. When you are done the API server must be healthy again, the ConfigMap `keep-me` must exist in
   namespace `cka-03`, and the ConfigMap `delete-me` (created after the snapshot) must be gone.

Tip: the Kubernetes docs recommend stopping kube-apiserver while etcd is being restored and
starting it again afterwards.
