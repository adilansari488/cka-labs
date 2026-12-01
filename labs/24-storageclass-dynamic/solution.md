```bash
kubectl get sc                                   # "(default)" marks the default class
kubectl get sc {{DEFAULT_SC}} -o yaml            # provisioner / parameters to copy

cat <<YAML | kubectl apply -f -
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: cka-24-fast
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: {{PROVISIONER}}
reclaimPolicy: Retain
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
YAML

# remove the default flag from the old default(s)
kubectl annotate sc {{DEFAULT_SC}} storageclass.kubernetes.io/is-default-class=false --overwrite
kubectl get sc                                   # only cka-24-fast shows (default)

cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: fast-pvc
  namespace: cka-24
spec:
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: cka-24
spec:
  containers:
  - name: app
    image: nginx
    volumeMounts:
    - name: html
      mountPath: /usr/share/nginx/html
  volumes:
  - name: html
    persistentVolumeClaim:
      claimName: fast-pvc
YAML

kubectl -n cka-24 get pvc fast-pvc       # Pending until the pod is scheduled (WaitForFirstConsumer), then Bound
kubectl get pv                           # RECLAIM POLICY = Retain
```

Key lessons:
- The default class is chosen by the annotation `storageclass.kubernetes.io/is-default-class: "true"`.
  With several defaults, the newest one is used - keep exactly one.
- The DefaultStorageClass admission plugin fills `storageClassName` only when the field is **omitted**;
  `storageClassName: ""` explicitly means "no class" (static binding only).
- `reclaimPolicy` of the SC is copied into each provisioned PV; with `Retain` the PV (and disk)
  survive PVC deletion and must be cleaned up manually.
- Docs: https://kubernetes.io/docs/tasks/administer-cluster/change-default-storage-class/
  and https://kubernetes.io/docs/concepts/storage/storage-classes/
