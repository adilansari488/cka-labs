A Helm chart has been copied to `{{WORK}}/webapp` (have a look with `helm show values`).
Work in namespace `cka-05`.

1. Install the chart as release **web** with `replicaCount=2` and `service.type=NodePort`.
2. Upgrade **web** so it uses `image.tag={{NEW_TAG}}`, keeping the values set in step 1.
3. Something is wrong with the new version: roll **web** back to **revision 1**.
4. Save the user-supplied values of the current (rolled-back) release - as printed by
   `helm get values` - to `{{WORK}}/web-values.yaml`.
5. Without installing anything, render the chart's manifests for a release named **preview** with
   `replicaCount=3` and `service.port=8080` into `{{WORK}}/rendered.yaml`.
