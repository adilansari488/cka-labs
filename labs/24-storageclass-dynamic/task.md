The cluster's current default StorageClass is **{{DEFAULT_SC}}** (provisioner `{{PROVISIONER}}`).

1. Create a StorageClass **cka-24-fast**:
   - provisioner `{{PROVISIONER}}` (copy any `parameters` of `{{DEFAULT_SC}}` if it has some)
   - reclaimPolicy `Retain`
   - volumeBindingMode `WaitForFirstConsumer`
   - volume expansion allowed
2. Make `cka-24-fast` the cluster's default StorageClass. It must be the **only** default.
3. In namespace `cka-24` create a PVC **fast-pvc** (`ReadWriteOnce`, `1Gi`)
   **without** setting `storageClassName` - it must get `cka-24-fast` from the default.
4. Create a pod **app** (image `nginx`) that mounts `fast-pvc` at `/usr/share/nginx/html`.
   The PVC must become `Bound` and its PV must have reclaim policy `Retain`.
