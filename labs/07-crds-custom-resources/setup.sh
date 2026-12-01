#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

kubectl delete crd gadgets.cka07.example.com --ignore-not-found --timeout=60s >/dev/null 2>&1
ensure_ns cka-07 || die "could not create namespace cka-07"

kubectl apply -f - >/dev/null <<'YAML' || die "could not create the lab CRDs"
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: widgets.cka07.example.com
spec:
  group: cka07.example.com
  scope: Namespaced
  names:
    plural: widgets
    singular: widget
    kind: Widget
    shortNames: ["wd"]
  versions:
  - name: v1
    served: true
    storage: true
    additionalPrinterColumns:
    - name: Size
      type: integer
      jsonPath: .spec.size
    schema:
      openAPIV3Schema:
        type: object
        description: A Widget is a made-up resource used by CKA lab 07.
        properties:
          spec:
            type: object
            description: Desired state of the Widget.
            required: ["size"]
            properties:
              size:
                type: integer
                minimum: 1
                maximum: 10
                description: Number of sprockets fitted to the widget. Must be between 1 and 10.
              owner:
                type: string
                description: Team that owns the widget.
---
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: sprockets.cka07.example.com
spec:
  group: cka07.example.com
  scope: Namespaced
  names:
    plural: sprockets
    singular: sprocket
    kind: Sprocket
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            x-kubernetes-preserve-unknown-fields: true
---
# decoy: different API group that merely contains the string "cka07.example.com"
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: gizmos.lab-cka07.example.com
spec:
  group: lab-cka07.example.com
  scope: Cluster
  names:
    plural: gizmos
    singular: gizmo
    kind: Gizmo
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        x-kubernetes-preserve-unknown-fields: true
YAML

kubectl wait --for=condition=Established --timeout=60s \
  crd/widgets.cka07.example.com crd/sprockets.cka07.example.com crd/gizmos.lab-cka07.example.com >/dev/null \
  || die "CRDs did not become Established"

# The API may need a moment before the new types are served
wait_until 30 'kubectl get widgets.cka07.example.com -n cka-07' || die "widgets API not available"
kubectl apply -f - >/dev/null <<'YAML' || die "could not create the sample custom resources"
apiVersion: cka07.example.com/v1
kind: Widget
metadata: {name: small, namespace: cka-07}
spec: {size: 1, owner: team-a}
---
apiVersion: cka07.example.com/v1
kind: Widget
metadata: {name: medium, namespace: cka-07}
spec: {size: 5, owner: team-b}
---
apiVersion: cka07.example.com/v1
kind: Sprocket
metadata: {name: s1, namespace: cka-07}
spec: {teeth: 32}
YAML
mkdir -p "$LAB_WORK"
