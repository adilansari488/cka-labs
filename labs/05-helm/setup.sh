#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
require_cmd helm jq

ensure_ns cka-05 || die "could not create namespace cka-05"

REPO=${IMG_NGINX_OLD%:*}; OLD_TAG=${IMG_NGINX_OLD##*:}; NEW_TAG=${IMG_NGINX##*:}
[[ "$IMG_NGINX_OLD" == *:* && "$IMG_NGINX" == *:* ]] || die "IMG_NGINX / IMG_NGINX_OLD must include a tag"

mkdir -p "$LAB_WORK"
rm -rf "$LAB_WORK/webapp" "$LAB_WORK/rendered.yaml" "$LAB_WORK/web-values.yaml"
cp -R "$LAB_DIR/chart/webapp" "$LAB_WORK/webapp" || die "could not copy the chart"
# Default image of the chart = IMG_NGINX_OLD (works with registry mirrors); portable, no sed -i
V="$LAB_WORK/webapp/values.yaml"
if ! sed -e "s#^  repository: .*#  repository: $REPO#" -e "s#^  tag: .*#  tag: \"$OLD_TAG\"#" "$V" >"$V.tmp" \
   || ! mv "$V.tmp" "$V"; then
  die "could not write $V"
fi
helm lint "$LAB_WORK/webapp" >/dev/null 2>&1 || die "bundled chart does not lint"

lab_state_set REPO "$REPO"
lab_state_set OLD_TAG "$OLD_TAG"
lab_state_set NEW_TAG "$NEW_TAG"
