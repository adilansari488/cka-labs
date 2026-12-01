```bash
kubectl -n cka-15 edit deploy app
```

Add to `spec.template.spec` (keep the existing `containers:` entry untouched, only add the `config` mount):
```yaml
      initContainers:
      - name: init-config
        image: {{IMG}}
        command: ["sh", "-c", "echo mode=prod > /config/app.conf"]
        volumeMounts:
        - name: config
          mountPath: /config
      - name: log-shipper
        image: {{IMG}}
        restartPolicy: Always          # <- this makes it a native sidecar
        command: ["tail", "-F", "/var/log/app/app.log"]
        volumeMounts:
        - name: logs
          mountPath: /var/log/app
      containers:
      - name: app
        ...                            # command unchanged
        volumeMounts:
        - name: logs
          mountPath: /var/log/app
        - name: config                 # added
          mountPath: /config
      volumes:
      - name: logs
        emptyDir: {}
      - name: config                   # added
        emptyDir: {}
```

```bash
kubectl -n cka-15 rollout status deploy app
kubectl -n cka-15 get pods                     # READY 2/2
POD=$(kubectl -n cka-15 get pod -l app=app -o name | tail -1)
kubectl -n cka-15 logs $POD -c log-shipper --tail=3
kubectl -n cka-15 exec $POD -c app -- cat /config/app.conf
```

Key lessons:
- Init containers run sequentially to completion; a native sidecar (init container with
  `restartPolicy: Always`) is started in order and then keeps running alongside the app, is restarted
  if it dies, is stopped after the main containers, and does not block Job completion.
- Older "sidecar as a second regular container" has no start ordering guarantee and keeps Jobs running.
- `tail -F` (capital F) retries until the file exists and survives log rotation.

Docs: https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/
