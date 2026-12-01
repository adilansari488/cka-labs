In namespace `cka-29` two Services don't work: requests to `http://web` (port 80) and
`http://api:8080` from inside the cluster fail.

Fix both so they return HTTP 200 from any pod in the namespace:

- Do **not** change the labels of any pod / pod template.
- Do **not** change the `port` of either Service.
- The Deployment `web` must keep a readiness probe, and both `web` replicas must be Ready.

Test with: `kubectl -n cka-29 run t --rm -it --image=busybox --restart=Never -- wget -qO- http://web`
