Namespace `cka-13`. Use these nodes: NODE1 = **{{NODE1}}**, NODE2 = **{{NODE2}}**.

1. Label node `{{NODE1}}` with `disktype=ssd` (no other node may carry this label).
2. Taint node `{{NODE1}}` with `dedicated=db:NoSchedule`.
3. Create Deployment **db** (image `{{IMG_DB}}`, 2 replicas, Pod label `app=db`). Both Pods must run
   on `{{NODE1}}` only, using a **toleration** for the taint AND a **required nodeAffinity** on
   `disktype=ssd` (not `nodeSelector`/`nodeName`).
4. Create Deployment **cache** (image `{{IMG_CACHE}}`, 2 replicas, Pod label `app=cache`):
   - required podAntiAffinity (`topologyKey: kubernetes.io/hostname`) against `app=cache`
     -> never two cache Pods on the same node
   - preferred podAffinity (weight 100, `topologyKey: kubernetes.io/hostname`) to Pods with `app=db`
   - cache Pods must also be allowed to run on the tainted node `{{NODE1}}`
   - both replicas must be Running
5. Create Pod **nosched** (image `{{IMG}}`, command `sleep 3600`) with **no** tolerations.
   It must be Running and must not be on `{{NODE1}}`.
