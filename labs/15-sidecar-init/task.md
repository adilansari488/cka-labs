Namespace `cka-15` runs the Deployment `app` (container `app`, image `{{IMG}}`) which appends a line
to `/var/log/app/app.log` every 2 seconds (volume `logs`, an emptyDir).

Note: native sidecar containers (`initContainers` with `restartPolicy: Always`) need Kubernetes >= 1.29.

Modify the Deployment - do NOT change the command of container `app`:

1. Add a regular init container **init-config** (image `{{IMG}}`) that writes the line `mode=prod`
   to `/config/app.conf`. Use a new emptyDir volume **config** mounted at `/config` in both
   `init-config` and `app`.
2. Add a **native sidecar** container **log-shipper** (image `{{IMG}}`) that runs
   `tail -F /var/log/app/app.log` and mounts volume `logs` at `/var/log/app`.
3. `init-config` must be the first init container and `log-shipper` the second;
   `app` remains the only entry under `containers`.
4. The new Pod must be Running with everything ready (`READY 2/2`), and
   `kubectl logs <pod> -c log-shipper` must show the app's log lines.
