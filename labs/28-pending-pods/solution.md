```bash
kubectl -n cka-28 get pods -o wide
kubectl -n cka-28 describe pod <name> | tail     # the scheduler's FailedScheduling event tells you why
kubectl -n cka-28 get events --field-selector reason=FailedScheduling
```

### analytics - "Insufficient cpu"
```bash
kubectl describe nodes | grep -A6 Allocatable          # no node has 500 CPUs
kubectl -n cka-28 get pod analytics -o yaml > analytics.yaml
#   resources.requests.cpu: "500" -> 100m
kubectl replace --force -f analytics.yaml             # resources of a pod can't simply be edited
```

### fast-io - "didn't match Pod's node affinity/selector"
```bash
kubectl -n cka-28 get pod fast-io -o jsonpath='{.spec.nodeSelector}'   # cka28-disk=ssd
kubectl label node {{NODE}} cka28-disk=ssd
```
(The scheduler retries on its own - no need to recreate the pod.)

### reserved - "had untolerated taint {cka-28: reserved}"
```bash
kubectl describe node {{NODE2}} | grep Taints
kubectl -n cka-28 edit pod reserved      # adding tolerations is one of the few allowed in-place pod edits
```
```yaml
spec:
  tolerations:
  - key: cka-28
    operator: Equal
    value: reserved
    effect: NoSchedule
```

### cache - 'persistentvolumeclaim "cache-pvc" not found'
```bash
cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: cache-pvc
  namespace: cka-28
spec:
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 1Gi
YAML
kubectl -n cka-28 get pods -o wide -w
```

Key lessons:
- Always start with `kubectl describe pod` - the `FailedScheduling` event lists the reason per node
  (`0/3 nodes are available: 1 Insufficient cpu, 2 node(s) had untolerated taint ...`).
- Taints repel, tolerations allow; node affinity/selector *attract*. To pin a pod onto a tainted
  node you need both.
- Docs: https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/
  and https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
