# CKA Practice Labs

32 hands-on labs covering the current CKA curriculum (2025+ revision). Each lab builds a
real scenario on your cluster. You solve it with `kubectl` (plus SSH where needed), and
an automated checker grades your work.

```
./cka list                 # all labs, status, and which ones can run on this cluster
./cka env                  # detected environment, node access, add-ons
./cka start 05             # build the scenario and print the task
./cka task 05              # print the task again
./cka check 05             # grade your work: PASS/FAIL per item + score
./cka solution 05          # reference solution
./cka reset 05             # clean up (or: ./cka reset all)
./cka progress             # passed labs per domain
```

`<lab>` can be a number (`5`, `05`) or part of the name (`helm`).

---

## 1. Requirements (on the machine where you run `./cka`)

- `bash` ≥ 4, `kubectl` configured for the target cluster, `jq`
- `openssl` (labs 01, 18–20), `helm` (lab 05)
- kind: `docker` (node-level labs use `docker exec`)
- kubeadm VMs: SSH key access to the nodes and **passwordless sudo** on the nodes

## 2. Supported environments

The runner detects your environment automatically (`./cka env`). To override it:
`export CKA_ENV=kind|kubeadm|managed`.

| Environment | How it is detected | Node-level labs (🖥) |
|---|---|---|
| **kind** | node providerID `kind://` | yes, via `docker exec <node>` |
| **kubeadm** (cloud/local VMs) | `kube-apiserver` static pods in `kube-system` | yes, via `ssh <node> sudo` (or local sudo if you run on the node) |
| **managed** (EKS/GKE/AKS) | anything else | **skipped** (no node or control-plane access) |

### kind (laptop)
```bash
kind create cluster --name cka --config cluster/kind-config.yaml
cluster/addons.sh recommended          # metrics-server + Gateway API CRDs
./cka env
```
> NetworkPolicy: kindnet enforces it from kind v0.24. On older versions use
> `cluster/kind-config-calico.yaml` + `cluster/addons.sh calico`.

### kubeadm VMs
Run `./cka` on the control-plane node, or on any machine with kubectl access plus SSH to the nodes.
If node names don't resolve as SSH hosts, map them:
```bash
mkdir -p ~/.cka-labs
cat > ~/.cka-labs/hosts <<EOF
controlplane  ubuntu@10.0.1.10
worker-1      ubuntu@10.0.1.11
worker-2      ubuntu@10.0.1.12
EOF
# or simply: export CKA_SSH_USER=ubuntu
cluster/addons.sh recommended          # also installs local-path-provisioner if there's no default StorageClass
./cka env                              # shows ✔/✘ node reachability
```

### EKS / managed
```bash
cluster/addons.sh metrics-server gateway-api
./cka list                             # node-level labs show "SKIP"
```

## 3. Optional add-ons (`cluster/addons.sh`)

| Add-on | Used by |
|---|---|
| `metrics-server` | 11 (HPA), 32 (`kubectl top`) |
| `gateway-api` (CRDs) | 18, 19. Setup installs the CRDs automatically if they're missing |
| `envoy-gateway` (needs helm) | 18, 19: a real controller, which adds live checks |
| `ingress-nginx` | 20: live checks (optional) |
| `local-path` | storage labs on clusters without a default StorageClass |
| `calico` | NetworkPolicy enforcement where the CNI doesn't provide it |

Labs never *require* a Gateway or Ingress controller. Without one they check the resource
specs, and with one they also run live traffic checks.

## 4. Labs

🖥 = needs node access (kind/kubeadm) · ⚙ = kubeadm only

