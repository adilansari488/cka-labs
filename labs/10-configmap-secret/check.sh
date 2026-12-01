#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"

NS=cka-10
F="$LAB_WORK/app.properties"
PASS_WANT="Sup3rS3cret-10"
ex() { kubectl -n "$NS" exec app -- "$@" 2>/dev/null; }
b64d() { base64 -d 2>/dev/null; }

check_eq "ConfigMap app-config: APP_MODE/APP_COLOR" \
  "$(kget '{.data.APP_MODE}/{.data.APP_COLOR}' -n "$NS" cm app-config)" "production/blue"
check_eq "ConfigMap app-config: key app.properties = content of app.properties" \
  "$(kget '{.data.app\.properties}' -n "$NS" cm app-config)" "$(cat "$F" 2>/dev/null)"
check_eq "Secret db-creds: DB_USER/DB_PASSWORD" \
  "$(kget '{.data.DB_USER}' -n "$NS" secret db-creds | b64d)/$(kget '{.data.DB_PASSWORD}' -n "$NS" secret db-creds | b64d)" \
  "admin/$PASS_WANT"

check "Pod app is Ready" kubectl -n "$NS" wait --for=condition=Ready pod/app --timeout=30s

check_eq "env MODE comes from configMapKeyRef app-config/APP_MODE" \
  "$(kget '{.spec.containers[0].env[?(@.name=="MODE")].valueFrom.configMapKeyRef.name}/{.spec.containers[0].env[?(@.name=="MODE")].valueFrom.configMapKeyRef.key}' -n "$NS" pod app)" \
  "app-config/APP_MODE"
check_contains "envFrom references Secret db-creds" \
  "$(kget '{.spec.containers[0].envFrom[*].secretRef.name}' -n "$NS" pod app)" "db-creds"
check_eq "exec: \$MODE" "$(ex printenv MODE)" "production"
check_eq "exec: \$DB_PASSWORD (from envFrom)" "$(ex printenv DB_PASSWORD)" "$PASS_WANT"

check_eq "exec: /etc/app contains only settings.conf" "$(ex ls /etc/app | xargs)" "settings.conf"
check_eq "exec: /etc/app/settings.conf has the app.properties content" \
  "$(ex cat /etc/app/settings.conf)" "$(cat "$F" 2>/dev/null)"

check_eq "volumeMount /etc/db is readOnly" \
  "$(kget '{.spec.containers[0].volumeMounts[?(@.mountPath=="/etc/db")].readOnly}' -n "$NS" pod app)" "true"
check_eq "exec: /etc/db/DB_PASSWORD has mode 400" "$(ex stat -L -c %a /etc/db/DB_PASSWORD)" "400"

check_eq "ConfigMap frozen is immutable with release=v1" \
  "$(kget '{.immutable}/{.data.release}' -n "$NS" cm frozen)" "true/v1"

summary
