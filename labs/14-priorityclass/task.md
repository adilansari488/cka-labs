1. Create a PriorityClass **cka-14-high**:
   - its value must be exactly **one less than the highest user-defined PriorityClass value**
     currently in the cluster (ignore the built-in `system-*` classes)
   - `preemptionPolicy: PreemptLowerPriority`, and it must **not** be the global default
2. Patch the existing Deployment `critical-app` in namespace `cka-14` so its Pods use
   `cka-14-high` (do not recreate the Deployment). Its Pods must be Running.
3. Write all PriorityClasses in the cluster, sorted by value (ascending), using the normal
   `kubectl get` table output, to `{{WORK}}/pcs.txt`.
