#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_cmd helm jq
NS=cka-05
REPO=$(lab_state_get REPO); OLD_TAG=$(lab_state_get OLD_TAG); NEW_TAG=$(lab_state_get NEW_TAG)
REPO=${REPO:-${IMG_NGINX_OLD%:*}}; OLD_TAG=${OLD_TAG:-${IMG_NGINX_OLD##*:}}; NEW_TAG=${NEW_TAG:-${IMG_NGINX##*:}}
VALS='"\(.image.tag)/\(.replicaCount)/\(.service.type)"'

hist=$(helm history web -n $NS -o json 2>/dev/null); [[ -n "$hist" ]] || hist='[]'
# computed values of a revision (empty = current)
vals() { helm get values web -n $NS --all -o json ${1:+--revision "$1"} 2>/dev/null; }

check_eq "release web is deployed in cka-05" \
  "$(helm status web -n $NS -o json 2>/dev/null | jq -r '.info.status')" "deployed"
check_eq "revision 1 was installed with replicaCount=2, service.type=NodePort" \
  "$(vals 1 | jq -r '"\(.replicaCount)/\(.service.type)"')" "2/NodePort"

upgraded=""
for r in $(jq -r '.[] | select(.revision > 1) | select(.description | test("upgrade"; "i")) | .revision' <<<"$hist"); do
  [[ "$(vals "$r" | jq -r "$VALS")" == "$NEW_TAG/2/NodePort" ]] && upgraded="revision $r"
done
check "an upgrade revision set image.tag=$NEW_TAG and kept replicaCount=2 / NodePort" '[[ -n "$upgraded" ]]'

check_eq "latest revision is a rollback to revision 1" \
  "$(jq -r 'max_by(.revision) | "\(.status) \(.description)" | sub("^deployed .*[Rr]ollback to 1$"; "deployed rollback-to-1")' <<<"$hist")" \
  "deployed rollback-to-1"
cur=$(vals | jq -cS .); rev1=$(vals 1 | jq -cS .)
check_eq "current release values equal revision 1" "${cur:-<no release>}" "${rev1:-<no revision 1>}"

check_eq "Deployment web-webapp runs $REPO:$OLD_TAG" \
  "$(kget '{.spec.template.spec.containers[0].image}' -n $NS deploy web-webapp)" "$REPO:$OLD_TAG"
check_eq "Deployment web-webapp has 2 ready replicas" "$(kget '{.status.readyReplicas}' -n $NS deploy web-webapp)" "2"
check_eq "Service web-webapp is of type NodePort" "$(kget '{.spec.type}' -n $NS svc web-webapp)" "NodePort"

VF="$LAB_WORK/web-values.yaml"
check "web-values.yaml has replicaCount 2 and NodePort (helm get values after the rollback)" \
  'grep -Eq "^replicaCount: *2 *$" "$VF" && grep -Eq "type: *NodePort" "$VF" && ! grep -qF -- "$NEW_TAG" "$VF"'

RF="$LAB_WORK/rendered.yaml"
check "rendered.yaml contains Deployment + Service named preview-webapp" \
  'grep -q "kind: Deployment" "$RF" && grep -q "kind: Service" "$RF" && grep -Eq "^[[:space:]]*name: preview-webapp[[:space:]]*$" "$RF"'
check "rendered.yaml uses replicas: 3 and port: 8080" \
  'grep -Eq "^[[:space:]]*replicas: 3[[:space:]]*$" "$RF" && grep -Eq "^[[:space:]]*port: 8080[[:space:]]*$" "$RF"'
check_eq "release preview was NOT installed (template only)" \
  "$(helm list -A -o json 2>/dev/null | jq '[.[] | select(.name == "preview")] | length')" "0"

summary