| # | Domain | Lab |
|---|---|---|
| 01 | Cluster Architecture | RBAC: user certificate via CSR + Role/RoleBinding + kubeconfig |
| 02 | Cluster Architecture | ServiceAccount + ClusterRole bound namespace-wide |
| 03 | Cluster Architecture | 🖥 etcd backup & restore |
| 04 | Cluster Architecture | ⚙ kubeadm control-plane upgrade |
| 05 | Cluster Architecture | Helm install / upgrade / rollback / template |
| 06 | Cluster Architecture | Kustomize overlays |
| 07 | Cluster Architecture | CRDs & custom resources |
| 08 | Cluster Architecture | 🖥 Static pod on a worker |
| 09 | Workloads & Scheduling | Deployment rolling update & rollback |
| 10 | Workloads & Scheduling | ConfigMaps & Secrets (env, volumes, immutable) |
| 11 | Workloads & Scheduling | HorizontalPodAutoscaler (autoscaling/v2, behavior) |
| 12 | Workloads & Scheduling | Requests/limits, LimitRange, ResourceQuota |
| 13 | Workloads & Scheduling | Taints, tolerations, node/pod (anti-)affinity |
| 14 | Workloads & Scheduling | PriorityClass |
| 15 | Workloads & Scheduling | Init containers + native sidecars |
| 16 | Services & Networking | Services: ClusterIP / NodePort / named ports |
| 17 | Services & Networking | NetworkPolicy (choose the right one + default deny) |
| 18 | Services & Networking | Gateway API: Gateway + HTTPRoute (TLS, paths, weights) |
| 19 | Services & Networking | Migrate Ingress → Gateway API |
| 20 | Services & Networking | Ingress with TLS and path types |
| 21 | Services & Networking | CoreDNS troubleshooting & customization |
| 22 | Services & Networking | Headless Service + StatefulSet DNS |
| 23 | Storage | Static PV / PVC binding |
| 24 | Storage | StorageClass, dynamic provisioning, default class |
| 25 | Storage | StatefulSet volumeClaimTemplates + PVC retention |
| 26 | Storage | Troubleshoot PV/PVC binding (Pending, Released) |
| 27 | Troubleshooting | CrashLoopBackOff / config errors / OOMKilled |
| 28 | Troubleshooting | Pending pods (resources, selectors, taints, PVC) |
| 29 | Troubleshooting | Broken Service / endpoints / readiness |
| 30 | Troubleshooting | 🖥 Broken kubelet on a worker node |
| 31 | Troubleshooting | 🖥 Broken kube-scheduler static pod |
| 32 | Troubleshooting | Logs, events & resource metrics |

## 5. Tips for exam-style practice

- Use only `kubectl`, `kubernetes.io/docs`, `helm` and `gateway-api.sigs.k8s.io`, just like in the exam.
- Respect the suggested time shown by `./cka start` and `./cka check`.
- Set up an alias and a dry-run shortcut: `alias k=kubectl; export do="--dry-run=client -o yaml"`.
- Run `./cka check` as often as you like. It only reads state, apart from short-lived probe pods.
- `./cka start` always resets the lab first, so you can retry any lab from scratch.

## 6. How it works / adding your own labs

```
labs/NN-name/
  meta          TITLE, DOMAIN, REQUIRES (none|node|kubeadm|<cmd>), NAMESPACES, TIME, DIFFICULTY
  setup.sh      builds the scenario (may store values with lab_state_set KEY VALUE)
  task.md       task text; {{KEY}} and {{WORK}} placeholders are filled from lab state
  check.sh      check / check_eq / check_contains ... then `summary`
  solution.md   reference solution
  reset.sh      optional: clean cluster-scoped/node changes (NAMESPACES are deleted automatically)
```
Helpers live in `lib/common.sh`. `node_exec <node> '<script>'` runs a script as root on any
node: through `docker exec` on kind, or through SSH or local sudo on kubeadm.

State: `~/.cka-labs/` (progress, per-lab state, ssh hosts) · scratch files: `~/cka-work/<lab>/`.

> ⚠ Labs 03, 04, 21, 30 and 31 modify control-plane, node or cluster-wide components.
> Use a practice cluster, not one that matters. Their `reset` restores the original state
> where that's possible (04, the upgrade, can't be undone).
