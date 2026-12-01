Data for an application must stay on node **{{NODE}}**. No dynamic provisioning is wanted.

1. Create a PersistentVolume **cka-23-pv**:
   - capacity `1Gi`, access mode `ReadWriteOnce`, storageClassName `manual`
   - reclaim policy `Retain`
   - `hostPath` `/mnt/cka-23` with type `DirectoryOrCreate`
   - a *required* node affinity so it can only be used on node `{{NODE}}`
     (label `kubernetes.io/hostname={{NODE_HOST}}`)
2. In namespace `cka-23` create a PersistentVolumeClaim **data** requesting `500Mi`
   (`ReadWriteOnce`) that binds to `cka-23-pv` - and to no other volume.
3. Create a pod **writer** (image `{{BUSYBOX}}`) that mounts PVC `data` at `/data` and runs:
   `sh -c "echo 'hello from cka-23' > /data/message.txt && sleep 3600"`
4. Create a second pod **reader** (image `{{BUSYBOX}}`) that mounts the same PVC
   **read-only** at `/input` and runs `sleep 3600`.
   `kubectl exec reader -- cat /input/message.txt` must print the message.

Do not schedule the pods with `nodeName` - let the volume decide where they run.
