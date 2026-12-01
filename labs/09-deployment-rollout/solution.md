```bash
export NS=cka-09

# 1. Strategy (kubectl edit works too)
kubectl -n $NS patch deploy web -p \
  '{"spec":{"strategy":{"type":"RollingUpdate","rollingUpdate":{"maxSurge":1,"maxUnavailable":0}}}}'

# 2. Good upgrade + change-cause (--overwrite: the annotation already exists)
kubectl -n $NS set image deploy/web {{CONTAINER}}={{NEW_IMG}}
kubectl -n $NS annotate deploy/web kubernetes.io/change-cause="{{NEW_CAUSE}}" --overwrite
kubectl -n $NS rollout status deploy/web

# 3. Broken upgrade
kubectl -n $NS set image deploy/web {{CONTAINER}}={{BAD_IMG}}
kubectl -n $NS annotate deploy/web kubernetes.io/change-cause="{{BAD_CAUSE}}" --overwrite
kubectl -n $NS rollout status deploy/web --timeout=20s   # never completes
kubectl -n $NS get pods          # 4 old pods Running + 1 new pod ErrImagePull/ImagePullBackOff
                                 # maxUnavailable=0 -> no old pod is removed; maxSurge=1 -> only 1 extra pod

# 4. Roll back
kubectl -n $NS rollout history deploy/web
kubectl -n $NS rollout undo deploy/web                  # previous revision
#   or: kubectl -n $NS rollout undo deploy/web --to-revision=2
kubectl -n $NS rollout status deploy/web

# 5. History (the rolled-back revision is re-numbered as the newest one)
kubectl -n $NS rollout history deploy/web > {{WORK}}/history.txt
```

Optional: `kubectl rollout pause deploy/web` lets you batch several changes (image, resources, env)
into ONE new revision; `kubectl rollout resume deploy/web` starts the rollout.

Key lessons:
- `--record` is deprecated; set the `kubernetes.io/change-cause` annotation yourself. If you forget,
  the new revision inherits the previous change-cause text (misleading history).
- With `maxUnavailable: 0` a bad image never reduces capacity - the rollout just stalls.
- `rollout undo` copies the old ReplicaSet's template (and change-cause) back and gives it a new revision number.

Docs: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-a-deployment
