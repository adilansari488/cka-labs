#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
NS=cka-20
IC=$(lab_state_get INGRESSCLASS); IC=${IC:-nginx}

# ----------------------------------------------------------------- Secret
check_eq "Secret app-tls is type kubernetes.io/tls" "$(kget '{.type}' -n "$NS" secret app-tls)" "kubernetes.io/tls"
check "Secret app-tls contains apps.crt / apps.key" \
  'kget "{.data.tls\.crt}" -n "$NS" secret app-tls | base64 -d | cmp -s - "$LAB_WORK/apps.crt" &&
   kget "{.data.tls\.key}" -n "$NS" secret app-tls | base64 -d | cmp -s - "$LAB_WORK/apps.key"'

# ----------------------------------------------------------------- Ingress
check_eq "Ingress apps ingressClassName" "$(kget '{.spec.ingressClassName}' -n "$NS" ingress apps)" "$IC"
check_eq "Ingress apps rewrite-target annotation is /" \
  "$(kget '{.metadata.annotations.nginx\.ingress\.kubernetes\.io/rewrite-target}' -n "$NS" ingress apps)" "/"
TLS=$(kget '{range .spec.tls[*]}{.secretName}:{.hosts[*]}{"\n"}{end}' -n "$NS" ingress apps)
check "Ingress TLS: apps.cka.local uses Secret app-tls" 'grep -Eq "^app-tls:(.* )?apps\.cka\.local( |$)" <<<"$TLS"'
# one line per rule: "<host> <path>,<type>,<svc>:<port> ..."
RULES=$(kget '{range .spec.rules[*]}{.host}{" "}{range .http.paths[*]}{.path},{.pathType},{.backend.service.name}:{.backend.service.port.number} {end}{"\n"}{end}' -n "$NS" ingress apps)
check "Rule apps.cka.local /app1 (Prefix) -> app1:80" \
  'grep -Eq "^apps\.cka\.local( .*)? /app1,Prefix,app1:80( |$)" <<<"$RULES"'
check "Rule apps.cka.local /app2 (Exact) -> app2:80" \
  'grep -Eq "^apps\.cka\.local( .*)? /app2,Exact,app2:80( |$)" <<<"$RULES"'
check_eq "Default backend is app1:80" \
  "$(kget '{.spec.defaultBackend.service.name}:{.spec.defaultBackend.service.port.number}' -n "$NS" ingress apps)" "app1:80"

# ----------------------------------------------------------------- live (only with ingress-nginx serving this class)
ADDR=$(kget '{.status.loadBalancer.ingress[0].ip}{.status.loadBalancer.ingress[0].hostname}' -n "$NS" ingress apps)
CTRL=$(kget '{.spec.controller}' ingressclass "$IC")
CIP=$(kubectl get svc -A -l app.kubernetes.io/name=ingress-nginx,app.kubernetes.io/component=controller \
        -o jsonpath='{range .items[*]}{.metadata.name} {.spec.clusterIP}{"\n"}{end}' 2>/dev/null |
      awk '$1 !~ /-admission$/ && $2 != "None" {print $2; exit}')
if [[ -n "$ADDR" && "$CTRL" == k8s.io/ingress-nginx && -n "$CIP" ]]; then
  [[ "$CIP" == *:* ]] && CIP="[$CIP]"
  # HTTPS because ingress-nginx redirects HTTP to HTTPS for hosts with TLS
  get() { probe_pod "$NS" "" sh -c "wget -q -O - -T 5 --no-check-certificate --header 'Host: apps.cka.local' https://$CIP$1 | grep -qi '$2'"; }
  check "LIVE: https://apps.cka.local/app1 -> app1 (nginx)" get /app1 nginx
  check "LIVE: https://apps.cka.local/app2 -> app2 (httpd)" get /app2 'it works'
else
  echo "  ${DIM}(No ingress-nginx controller has picked up this Ingress (no address): spec checks only."
  echo "   For live checks: cluster/addons.sh ingress-nginx)${NC}"
fi

summary
