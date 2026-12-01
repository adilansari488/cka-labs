```bash
export NS=cka-11

# 1. Resources (Utilization targets are a percentage of the *request*)
kubectl -n $NS set resources deploy php -c php --requests=cpu=100m --limits=cpu=200m

# 2. HPA - kubectl autoscale cannot set behavior, so write YAML
#    (quick start: kubectl -n $NS autoscale deploy php --min=2 --max=6 --cpu-percent=60
#     then kubectl edit hpa php and add .spec.behavior; newer kubectl also has --cpu=60%)
cat <<'YAML' | kubectl apply -f -
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: php
  namespace: cka-11
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: php
  minReplicas: 2
  maxReplicas: 6
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 60
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 120
    scaleUp:
      policies:
      - type: Pods
        value: 2
        periodSeconds: 60
YAML

kubectl -n $NS get hpa php            # TARGETS shows cpu: <x>%/60%  (<unknown> without metrics-server)
kubectl -n $NS describe hpa php       # conditions AbleToScale / ScalingActive / ScalingLimited
kubectl -n $NS get deploy php         # scaled to minReplicas=2 within ~15s

# Optional load test (needs metrics-server: cluster/addons.sh metrics-server)
kubectl -n $NS run load --image=busybox:1.36 --restart=Never -- \
  sh -c 'while true; do wget -q -O- http://php >/dev/null; done'
kubectl -n $NS get hpa php -w
kubectl -n $NS delete pod load
```

Key lessons:
- `kubectl autoscale` only sets min/max/cpu target; behavior, memory or multiple metrics need YAML.
- Without CPU requests the HPA reports `FailedGetResourceMetric` / "missing request for cpu".
- The HPA enforces `minReplicas` even when metrics are unavailable.

Docs: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/#configurable-scaling-behavior
