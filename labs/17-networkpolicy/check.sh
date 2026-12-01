#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
FE=cka-17-frontend BE=cka-17-backend OT=cka-17-other
CORRECT=$(lab_state_get CORRECT); CORRECT=${CORRECT:-<lab-not-started>}
WRONG=$(lab_state_get WRONG)

# ----------------------------------------------------------------- Part A (spec)
check "The least-privilege candidate policy is applied (unmodified)" \
  '[[ "$(kget "{.spec.podSelector.matchLabels.app}|{.spec.ingress[0].from[0].namespaceSelector.matchLabels.kubernetes\.io/metadata\.name}|{.spec.ingress[0].from[0].podSelector.matchLabels.app}|{.spec.ingress[0].ports[0].protocol}/{.spec.ingress[0].ports[0].port}" -n "$BE" netpol "$CORRECT")" == "api|cka-17-frontend|frontend|TCP/80" ]]'
wrong_applied=""
for w in $WRONG; do exists -n "$BE" netpol "$w" && wrong_applied+="$w "; done
check_eq "No other candidate policy is applied" "${wrong_applied% }" ""

# ----------------------------------------------------------------- Part B (spec)
check_eq "default-deny-ingress: all pods, Ingress, no allow rules" \
  "$(kget '[{.spec.podSelector.matchLabels}{.spec.podSelector.matchExpressions}] {.spec.policyTypes[*]} [{.spec.ingress}]' -n "$BE" netpol default-deny-ingress)" \
  "[] Ingress []"
check_eq "default-deny-egress: selects all pods in cka-17-frontend" \
  "$(kget '[{.spec.podSelector.matchLabels}{.spec.podSelector.matchExpressions}]' -n "$FE" netpol default-deny-egress)" "[]"
check_contains "default-deny-egress: policyTypes include Egress" \
  "$(kget '{.spec.policyTypes[*]}' -n "$FE" netpol default-deny-egress)" "Egress"

# one line per egress rule across all policies in the frontend namespace: <to>|<ports>
EGRESS=$(kget '{range .items[*].spec.egress[*]}{.to}|{.ports}{"\n"}{end}' -n "$FE" netpol)
check "Egress allows UDP 53 to kube-system" \
  'grep -E "kube-system.*\|.*\"port\":53,\"protocol\":\"UDP\"" <<<"$EGRESS"'
check "Egress allows TCP 53 to kube-system" \
  'grep -E "kube-system.*\|.*\"port\":53,\"protocol\":\"TCP\"" <<<"$EGRESS"'
check "Egress allows TCP 80 to cka-17-backend" \
  'grep -E "cka-17-backend.*\|.*\"port\":80,\"protocol\":\"TCP\"" <<<"$EGRESS"'

SPEC_OK=0; (( CHECK_FAIL == 0 )) && SPEC_OK=1

# ----------------------------------------------------------------- live traffic
# reach <ns> <labels> <url>  - 0 if an HTTP GET succeeds from a throw-away pod.
# The short sleep lets the CNI's policy agent learn the new pod's IP/labels first.
reach() { probe_pod "$1" "$2" sh -c "sleep 2; timeout 12 wget -q -O /dev/null -T 3 '$3'"; }

API_URL="http://api.cka-17-backend"
OTHER_WEB_IP=$(kget '{.status.podIP}' -n "$OT" pod other-web)

check "LIVE: app=frontend pod in cka-17-frontend -> api:80 is allowed" reach "$FE" app=frontend "$API_URL"

if reach "$OT" app=tester "$API_URL"; then other_to_api=open; else other_to_api=blocked; fi
if (( SPEC_OK )) && [[ "$other_to_api" == open ]]; then
  echo "  ${YELLOW}NOTE${NC}  ${DIM}Your policies are correct, but cka-17-other can still reach api: this cluster's CNI"
  echo "        does not seem to enforce NetworkPolicy (kind < 0.24, flannel, EKS without network policy"
  echo "        enabled...). Deny checks skipped. See cluster/addons.sh calico.${NC}"
else
  check_eq "LIVE: pod in cka-17-other -> api:80 is denied" "$other_to_api" "blocked"
  check "LIVE: pod in cka-17-frontend without app=frontend -> api:80 is denied" \
    '! reach "$FE" app=intruder "$API_URL"'
  check "LIVE: app=frontend pod -> other-web (cka-17-other) is denied (egress)" \
    '! reach "$FE" app=frontend "http://${OTHER_WEB_IP:-0.0.0.0}"'
fi

summary
