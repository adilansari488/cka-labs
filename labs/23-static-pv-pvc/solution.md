```bash
cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: PersistentVolume
metadata:
  name: cka-23-pv
spec:
  capacity:
    storage: 1Gi
  accessModes: ["ReadWriteOnce"]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath:
    path: /mnt/cka-23
    type: DirectoryOrCreate
  nodeAffinity:
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values: ["{{NODE_HOST}}"]
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: cka-23
spec:
  storageClassName: manual      # must match the PV; "" or omitted would pick the default SC!
  volumeName: cka-23-pv         # pre-bind explicitly to this PV
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: writer
  namespace: cka-23
spec:
  containers:
  - name: writer
    image: {{BUSYBOX}}
    command: ["sh", "-c", "echo 'hello from cka-23' > /data/message.txt && sleep 3600"]
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: data
---
apiVersion: v1
kind: Pod
metadata:
  name: reader
  namespace: cka-23
spec:
  containers:
  - name: reader
    image: {{BUSYBOX}}
    command: ["sleep", "3600"]
    volumeMounts:
    - name: data
      mountPath: /input
      readOnly: true
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: data
      readOnly: true
YAML

kubectl get pv cka-23-pv; kubectl -n cka-23 get pvc data   # both Bound
kubectl -n cka-23 get pods -o wide                          # both on {{NODE}}
kubectl -n cka-23 exec reader -- cat /input/message.txt
```

Key lessons:
- A PVC binds to a PV when storageClassName, access modes and size (PV >= request) match;
  `volumeName` pre-binds to one specific PV. The PVC still shows the PV's full capacity (1Gi).
- The PV's `nodeAffinity` steers every pod using it to `{{NODE}}` - no nodeSelector needed.
- ReadWriteOnce = one *node*, so several pods on the same node may share it
  (use `ReadWriteOncePod` to restrict to a single pod).
- Docs: https://kubernetes.io/docs/tasks/configure-pod-container/configure-persistent-volume-storage/
  and https://kubernetes.io/docs/concepts/storage/persistent-volumes/#node-affinity
