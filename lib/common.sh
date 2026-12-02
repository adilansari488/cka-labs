#!/usr/bin/env bash
# =============================================================================
# common.sh - shared helpers for the CKA lab runner and every lab script.
#
# Lab scripts (setup.sh / check.sh / reset.sh) start with:
#     source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
#
# Environment exported by ./cka before running a lab script:
#   CKA_ROOT    repo root
#   CKA_ENV     kind | kubeadm | managed | unknown   (override: export CKA_ENV=...)
#   LAB_ID      e.g. "05"
#   LAB_DIR     labs/05-helm
#   LAB_WORK    per-lab scratch dir on the machine running ./cka ($HOME/cka-work/05)
#   LAB_STATE   per-lab key=value state file (used for {{KEY}} placeholders in task.md)
# =============================================================================

set -o pipefail

CKA_ROOT="${CKA_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
CKA_STATE_DIR="${CKA_STATE_DIR:-$HOME/.cka-labs}"
CKA_WORK_DIR="${CKA_WORK_DIR:-$HOME/cka-work}"
mkdir -p "$CKA_STATE_DIR" "$CKA_WORK_DIR"

# Images used by labs (override if you use a private registry / mirror)
IMG_BUSYBOX="${IMG_BUSYBOX:-busybox:1.36}"
IMG_NGINX="${IMG_NGINX:-nginx:1.27}"
IMG_NGINX_OLD="${IMG_NGINX_OLD:-nginx:1.25}"
IMG_HTTPD="${IMG_HTTPD:-httpd:2.4}"

# ----------------------------------------------------------------------------- output
if [[ -t 1 ]]; then
  RED=$'\e[31m'; GREEN=$'\e[32m'; YELLOW=$'\e[33m'; BLUE=$'\e[34m'; BOLD=$'\e[1m'; DIM=$'\e[2m'; NC=$'\e[0m'
else
  RED=""; GREEN=""; YELLOW=""; BLUE=""; BOLD=""; DIM=""; NC=""
fi

info() { echo "${BLUE}[INFO]${NC} $*"; }
ok()   { echo "${GREEN}[ OK ]${NC} $*"; }
warn() { echo "${YELLOW}[WARN]${NC} $*" >&2; }
err()  { echo "${RED}[ERR ]${NC} $*" >&2; }
die()  { err "$*"; exit 1; }
# Exit code 3 = lab skipped (requirements not met in this environment)
skip() { echo "${YELLOW}[SKIP]${NC} $*"; exit 3; }

# ----------------------------------------------------------------------------- environment
detect_env() {
  if [[ -n "${CKA_ENV:-}" ]]; then echo "$CKA_ENV"; return; fi
  local pid
  if ! pid=$(kubectl get nodes --request-timeout=8s -o jsonpath='{.items[0].spec.providerID}' 2>/dev/null); then
    echo unknown; return
  fi
  case "$pid" in kind://*) echo kind; return ;; esac
  if kubectl -n kube-system get pods -l component=kube-apiserver -o name --request-timeout=8s 2>/dev/null | grep -q .; then
    echo kubeadm; return
  fi
  echo managed
}

has_node_access() { [[ "${CKA_ENV:-}" == kind || "${CKA_ENV:-}" == kubeadm ]]; }

require_node_access() {
  has_node_access || skip "This lab needs node access (kind or kubeadm). Current environment: ${CKA_ENV:-unknown}"
}
require_env() {
  local e; for e in "$@"; do [[ "${CKA_ENV:-}" == "$e" ]] && return 0; done
  skip "This lab needs one of: $* (current: ${CKA_ENV:-unknown})"
}
require_cmd() {
  local c; for c in "$@"; do command -v "$c" >/dev/null 2>&1 || die "'$c' is required for this lab - please install it."; done
}

# ----------------------------------------------------------------------------- nodes
control_plane_node() {
  kubectl get nodes -l node-role.kubernetes.io/control-plane -o jsonpath='{.items[0].metadata.name}' 2>/dev/null
}
worker_nodes() {
  kubectl get nodes -l '!node-role.kubernetes.io/control-plane' \
    -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' 2>/dev/null
}
# First worker; falls back to the control plane on single-node clusters
first_worker() {
  local w; w=$(worker_nodes | head -1)
  echo "${w:-$(control_plane_node)}"
}
second_worker() {
  local w; w=$(worker_nodes | sed -n 2p)
  echo "${w:-$(first_worker)}"
}

