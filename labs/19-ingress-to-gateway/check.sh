#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-19
GC=$(lab_state_get GWCLASS)

# ----------------------------------------------------------------- Gateway
check_eq "Gateway shop-gw uses GatewayClass ${GC:-?}" \
  "$(kget '{.spec.gatewayClassName}' -n "$NS" gateway shop-gw)" "${GC:-<lab-not-started>}"
LISTENERS=$(kget '{range .spec.listeners[*]}{.name}|{.protocol}|{.port}|{.hostname}|{.tls.mode}|{.tls.certificateRefs[*].name}{"\n"}{end}' -n "$NS" gateway shop-gw)
check "Listener 'http': HTTP 80, hostname shop.cka.local" \
  'grep -Eq "^http\|HTTP\|80\|shop\.cka\.local\|" <<<"$LISTENERS"'
check "Listener 'https': HTTPS 443, shop.cka.local, Terminate, Secret shop-tls" \
  'grep -Eq "^https\|HTTPS\|443\|shop\.cka\.local\|(Terminate)?\|(.* )?shop-tls( |$)" <<<"$LISTENERS"'

# ----------------------------------------------------------------- shop-route
parents() { kget '{range .spec.parentRefs[*]}{.name}/{.sectionName} {end}' -n "$NS" httproute "$1" | sed 's/ *$//'; }
check_eq "shop-route attached only to shop-gw listener https" "$(parents shop-route)" "shop-gw/https"
check_eq "shop-route hostname shop.cka.local" "$(kget '{.spec.hostnames[*]}' -n "$NS" httproute shop-route)" "shop.cka.local"
RULES=$(kget '{range .spec.rules[*]}{.matches[0].path.type} {.matches[0].path.value} {range .backendRefs[*]}{.name}:{.port} {end}{"\n"}{end}' -n "$NS" httproute shop-route | sed 's/ *$//')
check "shop-route: PathPrefix /cart -> cart:80" 'grep -qx "PathPrefix /cart cart:80" <<<"$RULES"'
check "shop-route: PathPrefix /     -> web:80"  'grep -qx "PathPrefix / web:80" <<<"$RULES"'

# ----------------------------------------------------------------- shop-redirect
check_eq "shop-redirect attached only to shop-gw listener http" "$(parents shop-redirect)" "shop-gw/http"
check_eq "shop-redirect hostname shop.cka.local" "$(kget '{.spec.hostnames[*]}' -n "$NS" httproute shop-redirect)" "shop.cka.local"
FILTERS=$(kget '{range .spec.rules[*].filters[*]}{.type}|{.requestRedirect.scheme}|{.requestRedirect.statusCode}{"\n"}{end}' -n "$NS" httproute shop-redirect)
check "shop-redirect: RequestRedirect to scheme https, status 301" 'grep -qx "RequestRedirect|https|301" <<<"$FILTERS"'

# ----------------------------------------------------------------- cleanup
check "Ingress shop has been deleted (and shop-gw exists)" '! exists -n "$NS" ingress shop && exists -n "$NS" gateway shop-gw'
check "Services web, cart and Secret shop-tls still exist" \
  'exists -n "$NS" svc web && exists -n "$NS" svc cart && exists -n "$NS" secret shop-tls'

# ----------------------------------------------------------------- controller-dependent checks
cond() { kget "{.status.conditions[?(@.type==\"$1\")].status}" -n "$NS" gateway shop-gw; }
route_cond() { kget "{.status.parents[0].conditions[?(@.type==\"$2\")].status}" -n "$NS" httproute "$1"; }
if [[ "$(cond Accepted)" == True ]]; then
  check_eq "shop-route Accepted by shop-gw"      "$(route_cond shop-route Accepted)" "True"
  check_eq "shop-route ResolvedRefs (services)" "$(route_cond shop-route ResolvedRefs)" "True"
  check_eq "shop-redirect Accepted by shop-gw"   "$(route_cond shop-redirect Accepted)" "True"
  ADDR=$(kget '{.status.addresses[0].value}' -n "$NS" gateway shop-gw)
  if [[ "$(cond Programmed)" == True && -n "$ADDR" ]]; then
    [[ "$ADDR" == *:* ]] && ADDR="[$ADDR]"
    # wget prints the response headers (-S) and then fails to follow the redirect: we only grep them
    check "LIVE: http://$ADDR/cart (Host shop.cka.local) -> 301 to https://shop.cka.local/cart" \
      probe_pod "$NS" "" sh -c "out=\$(wget -S -O /dev/null -T 5 --header 'Host: shop.cka.local' http://$ADDR/cart 2>&1);
        echo \"\$out\" | grep -q ' 301' && echo \"\$out\" | grep -qiE 'location: *https://shop\.cka\.local(:443)?/cart'"
  else
    echo "  ${DIM}(Gateway accepted but not programmed / no address yet: live redirect check skipped)${NC}"
  fi
else
  echo "  ${DIM}(GatewayClass ${GC:-?} has no running controller (Gateway not Accepted): spec checks only."
  echo "   For live checks install one: cluster/addons.sh envoy-gateway, then restart the lab)${NC}"
fi

summary
