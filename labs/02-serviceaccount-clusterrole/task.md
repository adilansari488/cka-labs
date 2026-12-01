A CI robot needs to manage Deployments in namespace `cka-02` - and nothing else.

1. Create a ServiceAccount **deploy-bot** in namespace `cka-02`.
2. Create a **ClusterRole** `cka-02-deploy-manager` that allows:
   - `get`, `list`, `watch`, `create`, `update`, `patch`, `delete` on `deployments` (API group `apps`)
   - `get`, `list` on `pods`
3. Grant that ClusterRole to `deploy-bot` **only inside `cka-02`** with a RoleBinding named
   **deploy-bot-binding** (do NOT create a ClusterRoleBinding).
4. Create a Deployment **bot** in `cka-02` (1 replica, image `{{IMAGE}}`, command `sleep 3600`)
   whose Pods run as the ServiceAccount `deploy-bot`.
5. Pods that use the `default` ServiceAccount in `cka-02` must no longer get an API token
   mounted automatically - configure this on the ServiceAccount itself.
6. Use `kubectl auth can-i` impersonating deploy-bot to check whether it may **list secrets** in
   `cka-02`, and write the exact output of that command (a single word) to `{{WORK}}/secrets-access.txt`.