# Map node name -> SSH target. Override in ~/.cka-labs/hosts with lines: "<node-name> <ssh-target>"
#   e.g.  worker-1  ubuntu@10.0.1.12
# Or set CKA_SSH_USER=ubuntu to use "<user>@<node-name>".
node_ssh_target() {
  local node=$1 hosts="$CKA_STATE_DIR/hosts" t=""
  [[ -f "$hosts" ]] && t=$(awk -v n="$node" '$1==n {print $2; exit}' "$hosts")
  if [[ -n "$t" ]]; then echo "$t"; else echo "${CKA_SSH_USER:+$CKA_SSH_USER@}$node"; fi
}

# node_transport <node>  -> how we reach a node: local | apple | docker | ssh | none
#   Override for all nodes with CKA_NODE_TRANSPORT=local|apple|docker|ssh.
#   apple  = Apple's `container` CLI (e.g. kiac clusters, where each node is a container VM)
#   docker = node runs as a docker container (kind, or kubeadm-in-docker)
node_transport() {
  local node=$1 t=""
  if [[ -n "${CKA_NODE_TRANSPORT:-}" ]]; then echo "$CKA_NODE_TRANSPORT"; return; fi
  _apple_has()  { command -v container >/dev/null 2>&1 && container inspect "$1" 2>/dev/null | grep -Eq '"state" *: *"running"'; }
  _docker_has() { command -v docker >/dev/null 2>&1 && [[ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" == true ]]; }
  case "${CKA_ENV:-}" in
    kind)
      if _docker_has "$node"; then t=docker
      elif _apple_has "$node"; then t=apple
      else t=docker; fi ;;
    kubeadm)
      if [[ "$node" == "$(hostname)" || "$node" == "$(hostname -s)" || "$node" == "$(hostname -f 2>/dev/null)" ]]; then t=local
      # explicit SSH config (hosts file entry or CKA_SSH_USER) always wins
      elif [[ -n "${CKA_SSH_USER:-}" ]] || { [[ -f "$CKA_STATE_DIR/hosts" ]] && awk -v n="$node" '$1==n {f=1} END {exit !f}' "$CKA_STATE_DIR/hosts"; }; then t=ssh
      elif _apple_has "$node"; then t=apple
      elif _docker_has "$node"; then t=docker
      else t=ssh; fi ;;
    *) t=none ;;
  esac
  echo "$t"
}

# node_exec <node> '<bash script>'   - runs script as root on the node
#   local  -> sudo bash on this machine (we ARE that node)
#   apple  -> container exec into the node (kiac / Apple container)
#   docker -> docker exec into the node container (kind)
#   ssh    -> ssh <target> sudo bash
node_exec() {
  local node=$1; shift
  # sudo's secure_path drops /usr/local/bin on some distros (etcdctl, crictl live there)
  local script="export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:\$PATH
$*"
  case "$(node_transport "$node")" in
    local)  sudo -n bash -s <<<"$script" ;;
    apple)  container exec -i "$node" bash -s <<<"$script" ;;
    docker) docker exec -i "$node" bash -s <<<"$script" ;;
    ssh)
      ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 \
        "$(node_ssh_target "$node")" sudo -n bash -s <<<"$script" ;;
    *) err "node access is not available on '${CKA_ENV:-unknown}' clusters"; return 1 ;;
  esac
}

# How the user should reach a node (printed in task text)
node_access_hint() {
  local node=$1
  case "$(node_transport "$node")" in
    local)  echo "already on $node   (sudo -i)" ;;
    apple)  echo "container exec -it $node bash" ;;
    docker) echo "docker exec -it $node bash" ;;
    ssh)    echo "ssh $(node_ssh_target "$node")   (then: sudo -i)" ;;
    *)      echo "n/a" ;;
  esac
}

# ----------------------------------------------------------------------------- kubectl helpers
k() { kubectl "$@"; }

# kget '<jsonpath>' <kubectl get args...>   -> prints value ("" on error)
kget() { local p=$1; shift; kubectl get "$@" -o jsonpath="$p" 2>/dev/null; }

exists() { kubectl get "$@" >/dev/null 2>&1; }

ensure_ns() {
  local ns; for ns in "$@"; do
    kubectl create ns "$ns" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  done
}

# wait_pods_ready <ns> <label-selector> [timeout-seconds]
wait_pods_ready() {
  local t=${3:-120} end=$((SECONDS + ${3:-120}))
  # kubectl wait fails immediately if no pod exists yet -> wait for existence first
  while (( SECONDS < end )) && ! kubectl -n "$1" get pod -l "$2" -o name 2>/dev/null | grep -q .; do sleep 2; done
  kubectl -n "$1" wait --for=condition=Ready pod -l "$2" --timeout="$(( end - SECONDS > 1 ? end - SECONDS : 1 ))s" >/dev/null 2>&1
}

