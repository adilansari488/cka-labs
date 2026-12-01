The Deployment `web` in namespace `cka-09` runs `{{OLD_IMG}}` with 4 replicas (container `{{CONTAINER}}`).

1. Change the update strategy of `web` to `RollingUpdate` with **maxSurge: 1** and **maxUnavailable: 0**.
2. Update container `{{CONTAINER}}` to image `{{NEW_IMG}}` and record the change-cause
   **`{{NEW_CAUSE}}`** (annotation `kubernetes.io/change-cause`). Wait for the rollout to finish.
3. The next release is broken: update the image to `{{BAD_IMG}}` and record the change-cause
   **`{{BAD_CAUSE}}`**. Watch the rollout - how many replicas stay available, and why?
4. Roll `web` back to the revision that runs `{{NEW_IMG}}`.
   All 4 replicas must be available and no Pod may use `{{BAD_IMG}}`.
5. After the rollback, save the output of `kubectl rollout history` for `web` to `{{WORK}}/history.txt`.

Do not delete or recreate the Deployment.
