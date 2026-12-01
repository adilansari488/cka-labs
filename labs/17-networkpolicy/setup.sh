#!/usr/bin/env bash
source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
FE=cka-17-frontend BE=cka-17-backend OT=cka-17-other

ensure_ns "$FE" "$BE" "$OT"
for ns in "$FE" "$BE" "$OT"; do kubectl -n "$ns" delete networkpolicy --all >/dev/null 2>&1; done

kubectl apply -f - >/dev/null <<YAML || die "could not create lab workloads"
apiVersion: v1
kind: Pod
metadata:
  name: frontend
  namespace: $FE
  labels: {app: frontend}
spec:
  containers:
  - name: main
    image: $IMG_BUSYBOX
    command: ["sh", "-c", "sleep 1d"]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: $BE
  labels: {app: api}
spec:
  replicas: 2
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
      - name: nginx
        image: $IMG_NGINX
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: api
  namespace: $BE
spec:
  selector: {app: api}
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: v1
kind: Pod
metadata:
  name: tester
  namespace: $OT
  labels: {app: tester}
spec:
  containers:
  - name: main
    image: $IMG_BUSYBOX
    command: ["sh", "-c", "sleep 1d"]
---
apiVersion: v1
kind: Pod
metadata:
  name: other-web
  namespace: $OT
  labels: {app: other-web}
spec:
  containers:
  - name: nginx
    image: $IMG_NGINX
    ports:
    - containerPort: 80
YAML

# ----------------------------------------------------------------- candidate policies
# Three candidates, shuffled into netpol-1..3.yaml. Only one is correct least-privilege.
policy() { # <name> <variant>
  local name=$1
  cat <<YAML
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: $name
  namespace: $BE
spec:
  podSelector:
    matchLabels:
      app: api
  policyTypes:
  - Ingress
  ingress:
YAML
  case "$2" in
    permissive) cat <<'YAML' ;;
  - from:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: cka-17-frontend
    - podSelector:
        matchLabels:
          app: frontend
YAML
    broken) cat <<'YAML' ;;
  - from:
    - namespaceSelector:
        matchLabels:
          name: cka-17-frontend
      podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 80
YAML
    correct) cat <<'YAML' ;;
  - from:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: cka-17-frontend
      podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 80
YAML
  esac
}

variants=(permissive broken correct)
for ((i = ${#variants[@]} - 1; i > 0; i--)); do   # Fisher-Yates shuffle
  j=$((RANDOM % (i + 1))); tmp=${variants[i]}; variants[i]=${variants[j]}; variants[j]=$tmp
done

D="$LAB_WORK/policies"
rm -rf "$D"; mkdir -p "$D"
wrong=""
for i in 1 2 3; do
  v=${variants[i-1]}
  policy "api-ingress-$i" "$v" >"$D/netpol-$i.yaml"
  if [[ "$v" == correct ]]; then
    lab_state_set CORRECT "api-ingress-$i"
    lab_state_set CORRECT_FILE "netpol-$i.yaml"
  else
    wrong+="api-ingress-$i "
  fi
done
lab_state_set WRONG "${wrong% }"

kubectl -n "$BE" rollout status deploy/api --timeout=120s >/dev/null || die "Deployment api not ready"
wait_pods_ready "$FE" app=frontend 120 || die "frontend pod not ready"
wait_pods_ready "$OT" app=tester 120 || die "tester pod not ready"
wait_pods_ready "$OT" app=other-web 120 || die "other-web pod not ready"
