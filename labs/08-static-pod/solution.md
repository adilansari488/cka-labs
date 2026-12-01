```bash
# On {{NODE}} ({{NODE_ACCESS}}), as root
ps -ef | grep [k]ubelet                         # find --config=... (usually /var/lib/kubelet/config.yaml)
grep staticPodPath /var/lib/kubelet/config.yaml # staticPodPath: /etc/kubernetes/manifests
#   (or: systemctl cat kubelet  ->  drop-in files show the --config flag)

# Generate the manifest on a machine with kubectl (or write it by hand on the node)
kubectl run static-web -n cka-08 --image={{IMAGE}} --port=80 -l tier=static \
  --dry-run=client -o yaml > static-web.yaml
#   then rename the container to "web" and add the cpu request:
cat > /etc/kubernetes/manifests/static-web.yaml <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: static-web
  namespace: cka-08
  labels:
    tier: static
spec:
  containers:
  - name: web
    image: {{IMAGE}}
    ports:
    - containerPort: 80
    resources:
      requests:
        cpu: 50m
YAML

# kubelet picks the file up within a few seconds
crictl ps --name web
kubectl -n cka-08 get pod static-web-{{NODE}} -o wide
kubectl -n cka-08 get pod static-web-{{NODE}} -o jsonpath='{.metadata.annotations}'; echo
```

Key lessons:
- Static pods are managed by the kubelet from files in `staticPodPath`; the API server only shows a
  read-only **mirror pod** named `<pod>-<node>` (annotation `kubernetes.io/config.mirror`).
- `kubectl delete pod static-web-{{NODE}}` does not stop it - the kubelet recreates the mirror pod.
  Remove (or move) the manifest file instead.
- The namespace must exist, otherwise the pod runs but no mirror pod appears.

Docs: https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/
