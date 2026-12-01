#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-18
GC=$(lab_state_get GWCLASS)

# ----------------------------------------------------------------- Gateway
check_eq "Gateway web-gw uses GatewayClass ${GC:-?}" \
  "$(kget '{.spec.gatewayClassName}' -n "$NS" gateway web-gw)" "${GC:-<lab-not-started>}"
# one line per listener: name|protocol|port|hostname|tlsMode|certRefs
LISTENERS=$(kget '{range .spec.listeners[*]}{.name}|{.protocol}|{.port}|{.hostname}|{.tls.mode}|{.tls.certificateRefs[*].name}{"\n"}{end}' -n "$NS" gateway web-gw)
check "Gateway has listener 'http': HTTP on port 80" 'grep -Eq "^http\|HTTP\|80\|" <<<"$LISTENERS"'
check "Gateway has listener 'https': HTTPS 443, web.cka.local, Terminate, Secret web-tls" \
  'grep -Eq "^https\|HTTPS\|443\|web\.cka\.local\|(Terminate)?\|(.* )?web-tls( |$)" <<<"$LISTENERS"'

# ----------------------------------------------------------------- web-route
check "HTTPRoute web-route is attached to web-gw" \
  'kget "{.spec.parentRefs[*].name}" -n "$NS" httproute web-route | tr " " "\n" | grep -qx web-gw'
check "HTTPRoute web-route hostname web.cka.local" \
  'kget "{.spec.hostnames[*]}" -n "$NS" httproute web-route | tr " " "\n" | grep -qx web.cka.local'
# one line per rule: <type> <path> <backend>:<port>[ <backend>:<port>...]
RULES=$(kget '{range .spec.rules[*]}{.matches[0].path.type} {.matches[0].path.value} {range .backendRefs[*]}{.name}:{.port} {end}{"\n"}{end}' -n "$NS" httproute web-route | sed 's/ *$//')
check "web-route: PathPrefix /api -> api:80" 'grep -qx "PathPrefix /api api:80" <<<"$RULES"'
check "web-route: PathPrefix /    -> web:80" 'grep -qx "PathPrefix / web:80" <<<"$RULES"'

# ----------------------------------------------------------------- canary
check "HTTPRoute canary is attached to web-gw for web.cka.local" \
  '[[ " $(kget "{.spec.parentRefs[*].name}" -n "$NS" httproute canary) " == *" web-gw "* &&
     " $(kget "{.spec.hostnames[*]}" -n "$NS" httproute canary) " == *" web.cka.local "* ]]'
HEADERS=$(kget '{range .spec.rules[*].matches[*].headers[*]}{.type}|{.name}|{.value}{"\n"}{end}' -n "$NS" httproute canary | tr '[:upper:]' '[:lower:]')
check "canary matches header x-canary: true (Exact)" 'grep -qx "exact|x-canary|true" <<<"$HEADERS"'
WEIGHTS=" $(kget '{range .spec.rules[*].backendRefs[*]}{.name}:{.port}={.weight} {end}' -n "$NS" httproute canary) "
check "canary splits web:80 weight 80 / api:80 weight 20" \
  '[[ "$WEIGHTS" == *" web:80=80 "* && "$WEIGHTS" == *" api:80=20 "* ]]'

# ----------------------------------------------------------------- controller-dependent checks
cond() { kget "{.status.conditions[?(@.type==\"$1\")].status}" -n "$NS" gateway web-gw; }
route_cond() { kget "{.status.parents[0].conditions[?(@.type==\"$2\")].status}" -n "$NS" httproute "$1"; }
if [[ "$(cond Accepted)" == True ]]; then
  check_eq "web-route Accepted by web-gw"      "$(route_cond web-route Accepted)" "True"
  check_eq "web-route ResolvedRefs (services)" "$(route_cond web-route ResolvedRefs)" "True"
  check_eq "canary Accepted by web-gw"         "$(route_cond canary Accepted)" "True"
  ADDR=$(kget '{.status.addresses[0].value}' -n "$NS" gateway web-gw)
  if [[ "$(cond Programmed)" == True && -n "$ADDR" ]]; then
    [[ "$ADDR" == *:* ]] && ADDR="[$ADDR]"
    check "LIVE: http://$ADDR/ (Host web.cka.local) -> web" \
      probe_pod "$NS" "" sh -c "wget -q -O - -T 5 --header 'Host: web.cka.local' http://$ADDR/ | grep -qi nginx"
    check "LIVE: http://$ADDR/api/ (Host web.cka.local) -> api" \
      probe_pod "$NS" "" sh -c "wget -q -O - -T 5 --header 'Host: web.cka.local' http://$ADDR/api/ | grep -q api-backend"
  else
    echo "  ${DIM}(Gateway accepted but not programmed / no address yet: live traffic checks skipped)${NC}"
  fi
else
  echo "  ${DIM}(GatewayClass ${GC:-?} has no running controller (Gateway not Accepted): spec checks only."
  echo "   For live checks install one: cluster/addons.sh envoy-gateway, then restart the lab)${NC}"
fi

summary
