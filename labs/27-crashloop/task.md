Workloads in namespace `cka-27` are unhealthy.

1. The Deployment **api** (2 replicas) never becomes available.
   Fix it so that both replicas are Running, Ready and **stop restarting**.
   - Do not delete or recreate the Deployment.
   - Keep the HTTP liveness probe (it must check the web server on the port it really listens on).
   - The environment variable `LOG_LEVEL` must keep coming from ConfigMap `api-config`
     (expected value: `debug`).
2. The pod **oom** keeps restarting. It needs about 80Mi of memory while starting.
   Set its memory **limit** to `128Mi` without changing its command. It must end up Running
   without further restarts.
