```bash
kubectl -n cka-29 get svc,endpointslices,pods -o wide --show-labels
kubectl -n cka-29 describe svc web               # Endpoints: <none>
```

### web - three problems
```bash
# 1. selector app=webapp, pods have app=web
kubectl -n cka-29 get svc web -o jsonpath='{.spec.selector}'; echo
kubectl -n cka-29 get pods --show-labels
# 2. pods are 0/1 READY: readiness probe GET /healthz -> 404
kubectl -n cka-29 describe pod -l app=web | grep -i readiness
# 3. targetPort 8080, but nginx listens on 80
kubectl -n cka-29 get deploy web -o jsonpath='{.spec.template.spec.containers[0].ports}'; echo

kubectl -n cka-29 patch svc web -p '{"spec":{"selector":{"app":"web","tier":"frontend"},"ports":[{"name":"http","port":80,"targetPort":80}]}}'
kubectl -n cka-29 patch deploy web --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/readinessProbe/httpGet/path","value":"/"}]'
kubectl -n cka-29 rollout status deploy web
kubectl -n cka-29 get endpointslices -l kubernetes.io/service-name=web
```

### api - named targetPort that doesn't exist
```bash
kubectl -n cka-29 get svc api -o jsonpath='{.spec.ports}'; echo       # targetPort: api-http
kubectl -n cka-29 get deploy api -o jsonpath='{.spec.template.spec.containers[0].ports}'; echo   # name: http
kubectl -n cka-29 patch svc api --type=json -p='[{"op":"replace","path":"/spec/ports/0/targetPort","value":"http"}]'
#   (targetPort: 80 works too)
kubectl -n cka-29 run t --rm -it --image=busybox --restart=Never -- wget -qO- http://api:8080
```

Key lessons:
- Debug path: Service -> selector -> EndpointSlices -> pod Ready? -> targetPort == containerPort.
- Pods that are not Ready are listed as not-ready in EndpointSlices and get no traffic.
- A named `targetPort` must match a `ports[].name` in the pod spec, otherwise the pod gets no endpoint.
- Docs: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
