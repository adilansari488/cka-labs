```bash
kubectl get pv                                # cka-26-pv Available, cka-26-old Released
kubectl -n cka-26 get pvc                     # logs / reuse Pending
kubectl -n cka-26 describe pvc logs           # storageclass "fast" not found ...
kubectl -n cka-26 describe pod logger         # unbound immediate PersistentVolumeClaims
kubectl get pv cka-26-pv -o yaml; kubectl -n cka-26 get pvc logs -o yaml
#   PV : 2Gi  ReadWriteOnce  storageClassName slow
#   PVC: 5Gi  ReadWriteMany  storageClassName fast     -> 3 mismatches
```

### 1. PVC logs - recreate it (storageClassName and accessModes are immutable, size can't shrink)
```bash
# logger is not scheduled yet, so it does not block deleting the PVC (pvc-protection only
# waits for pods that are already on a node). If it hangs in Terminating, delete the pod too
# and recreate it later with: kubectl replace --force -f logger.yaml
kubectl -n cka-26 get pod logger -o yaml > logger.yaml       # safety copy
kubectl -n cka-26 delete pvc logs

cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: logs
  namespace: cka-26
spec:
  storageClassName: slow
  volumeName: cka-26-pv          # optional, pins the binding
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 2Gi               # anything <= 2Gi
YAML
kubectl -n cka-26 get pod logger -o wide     # the Pending pod is retried and starts on its own
```

### 2. PVC reuse - the PV is Released, not Available
```bash
kubectl get pv cka-26-old -o jsonpath='{.spec.claimRef}'     # still points to cka-26/old-data (deleted)
kubectl patch pv cka-26-old --type=json -p='[{"op":"remove","path":"/spec/claimRef"}]'
#   (or kubectl edit pv cka-26-old and delete the claimRef block)
kubectl get pv cka-26-old          # Available -> Bound to cka-26/reuse within a few seconds
```

Key lessons:
- Binding needs matching storageClassName, access modes and PV capacity >= request.
- A `Retain` PV whose claim was deleted becomes **Released** and is never re-bound automatically;
  removing `spec.claimRef` (after cleaning/accepting the data) makes it Available again.
- Docs: https://kubernetes.io/docs/concepts/storage/persistent-volumes/#retain
  and https://kubernetes.io/docs/concepts/storage/persistent-volumes/#binding
