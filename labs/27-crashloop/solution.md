```bash
kubectl -n cka-27 get pods
kubectl -n cka-27 describe pod -l app=api | grep -A5 -E 'State|Events'
kubectl -n cka-27 get events --sort-by=.lastTimestamp
```

### api - three faults, they show up one after the other
```bash
# 1. CreateContainerConfigError: couldn't find key LOG_LEVEL in ConfigMap cka-27/api-config
kubectl -n cka-27 get cm api-config -o yaml          # key is log_level
#    fix either side - ConfigMap (add key LOG_LEVEL) or the reference:
kubectl -n cka-27 edit deploy api                    # configMapKeyRef.key: log_level

# 2. StartError / CrashLoopBackOff: exec: "ngnix": executable file not found in $PATH
#    command: ["ngnix", ...]  -> ["nginx", "-g", "daemon off;"]  (or remove command: entirely)

# 3. Restarts every ~10s: "Liveness probe failed: ... connect: connection refused" (port 8080)
#    livenessProbe.httpGet.port: 8080 -> 80   (or the named port: http)

kubectl -n cka-27 rollout status deploy/api
kubectl -n cka-27 get pods -w                        # RESTARTS stays 0
```

### oom
```bash
kubectl -n cka-27 describe pod oom       # Last State: Terminated  Reason: OOMKilled  Exit Code: 137
kubectl -n cka-27 get pod oom -o yaml > oom.yaml
#   resources.limits.memory: 32Mi -> 128Mi
kubectl replace --force -f oom.yaml      # pod resources are (mostly) immutable -> recreate
#   (1.33+: in-place resize also works:
#    kubectl -n cka-27 patch pod oom --subresource resize -p '{"spec":{"containers":[{"name":"loader","resources":{"limits":{"memory":"128Mi"}}}]}}')
```

Key lessons:
- `CreateContainerConfigError` = a referenced ConfigMap/Secret (key) is missing - see `describe` events.
- `StartError`/`RunContainerError` = the runtime couldn't start the process (bad command / path).
- Restarts with a running app are often a liveness probe on the wrong port/path - check probe events.
- `OOMKilled` (exit 137) = the container exceeded its memory **limit**; raise it or fix the app.
- Docs: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
  and https://kubernetes.io/docs/tasks/configure-pod-container/assign-memory-resource/