# wait_until <timeout-seconds> '<command>'   - polls every 2s until command succeeds
wait_until() {
  local t=$1; shift; local end=$((SECONDS + t))
  while (( SECONDS < end )); do eval "$*" >/dev/null 2>&1 && return 0; sleep 2; done
  return 1
}

# probe_pod <ns> <labels|""> <cmd...>
#   Runs a throw-away busybox pod with optional labels; returns 0 if the command exits 0.
probe_pod() {
  local ns=$1 labels=$2; shift 2
  local name="cka-probe-$RANDOM$RANDOM" phase="" i
  kubectl -n "$ns" run "$name" --image="$IMG_BUSYBOX" --restart=Never \
    ${labels:+--labels="$labels"} --command -- "$@" >/dev/null 2>&1 || return 1
  for ((i = 0; i < 90; i++)); do
    phase=$(kubectl -n "$ns" get pod "$name" -o jsonpath='{.status.phase}' 2>/dev/null)
    [[ "$phase" == Succeeded || "$phase" == Failed ]] && break
    sleep 1
  done
  kubectl -n "$ns" delete pod "$name" --now --wait=false >/dev/null 2>&1
  [[ "$phase" == Succeeded ]]
}

# http_check <ns> <url> [labels] [timeout]   - HTTP GET from a temp pod
http_check() { probe_pod "$1" "${3:-}" wget -q -O /dev/null -T "${4:-4}" "$2"; }

# dns_check <ns> <name>   - nslookup from a temp pod
dns_check() { probe_pod "$1" "" nslookup "$2"; }

# ----------------------------------------------------------------------------- lab state
lab_state_set() {
  local f=${LAB_STATE:?LAB_STATE not set}
  touch "$f"
  { grep -v "^$1=" "$f" 2>/dev/null || true; echo "$1=$2"; } >"$f.tmp" && mv "$f.tmp" "$f"
}
lab_state_get() {
  [[ -f "${LAB_STATE:?}" ]] && grep "^$1=" "$LAB_STATE" | tail -1 | cut -d= -f2-
}

# ----------------------------------------------------------------------------- checks
CHECK_PASS=0; CHECK_FAIL=0; CHECK_TOTAL=0

_pass() { CHECK_PASS=$((CHECK_PASS + 1)); echo "  ${GREEN}✔ PASS${NC}  $1"; }
_fail() { CHECK_FAIL=$((CHECK_FAIL + 1)); echo "  ${RED}✘ FAIL${NC}  $1${2:+  ${DIM}($2)${NC}}"; }

# check "<description>" '<shell expression>'      (single arg -> eval'd, pipes OK)
# check "<description>" cmd arg1 arg2 ...         (multiple args -> executed directly)
# pipefail is disabled inside checks so patterns like `kubectl get x 2>&1 | grep -q NotFound`
# work and `| grep -q` can't cause SIGPIPE false failures.
check() {
  local -; set +o pipefail
  local desc=$1; shift
  CHECK_TOTAL=$((CHECK_TOTAL + 1))
  local rc
  if (( $# == 1 )); then eval "$1" >/dev/null 2>&1; rc=$?; else "$@" >/dev/null 2>&1; rc=$?; fi
  if (( rc == 0 )); then _pass "$desc"; else _fail "$desc"; fi
}

# check_eq "<description>" "<actual>" "<expected>"  - shows got/want on failure
check_eq() {
  CHECK_TOTAL=$((CHECK_TOTAL + 1))
  if [[ "$2" == "$3" ]]; then _pass "$1"; else _fail "$1" "got: '${2}', want: '${3}'"; fi
}

# check_contains "<description>" "<haystack>" "<needle>"
check_contains() {
  CHECK_TOTAL=$((CHECK_TOTAL + 1))
  if [[ "$2" == *"$3"* ]]; then _pass "$1"; else _fail "$1" "'${3}' not found"; fi
}

# summary  - prints score; exit status 0 only if every check passed. Call last in check.sh.
summary() {
  local pct=0
  (( CHECK_TOTAL > 0 )) && pct=$((CHECK_PASS * 100 / CHECK_TOTAL))
  echo
  if (( CHECK_FAIL == 0 && CHECK_TOTAL > 0 )); then
    echo "  ${GREEN}${BOLD}Score: $CHECK_PASS/$CHECK_TOTAL ($pct%) - LAB PASSED${NC}"
  else
    echo "  ${RED}${BOLD}Score: $CHECK_PASS/$CHECK_TOTAL ($pct%)${NC}"
  fi
  [[ -n "${CHECK_RESULT_FILE:-}" ]] && echo "$CHECK_PASS/$CHECK_TOTAL" >"$CHECK_RESULT_FILE"
  (( CHECK_FAIL == 0 && CHECK_TOTAL > 0 ))
}
