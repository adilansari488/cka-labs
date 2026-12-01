```bash
export NS=cka-12

kubectl -n $NS get deploy,rs,pods
kubectl -n $NS describe rs -l app=wordpress | grep -A2 FailedCreate
#   ... forbidden: failed quota: compute-quota: must specify limits.cpu for: init-wp,wordpress; ...
kubectl -n $NS describe quota compute-quota

# 1. LimitRange
cat <<'YAML' | kubectl apply -f -
apiVersion: v1
kind: LimitRange
metadata:
  name: defaults
  namespace: cka-12
spec:
  limits:
  - type: Container
    default:
      cpu: 200m
      memory: 256Mi
    defaultRequest:
      cpu: 100m
      memory: 128Mi
    max:
      cpu: 800m
      memory: 1Gi
YAML

# 2. Quota 1 CPU / 1Gi over 3 Pods -> ~333m / ~341Mi each; leave headroom -> 300m / 320Mi
kubectl -n $NS scale deploy wordpress --replicas=0
kubectl -n $NS edit deploy wordpress
#   add under BOTH initContainers[init-wp] and containers[wordpress]:
#     resources:
#       requests: {cpu: 300m, memory: 320Mi}
#       limits:   {cpu: 600m, memory: 600Mi}
# (recent kubectl versions also update init containers with:
#   kubectl -n $NS set resources deploy wordpress --requests=cpu=300m,memory=320Mi --limits=cpu=600m,memory=600Mi
#  - verify the initContainers section afterwards)

# 3. Scale back
kubectl -n $NS scale deploy wordpress --replicas=3
kubectl -n $NS rollout status deploy wordpress
kubectl -n $NS describe quota compute-quota        # Used <= Hard
```

Key lessons:
- A quota on requests/limits makes every Pod *must* declare them - a LimitRange can inject defaults.
- Effective Pod request = max(largest init container, sum of app containers) - that is what the quota counts.
- Scaling to 0 before changing resources avoids a stuck rolling update: during a surge the old and new
  Pods together may exceed the quota, and with `maxUnavailable: 0` the rollout can never progress.
- Quotas are checked at admission time only; existing Pods are not evicted when a quota changes.

Docs: https://kubernetes.io/docs/concepts/policy/resource-quotas/ ,
https://kubernetes.io/docs/concepts/policy/limit-range/
