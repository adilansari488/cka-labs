Some operators have installed Custom Resource Definitions into the cluster. Work in namespace `cka-07`.

1. Write the names of all CRDs whose **API group is exactly** `cka07.example.com` to
   `{{WORK}}/crds.txt` - only the CRD names, one per line.
2. Save the documentation (`kubectl explain`) of the field `spec.size` of the **Widget** resource
   to `{{WORK}}/size-doc.txt`.
3. Create a Widget named **big** in `cka-07` with the largest `size` the schema allows.
4. Create a new CRD **gadgets.cka07.example.com**:
   - kind `Gadget`, plural `gadgets`, singular `gadget`, short name `gd`, scope `Namespaced`
   - one version `v1` (served and storage)
   - schema: `spec.color` is a string that may only be `red` or `blue`
   - `kubectl get gadgets` shows an extra column **Color** with the value of `.spec.color`
5. Create a Gadget **g1** in `cka-07` with color `blue`.
