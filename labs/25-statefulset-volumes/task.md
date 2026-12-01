In namespace `cka-25`:

1. Create a **headless** Service **web** (port `80`, selector `app=web`).
2. Create a StatefulSet **web** with `3` replicas, `serviceName: web`, pod label `app=web`:
   - container `nginx`, image `{{NGINX}}`, port `80`
   - a `volumeClaimTemplates` entry named **data**: `ReadWriteOnce`, `1Gi`,
     default StorageClass (`{{DEFAULT_SC}}`), mounted at `/usr/share/nginx/html`
   - every pod must serve its **own pod name** (e.g. `web-0`) as `index.html` -
     e.g. with an initContainer (`{{BUSYBOX}}`) that writes `$(hostname)` to the volume
   - PVCs must be **kept** when the StatefulSet is scaled down, but **deleted** when the
     StatefulSet itself is deleted
3. When all 3 pods are Ready, scale the StatefulSet down to **2** replicas.
   The PVC `data-web-2` must still exist afterwards.

`wget -qO- http://web-1.web` from a pod in `cka-25` must return `web-1`.
