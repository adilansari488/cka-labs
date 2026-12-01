```bash
cd {{WORK}}

# 1. top pod by CPU
kubectl top pod -n cka-32 --sort-by=cpu
kubectl top pod -n cka-32 --sort-by=cpu --no-headers | head -1 | awk '{print $1}' > top-pod.txt

# 2. one container of a multi-container pod
kubectl -n cka-32 logs multi -c audit > audit.log
#    (kubectl logs multi --all-containers would mix in nginx output)

# 3. previous container instance + exit code
kubectl -n cka-32 get pod crasher                       # CrashLoopBackOff, RESTARTS > 0
kubectl -n cka-32 logs crasher --previous > crash.log    # (-p)
kubectl -n cka-32 get pod crasher \
  -o jsonpath='{.status.containerStatuses[0].lastState.terminated.exitCode}' > exit-code.txt
#    (also visible in: kubectl describe pod crasher -> Last State: Terminated, Exit Code: 3)

# 4. events sorted
kubectl -n cka-32 get events --sort-by=.metadata.creationTimestamp > events.txt
#    (kubectl events -n cka-32 is sorted by time too)
```

Key lessons:
- `kubectl top pod|node [--sort-by=cpu|memory] [--containers]` reads metrics-server data (not real-time:
  ~15-60 s window). The busiest pod here is the one with the highest CPU **limit** (300m).
- `kubectl logs <pod> -c <container>`; `-p/--previous` shows the last terminated instance -
  essential for CrashLoopBackOff, where the current container may not have logged anything yet.
- Events are kept only ~1 h by default; `--sort-by` takes a JSONPath.
- Docs: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_top/kubectl_top_pod/
  and https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/#examine-pod-logs
