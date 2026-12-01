Namespace `cka-16` contains a Deployment **shop** (2 replicas, nginx; the container port 80 is
named `http`) and a standalone Pod **legacy** (httpd). No Services exist yet.

1. Create a **ClusterIP** Service **shop** that selects the `shop` pods:
   port `8080`, targetPort = the container port **by name** (`http`, not `80`).
2. Create a **NodePort** Service **shop-np** for the same pods: port `80`, targetPort `http`,
   nodePort **{{NODEPORT}}**.
3. Use `kubectl expose` to expose the Pod `legacy` as Service **legacy-svc** on port `8000`
   (forwarding to container port `80`).
4. Write the endpoint IP addresses of Service `shop` (one per line) to `{{WORK}}/endpoints.txt`.

All Services must actually route traffic (they are tested from inside the cluster).
