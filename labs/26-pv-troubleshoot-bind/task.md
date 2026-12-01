Two claims in namespace `cka-26` are stuck in **Pending**.

1. The pod **logger** never starts. It must store its data on the existing PersistentVolume
   **cka-26-pv** through its PVC **logs** (mounted at `/var/log/app`).
2. The PVC **reuse** is meant to take over the data on the PersistentVolume **cka-26-old**,
   which belonged to an application that has been removed. It never binds.

Make both PVCs `Bound` to their intended volume and get `logger` Running.

Constraints:
- Do **not** modify, delete or recreate PV `cka-26-pv`.
- Do **not** delete or recreate PV `cka-26-old` (its data must survive) and keep its reclaim policy.
- Keep the names `logs`, `reuse` and `logger`.
