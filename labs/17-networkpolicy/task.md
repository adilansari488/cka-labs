Three namespaces are prepared:

| Namespace         | Workload                                                   |
|-------------------|------------------------------------------------------------|
| `cka-17-frontend` | Pod `frontend` (label `app=frontend`)                      |
| `cka-17-backend`  | Deployment `api` (label `app=api`) + Service `api` (port 80) |
| `cka-17-other`    | Pods `tester` and `other-web`                              |

**Part A**: three candidate NetworkPolicy manifests are in `{{WORK}}/policies/`.
1. Apply **exactly one** of them: the policy that allows traffic to the `api` pods **only** from pods
   labelled `app=frontend` in namespace `cka-17-frontend`, **only** on TCP port 80
   (least privilege, and it must actually work).
   Do not modify the files and do not apply the other candidates.

**Part B**:
2. In `cka-17-backend` create a NetworkPolicy **default-deny-ingress** that denies all ingress
   traffic to every pod in the namespace.
3. In `cka-17-frontend` create a NetworkPolicy **default-deny-egress** that denies all egress
   traffic from every pod in the namespace, **except**:
   - DNS (UDP **and** TCP 53) to pods in namespace `kube-system`
   - TCP 80 to the `api` pods in namespace `cka-17-backend`

   You may put the exceptions in `default-deny-egress` itself or in additional policies.

When you're done, `frontend` must reach `http://api.cka-17-backend`. Pods in `cka-17-other` must
not reach it, and `frontend` must not reach anything else.
