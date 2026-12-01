```bash
# 1. ClusterIP with a named targetPort (kubectl expose would copy the number, so write YAML
#    or edit afterwards)
kubectl -n cka-16 apply -f - <<YAML
apiVersion: v1
kind: Service
metadata:
  name: shop
spec:
  type: ClusterIP
  selector:
    app: shop
  ports:
  - port: 8080
    targetPort: http
YAML

# 2. NodePort with a fixed nodePort
kubectl -n cka-16 apply -f - <<YAML
apiVersion: v1
kind: Service
metadata:
  name: shop-np
spec:
  type: NodePort
  selector:
    app: shop
  ports:
  - port: 80
    targetPort: http
    nodePort: {{NODEPORT}}
YAML
#   (alternative: kubectl -n cka-16 create service nodeport shop-np --tcp=80:80 --node-port={{NODEPORT}}
#    -> creates selector app=shop-np, so fix the selector with kubectl edit/set selector)

# 3. expose a pod: selector = the pod's labels
kubectl -n cka-16 expose pod legacy --name=legacy-svc --port=8000 --target-port=80

# 4. endpoint IPs
kubectl -n cka-16 get endpointslices -l kubernetes.io/service-name=shop \
  -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]}{"\n"}{end}' > {{WORK}}/endpoints.txt
#   (or: kubectl -n cka-16 get endpoints shop -o jsonpath='{.subsets[*].addresses[*].ip}' | tr ' ' '\n')

# verify
kubectl -n cka-16 get svc,endpointslices
kubectl -n cka-16 run t --rm -it --image=busybox:1.36 --restart=Never -- wget -qO- shop:8080
```

Key lesson: a named `targetPort` follows the container's port name, so the pod port can change
without touching the Service. An empty endpoint list almost always means the selector doesn't
match the pod labels.
`kubectl create service` sets the selector to `app=<service-name>`. `kubectl expose` copies the
selector or labels from the resource you expose.

Docs: https://kubernetes.io/docs/concepts/services-networking/service/
