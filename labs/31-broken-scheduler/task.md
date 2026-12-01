Pods of the Deployment `app` in namespace `cka-31` are stuck in **Pending** and nothing new gets
scheduled anywhere in the cluster.

The control plane node is **{{CP}}**. Access: `{{CP_ACCESS}}`

1. Find out why pods are not being scheduled and fix the root cause(s) on the control plane.
2. Do NOT delete or recreate the Deployment `app`; both replicas must end up Running.
3. The `kube-scheduler` pod in `kube-system` must be Running and Ready.

Hint: there may be more than one problem.
