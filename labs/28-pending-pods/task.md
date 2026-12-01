Four pods in namespace `cka-28` are stuck in **Pending**: `analytics`, `fast-io`, `reserved`, `cache`.
Find out why and get all four **Running**, following these rules:

1. `analytics`: its CPU request is wrong - it must request exactly `100m` CPU.
2. `fast-io`: keep its `nodeSelector` unchanged; it must run on node **{{NODE}}**.
   Do not use `nodeName`.
3. `reserved`: must keep its node affinity and run on node **{{NODE2}}**.
   Do not remove anything from the node.
4. `cache`: create whatever it is missing. Any new PVC must be `1Gi`, `ReadWriteOnce` and use
   the default StorageClass (`{{DEFAULT_SC}}`).

Do not change the container image or command of any pod.
