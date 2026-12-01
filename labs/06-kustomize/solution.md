```bash
mkdir -p {{WORK}}/overlays/prod && cd {{WORK}}/overlays/prod

cat > kustomization.yaml <<'YAML'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: cka-06
namePrefix: prod-
resources:
- ../../base
labels:
- pairs:
    env: prod
  includeTemplates: true        # also label the Pod template (commonLabels would do this too,
                                # but it is deprecated and also rewrites selectors)
images:
- name: {{BASE_REPO}}                  # image name as written in the base
  newName: {{NEW_REPO}}
  newTag: "{{NEW_TAG}}"
configMapGenerator:
- name: api-config
  literals:
  - LOG_LEVEL=warn
patches:
- path: deployment-patch.yaml
YAML

cat > deployment-patch.yaml <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api                     # patches refer to the ORIGINAL (base) name
spec:
  replicas: 3                   # alternative: a top-level `replicas: [{name: api, count: 3}]`
  template:
    spec:
      containers:
      - name: api
        envFrom:
        - configMapRef:
            name: api-config    # kustomize rewrites this to prod-api-config-<hash>
YAML

kubectl kustomize .                     # review the output first
kubectl apply -k .
kubectl -n cka-06 rollout status deploy/prod-api
kubectl -n cka-06 get deploy,svc,cm --show-labels
kubectl -n cka-06 exec deploy/prod-api -- printenv LOG_LEVEL      # warn
```

Key lessons:
- Overlays reference the base and only describe the differences; `kubectl kustomize` renders,
  `kubectl apply -k` renders and applies (kubectl has kustomize built in).
- Generated ConfigMaps/Secrets get a content hash suffix and every reference is rewritten - changing
  the data therefore triggers a rollout automatically.
- `namespace:` sets the namespace of the resources but does not create the Namespace object.

Docs: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/
