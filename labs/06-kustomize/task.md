A Kustomize base for the `api` application is in `{{WORK}}/base` (Deployment + Service).
Do NOT modify the base.

Create a production overlay in `{{WORK}}/overlays/prod` that:

1. uses `../../base` as its resource and puts everything into namespace `cka-06`
2. prefixes all resource names with `prod-`
3. adds the label `env=prod` to all resources **and** to the Pod template
4. runs **3** replicas
5. changes the container image to `{{NEW_IMAGE}}` using the `images:` field
6. generates a ConfigMap `api-config` with `LOG_LEVEL=warn` (keep the default hash suffix) and
   exposes all of its keys as environment variables in the `api` container (`envFrom`)

Then deploy the overlay with `kubectl apply -k`. The Deployment `prod-api` must be fully available.
