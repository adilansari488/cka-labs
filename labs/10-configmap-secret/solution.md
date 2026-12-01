```bash
export NS=cka-10

kubectl -n $NS create configmap app-config \
  --from-literal=APP_MODE=production --from-literal=APP_COLOR=blue \
  --from-file={{WORK}}/app.properties          # key = file name; use --from-file=key=path to rename

kubectl -n $NS create secret generic db-creds \
  --from-literal=DB_USER=admin --from-literal=DB_PASSWORD=Sup3rS3cret-10

kubectl -n $NS create configmap frozen --from-literal=release=v1 --dry-run=client -o yaml \
  | sed '1i immutable: true' | kubectl apply -f -
#   (or add the top-level field "immutable: true" in YAML)

cat <<'YAML' | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: cka-10
spec:
  containers:
  - name: app
    image: {{IMG}}
    command: ["sleep", "3600"]
    env:
    - name: MODE
      valueFrom:
        configMapKeyRef:
          name: app-config
          key: APP_MODE
    envFrom:
    - secretRef:
        name: db-creds
    volumeMounts:
    - name: cfg
      mountPath: /etc/app
    - name: creds
      mountPath: /etc/db
      readOnly: true
  volumes:
  - name: cfg
    configMap:
      name: app-config
      items:
      - key: app.properties
        path: settings.conf
  - name: creds
    secret:
      secretName: db-creds
      defaultMode: 0400        # octal in YAML; in JSON use the decimal value 256
YAML

kubectl -n $NS exec app -- sh -c 'echo $MODE $DB_USER; ls -l /etc/app; stat -L -c %a /etc/db/DB_PASSWORD'
```

Key lessons:
- `items:` projects only the listed keys (and lets you rename them via `path`).
- Files in secret/configMap volumes are symlinks (`..data/...`) - use `stat -L` to see the real mode.
- `immutable: true` cannot be reverted; the object must be deleted and recreated to change it.
- Env vars from ConfigMaps/Secrets are NOT updated in running Pods; mounted files are (except with `subPath`).

Docs: https://kubernetes.io/docs/concepts/configuration/configmap/ ,
https://kubernetes.io/docs/concepts/configuration/secret/
