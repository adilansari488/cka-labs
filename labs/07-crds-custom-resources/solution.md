```bash
# 1. CRDs of one API group (a plain grep would also match the decoy group lab-cka07.example.com)
kubectl get crd -o jsonpath='{range .items[?(@.spec.group=="cka07.example.com")]}{.metadata.name}{"\n"}{end}' \
  > {{WORK}}/crds.txt
#   alternatives: kubectl api-resources --api-group=cka07.example.com
#                 kubectl get crd -o custom-columns=NAME:.metadata.name,GROUP:.spec.group

# 2. Field documentation (from the CRD's OpenAPI schema)
kubectl explain widgets.spec.size > {{WORK}}/size-doc.txt
kubectl explain widgets --recursive          # whole structure

# 3. "Largest size the schema allows" -> read the schema: maximum: 10
kubectl get crd widgets.cka07.example.com -o jsonpath='{.spec.versions[0].schema.openAPIV3Schema.properties.spec.properties.size}'; echo
cat <<YAML | kubectl apply -f -
apiVersion: cka07.example.com/v1
kind: Widget
metadata:
  name: big
  namespace: cka-07
spec:
  size: 10
YAML
kubectl -n cka-07 get wd

# 4. Own CRD
cat <<YAML | kubectl apply -f -
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: gadgets.cka07.example.com        # must be <plural>.<group>
spec:
  group: cka07.example.com
  scope: Namespaced
  names:
    plural: gadgets
    singular: gadget
    kind: Gadget
    shortNames: ["gd"]
  versions:
  - name: v1
    served: true
    storage: true
    additionalPrinterColumns:
    - name: Color
      type: string
      jsonPath: .spec.color
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            properties:
              color:
                type: string
                enum: ["red", "blue"]
YAML
kubectl wait --for=condition=Established crd/gadgets.cka07.example.com

# 5. Custom resource
cat <<YAML | kubectl apply -f -
apiVersion: cka07.example.com/v1
kind: Gadget
metadata:
  name: g1
  namespace: cka-07
spec:
  color: blue
YAML
kubectl -n cka-07 get gd                # NAME  COLOR  AGE
```

Key lessons:
- A CRD's name is always `<plural>.<group>`; the group is in `.spec.group`.
- `kubectl explain` works for custom resources because the CRD's structural schema is published via OpenAPI.
- Validation (`minimum`/`maximum`/`enum`/`required`) is enforced by the API server - test it with
  `kubectl apply --dry-run=server`.

Docs: https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/
