```yaml
# kubectl apply -f - <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: db
  namespace: cka-22
spec:
  clusterIP: None            # headless: DNS returns the pod IPs, no virtual IP
  selector:
    app: db
  ports:
  - port: 80
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: db
  namespace: cka-22
spec:
  serviceName: db            # must name the headless Service
  replicas: 3
  podManagementPolicy: Parallel
  selector:
    matchLabels:
      app: db
  template:
    metadata:
      labels:
        app: db
    spec:
      containers:
      - name: db
        image: {{IMAGE}}
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: db-read
  namespace: cka-22
spec:
  selector:
    app: db
  ports:
  - port: 80
# YAML
```
```bash
kubectl -n cka-22 rollout status sts/db
echo db-1.db.cka-22.svc.{{CLUSTER_DOMAIN}} > {{WORK}}/pod1-fqdn.txt

kubectl -n cka-22 run t --rm -it --image=busybox:1.36 --restart=Never -- sh -c \
  'nslookup db.cka-22.svc.{{CLUSTER_DOMAIN}}; nslookup db-1.db.cka-22.svc.{{CLUSTER_DOMAIN}}; nslookup db-read.cka-22.svc.{{CLUSTER_DOMAIN}}'
```

Key lessons:
- Pod DNS name: `<pod>.<serviceName>.<namespace>.svc.<cluster-domain>`. Ordinals start at 0,
  so the second pod is `db-1`.
- The headless Service name resolves to **all** ready pod IPs (one A record per pod). A ClusterIP
  Service resolves to a single virtual IP.
- `podManagementPolicy` (`OrderedReady` by default) only affects scaling. Rolling updates are
  still one pod at a time. The field can't be changed after creation.
- No `volumeClaimTemplates` means no PVCs. Use them when each replica needs its own storage.

Docs: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/ ·
https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/
