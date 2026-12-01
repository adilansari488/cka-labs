# Node-side snippet (sent to the node by setup/check/reset via node_exec - not run locally).
# shellcheck shell=bash
# --- find the kubelet's staticPodPath (flag > config file) ---
KARGS=""
for p in /proc/[0-9]*; do
  [ "$(cat "$p/comm" 2>/dev/null)" = kubelet ] && { KARGS=$(tr "\0" " " <"$p/cmdline"); break; }
done
CFG=$(printf "%s" "$KARGS" | grep -oE -- "--config[= ][^ ]+" | head -1 | sed -E "s/^--config[= ]//")
[ -n "$CFG" ] || CFG=/var/lib/kubelet/config.yaml
SPP=$(printf "%s" "$KARGS" | grep -oE -- "--pod-manifest-path[= ][^ ]+" | head -1 | sed -E "s/^--pod-manifest-path[= ]//")
[ -n "$SPP" ] || SPP=$(sed -nE "s/^staticPodPath:[[:space:]]*[\"']?([^\"'[:space:]]+).*/\1/p" "$CFG" 2>/dev/null | head -1)
# a manifest "belongs to this lab" if it defines a pod named static-web in namespace cka-08
NAME_RE="^[[:space:]]*\"?name\"?[[:space:]]*:[[:space:]]*[\"']?static-web[\"']?[[:space:]]*,?[[:space:]]*(#.*)?\$"
NS_RE="^[[:space:]]*\"?namespace\"?[[:space:]]*:[[:space:]]*[\"']?cka-08[\"']?[[:space:]]*,?[[:space:]]*(#.*)?\$"
lab_manifests() {
  [ -n "$SPP" ] && [ -d "$SPP" ] || return 0
  for f in "$SPP"/*; do
    [ -f "$f" ] || continue
    grep -Eq "$NAME_RE" "$f" && grep -Eq "$NS_RE" "$f" && echo "$f"
  done
  return 0
}
# --- end ---
