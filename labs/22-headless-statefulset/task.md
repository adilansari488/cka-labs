In namespace `cka-22`:

1. Create a **headless** Service **db**: selector `app=db`, port 80 (TCP).
2. Create a StatefulSet **db**:
   - 3 replicas, pod label `app=db`, image `{{IMAGE}}`, container port 80
   - governed by the Service `db` (so every pod gets a stable DNS name)
   - all pods are created and deleted **in parallel**, not one after another
   - no persistent volumes
3. Create a normal **ClusterIP** Service **db-read** (port 80) that load-balances over the same pods.
4. Write the fully qualified DNS name of the StatefulSet's **second** pod to `{{WORK}}/pod1-fqdn.txt`.
