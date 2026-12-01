In namespace `cka-12` the Deployment `wordpress` (3 replicas; init container `init-wp`, container
`wordpress`) has no Pods at all. Find out why (hint: ReplicaSet events, ResourceQuota `compute-quota`).

1. Create a LimitRange **defaults** in `cka-12` for type `Container`:
   - default (limit):   cpu `200m`, memory `256Mi`
   - defaultRequest:    cpu `100m`, memory `128Mi`
   - max:               cpu `800m`, memory `1Gi`
2. Scale `wordpress` down to **0** replicas, then set explicit resources on BOTH `init-wp` and
   `wordpress` (identical values in both containers):
   - requests: split the quota's `requests.cpu` / `requests.memory` evenly across 3 Pods, leaving a
     little headroom: cpu between **250m and 333m**, memory between **256Mi and 341Mi**
   - limits: cpu **600m**, memory **600Mi**
3. Scale `wordpress` back to **3**. All 3 replicas must be available within the quota.

Do not delete/recreate the Deployment and do not modify the ResourceQuota.
