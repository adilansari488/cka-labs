```bash
kubectl get priorityclass --sort-by=.value
#   find the highest value whose name does not start with system-  (here: cka-14-medium = 500000,
#   unless your cluster has other user-defined classes)
kubectl get pc -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.value}{"\n"}{end}' \
  | grep -v '^system-' | sort -k2 -n | tail -1

kubectl create priorityclass cka-14-high --value=499999 \
  --preemption-policy=PreemptLowerPriority --description="one below the highest user class"
#   (globalDefault defaults to false; --global-default=true would make it the default)

kubectl -n cka-14 patch deploy critical-app -p \
  '{"spec":{"template":{"spec":{"priorityClassName":"cka-14-high"}}}}'
kubectl -n cka-14 rollout status deploy critical-app
kubectl -n cka-14 get pods -o custom-columns=NAME:.metadata.name,PRIO:.spec.priority,CLASS:.spec.priorityClassName

kubectl get priorityclass --sort-by=.value > {{WORK}}/pcs.txt
```

Key lessons:
- Changing `priorityClassName` in the Pod template triggers a new rollout; the admission controller
  resolves the class to an integer `.spec.priority` at Pod creation time.
- The PriorityClass `value` is immutable - to change it, delete and recreate the class.
- `system-cluster-critical` / `system-node-critical` (2000000000+) are reserved for system components.
- `preemptionPolicy: Never` gives queue priority without evicting other Pods.

Docs: https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/
