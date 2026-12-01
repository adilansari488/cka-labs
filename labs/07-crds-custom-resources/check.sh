#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-07
GCRD=gadgets.cka07.example.com

# server-side dry-run of a custom resource: dry_cr <Kind> <spec-json>
dry_cr() {
  kubectl create --dry-run=server -f - >/dev/null 2>&1 <<YAML
apiVersion: cka07.example.com/v1
kind: $1
metadata: {name: cka-dry-run, namespace: $NS}
spec: $2
YAML
}
widget_validation() { dry_cr Widget '{size: 10}' && ! dry_cr Widget '{size: 11}'; }

# crds.txt: names only, one per line (a "customresourcedefinition.../" prefix is tolerated)
check_eq "crds.txt lists exactly the CRDs of group cka07.example.com" \
  "$(sed -e 's#.*/##' -e 's/[[:space:]]//g' "$LAB_WORK/crds.txt" 2>/dev/null | grep -v -e '^$' -e "^$GCRD\$" | sort -u | xargs)" \
  "sprockets.cka07.example.com widgets.cka07.example.com"
check "size-doc.txt contains the explain output for widget spec.size" \
  'grep -q "sprockets fitted to the widget" "$LAB_WORK/size-doc.txt" && grep -qi "integer" "$LAB_WORK/size-doc.txt"'
check_eq "Widget big in cka-07 has spec.size 10" "$(kget '{.spec.size}' -n $NS widgets.cka07.example.com big)" "10"
check "Widget schema still enforces the maximum (size 10 accepted, size 11 rejected)" widget_validation

check_eq "CRD $GCRD: group/scope/kind/plural" \
  "$(kget '{.spec.group}/{.spec.scope}/{.spec.names.kind}/{.spec.names.plural}' crd $GCRD)" \
  "cka07.example.com/Namespaced/Gadget/gadgets"
check_eq "CRD $GCRD: version v1 is served and storage" \
  "$(kget '{.spec.versions[?(@.name=="v1")].served}/{.spec.versions[?(@.name=="v1")].storage}' crd $GCRD)" "true/true"
check "CRD $GCRD: short name gd" '[[ " $(kget "{.spec.names.shortNames[*]}" crd $GCRD) " == *" gd "* ]]'
check_contains "CRD $GCRD: printer column for .spec.color" \
  "$(kget '{.spec.versions[?(@.name=="v1")].additionalPrinterColumns[*].jsonPath}' crd $GCRD)" ".spec.color"
check "Gadget with color red is accepted (server dry-run)" dry_cr Gadget '{color: red}'
check "Gadget with color green is rejected (enum red|blue)" '! dry_cr Gadget "{color: green}" && dry_cr Gadget "{color: blue}"'
check_eq "Gadget g1 in cka-07 has color blue" "$(kget '{.spec.color}' -n $NS $GCRD g1)" "blue"
check "'kubectl get gd' shows a COLOR column" \
  'kubectl -n $NS get $GCRD g1 2>/dev/null | head -1 | grep -qi color'

summary
