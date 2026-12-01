#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-06
B="$LAB_WORK/base"; OV="$LAB_WORK/overlays/prod"
NEW_IMAGE=$(lab_state_get NEW_IMAGE); NEW_IMAGE=${NEW_IMAGE:-$IMG_NGINX}

KF=""
for f in kustomization.yaml kustomization.yml Kustomization; do [[ -f "$OV/$f" ]] && { KF="$OV/$f"; break; }; done

check "overlay $OV has a kustomization file" '[[ -n "$KF" ]]'
check "overlay builds with 'kubectl kustomize'" kubectl kustomize "$OV"
check "overlay uses ../../base as a resource" 'grep -q "\.\./\.\./base" "$KF"'
check "overlay uses images: and configMapGenerator:" 'grep -q "^images:" "$KF" && grep -q "^configMapGenerator:" "$KF"'
check_eq "base files are unchanged" \
  "$(cat "$B"/deployment.yaml "$B"/service.yaml "$B"/kustomization.yaml 2>/dev/null | cksum)" "$(lab_state_get BASE_SUM)"

check_eq "Deployment prod-api in cka-06 has replicas=3" "$(kget '{.spec.replicas}' -n $NS deploy prod-api)" "3"
check_eq "Deployment prod-api has 3 ready replicas" "$(kget '{.status.readyReplicas}' -n $NS deploy prod-api)" "3"
check_eq "Deployment prod-api image is $NEW_IMAGE" \
  "$(kget '{.spec.template.spec.containers[0].image}' -n $NS deploy prod-api)" "$NEW_IMAGE"
check_eq "label env=prod on Deployment, pod template and Service prod-api" \
  "$(kget '{.metadata.labels.env}' -n $NS deploy prod-api)/$(kget '{.spec.template.metadata.labels.env}' -n $NS deploy prod-api)/$(kget '{.metadata.labels.env}' -n $NS svc prod-api)" \
  "prod/prod/prod"

CM=$(kget '{.spec.template.spec.containers[0].envFrom[*].configMapRef.name}' -n $NS deploy prod-api)
CM1=$(grep -oE 'prod-api-config-[a-z0-9]{6,}' <<<"$CM" | head -1)
check_eq "envFrom references the generated (hashed) ConfigMap prod-api-config-<hash>" \
  "$(if [[ -n "$CM1" ]]; then echo 'prod-api-config-<hash>'; else echo "${CM:-<no envFrom configMapRef>}"; fi)" \
  "prod-api-config-<hash>"
check_eq "ConfigMap ${CM1:-prod-api-config-*} has LOG_LEVEL=warn" "$(kget '{.data.LOG_LEVEL}' -n $NS configmap "${CM1:-none}")" "warn"
check_eq "containers of prod-api see LOG_LEVEL=warn" \
  "$(kubectl -n $NS exec deploy/prod-api -- printenv LOG_LEVEL 2>/dev/null)" "warn"
check "base was not applied unprefixed into cka-06 (no Deployment 'api')" '! exists -n $NS deploy api'

summary
