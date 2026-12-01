```bash
cd {{WORK}}
helm show values ./webapp                     # what can be configured
helm show chart  ./webapp

# 1. install (revision 1)
helm install web ./webapp -n cka-05 --set replicaCount=2 --set service.type=NodePort
#   (add --create-namespace if the namespace does not exist yet)

# 2. upgrade (revision 2) - --reuse-values keeps replicaCount/service.type from the last release
helm upgrade web ./webapp -n cka-05 --reuse-values --set image.tag={{NEW_TAG}}
#   without --reuse-values the chart defaults (1 replica, ClusterIP) would come back!
kubectl -n cka-05 get deploy web-webapp -o wide

# 3. rollback (creates revision 3 = copy of revision 1)
helm history web -n cka-05
helm rollback web 1 -n cka-05
helm history web -n cka-05                    # 3  deployed  ...  Rollback to 1

# 4. values of the current release
helm get values web -n cka-05 > web-values.yaml          # --all would include the chart defaults

# 5. render only (nothing is sent to the cluster)
helm template preview ./webapp -n cka-05 --set replicaCount=3 --set service.port=8080 > rendered.yaml

helm list -n cka-05
```

Charts from a repository (the usual exam variant - same commands, different chart reference):
```bash
helm repo add podinfo https://stefanprodan.github.io/podinfo
helm repo update
helm search repo podinfo                      # latest version
helm search repo podinfo/podinfo --versions   # all versions
helm show values podinfo/podinfo --version 6.7.1 > podinfo-values.yaml
helm install demo podinfo/podinfo --version 6.7.1 -n demo --create-namespace -f podinfo-values.yaml
helm pull podinfo/podinfo --version 6.7.1 --untar    # download + unpack the chart locally
helm upgrade demo podinfo/podinfo --version 6.8.0 -n demo --reuse-values
helm uninstall demo -n demo
#   OCI registries work without `repo add`:  helm install demo oci://ghcr.io/stefanprodan/charts/podinfo --version 6.7.1
```

Key lessons:
- Every install/upgrade/rollback creates a new **revision**; `helm rollback <rel> <rev>` re-deploys an
  old revision as a new one. Release history is stored as Secrets in the release namespace.
- `helm upgrade` resets values to the chart defaults unless you pass them again or use `--reuse-values`.
- `helm template` renders locally; `helm install --dry-run` renders against the cluster.

Docs: https://helm.sh/docs/intro/using_helm/ and https://helm.sh/docs/helm/helm_rollback/
