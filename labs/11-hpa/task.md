Namespace `cka-11` contains the Deployment `php` (container `php`) without any resource settings.

1. Set resources on container `php`: requests **cpu: 100m**, limits **cpu: 200m**.
2. Create a HorizontalPodAutoscaler **php** (API `autoscaling/v2`) for Deployment `php`:
   - minReplicas **2**, maxReplicas **6**
   - target average CPU utilization **60%**
   - `behavior.scaleDown.stabilizationWindowSeconds: 120`
   - `behavior.scaleUp` with one policy: `type: Pods`, `value: 2`, `periodSeconds: 60`
3. The Deployment must end up with at least 2 available replicas.

If metrics-server is installed (`kubectl top nodes` works), the HPA must also be able to compute
metrics (condition `ScalingActive=True`).
