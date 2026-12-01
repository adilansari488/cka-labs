```bash
export NS=cka-13

kubectl label node {{NODE1}} disktype=ssd
kubectl taint node {{NODE1}} dedicated=db:NoSchedule
kubectl get nodes -L disktype
kubectl describe node {{NODE1}} | grep -i taints

# Generate skeletons, then add affinity/tolerations
kubectl -n $NS create deployment db --image={{IMG_DB}} --replicas=2 --dry-run=client -o yaml > db.yaml
kubectl -n $NS create deployment cache --image={{IMG_CACHE}} --replicas=2 --dry-run=client -o yaml > cache.yaml
```

db.yaml - Pod template spec:
```yaml
    spec:
      tolerations:
      - key: dedicated
        operator: Equal
        value: db
        effect: NoSchedule
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
            - matchExpressions:
              - key: disktype
                operator: In
                values: ["ssd"]
      containers: ...
```

cache.yaml - Pod template spec:
```yaml
    spec:
      tolerations:
      - key: dedicated
        operator: Equal
        value: db
        effect: NoSchedule
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchLabels: {app: cache}
            topologyKey: kubernetes.io/hostname
        podAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 100
            podAffinityTerm:
              labelSelector:
                matchLabels: {app: db}
              topologyKey: kubernetes.io/hostname
      containers: ...
```

```bash
kubectl apply -f db.yaml -f cache.yaml
kubectl -n $NS run nosched --image={{IMG}} -- sleep 3600
kubectl -n $NS get pods -o wide
```

Key lessons:
- A toleration only *allows* a node; it does not attract Pods. Pinning needs toleration + affinity together.
- `NoSchedule` does not evict Pods already running on the node (`NoExecute` does).
- Without the toleration on `cache`, on a cluster with only two usable nodes the second cache replica
  stays Pending: anti-affinity forbids sharing a node and the taint forbids the other one.

Docs: https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/ ,
https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
