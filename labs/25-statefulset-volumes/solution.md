```bash
cat <<'YAML' | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: web
  namespace: cka-25
spec:
  clusterIP: None
  selector:
    app: web
  ports:
  - port: 80
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: web
  namespace: cka-25
spec:
  serviceName: web
  replicas: 3
  selector:
    matchLabels:
      app: web
  persistentVolumeClaimRetentionPolicy:
    whenScaled: Retain
    whenDeleted: Delete
  template:
    metadata:
      labels:
        app: web
    spec:
      initContainers:
      - name: init-index
        image: {{BUSYBOX}}
        command: ["sh", "-c", "hostname > /work/index.html"]
        volumeMounts:
        - name: data
          mountPath: /work
      containers:
      - name: nginx
        image: {{NGINX}}
        ports:
        - containerPort: 80
        volumeMounts:
        - name: data
          mountPath: /usr/share/nginx/html
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 1Gi
YAML

kubectl -n cka-25 rollout status sts web     # pods start in order web-0, web-1, web-2
kubectl -n cka-25 get pvc                    # data-web-0..2 Bound
kubectl -n cka-25 exec web-1 -- cat /usr/share/nginx/html/index.html

kubectl -n cka-25 scale sts web --replicas=2
kubectl -n cka-25 get pvc                    # data-web-2 still there (Bound, no pod)
kubectl -n cka-25 run t --rm -it --image={{BUSYBOX}} --restart=Never -- wget -qO- http://web-1.web
```

Key lessons:
- Each replica gets its own PVC named `<template>-<sts>-<ordinal>` (`data-web-0`, ...). Scaling back up
  re-attaches the same PVC to the same ordinal - that's the "stable storage" guarantee.
- `persistentVolumeClaimRetentionPolicy` (beta & on by default since 1.27, **GA in 1.32**):
  `whenScaled` / `whenDeleted` = `Retain` (default) or `Delete`. With `whenDeleted: Delete` the
  controller adds an ownerReference from each PVC to the StatefulSet.
- A headless Service gives each pod a DNS name `<pod>.<service>` (`web-1.web.cka-25.svc.cluster.local`).
- Docs: https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/#persistentvolumeclaim-retention
