# CKA Practice Labs: Free Hands-On Labs for the Certified Kubernetes Administrator Exam

> **32 free, auto-graded labs for the CKA (Certified Kubernetes Administrator) exam, following the latest curriculum.** Run them on your own Kubernetes cluster: **kind** on a laptop, **kubeadm** on cloud VMs, or managed **AWS EKS**. Each lab builds a real broken or incomplete scenario, you fix it with `kubectl`, and a checker grades your work item by item, the way the real exam does.

![CKA](https://img.shields.io/badge/CKA-updated%20curriculum-326CE5?logo=kubernetes&logoColor=white)
![Labs](https://img.shields.io/badge/labs-32-success)
![Auto-graded](https://img.shields.io/badge/auto--graded-yes-brightgreen)
![Platforms](https://img.shields.io/badge/runs%20on-kind%20%7C%20kubeadm%20%7C%20EKS-informational)
![Bash](https://img.shields.io/badge/made%20with-bash-4EAA25?logo=gnubash&logoColor=white)

**Topics covered:** etcd backup and restore · kubeadm cluster upgrade · RBAC · Helm · Kustomize · CRDs · Gateway API · NetworkPolicy · Ingress · CoreDNS · StorageClass/PV/PVC · HPA · PriorityClass · native sidecars · troubleshooting kubelet, control plane, pods and Services.

---

## Table of contents

- [Why these labs?](#why-these-labs)
- [Quick start (5 minutes)](#quick-start-5-minutes)
- [CKA exam domains and lab coverage](#cka-exam-domains-and-lab-coverage)
- [Full lab list](#full-lab-list)
- [Supported environments: kind, kubeadm, EKS](#supported-environments-kind-kubeadm-eks)
- [Commands](#commands)
- [Optional add-ons](#optional-add-ons)
- [CKA exam tips](#cka-exam-tips)
- [FAQ](#faq)
- [How it works / write your own lab](#how-it-works--write-your-own-lab)
- [Contributing](#contributing)
- [Disclaimer](#disclaimer)

---

## Why these labs?

Most CKA study material is reading or multiple-choice. The CKA is a **performance-based exam**: you get a terminal and a set of tasks. These labs reproduce that format.

- **Real scenarios.** Each lab breaks or prepares something on your cluster: a crashed scheduler, a NotReady node, a broken Service, a PVC stuck Pending.
- **Automatic grading.** `./cka check <lab>` verifies the live cluster state, not your YAML files. It also tests real traffic, DNS and RBAC permissions where possible.
- **Exam-level difficulty.** Tasks are written in the style of the real exam, including the newer topics added in the **February 2025 curriculum update** (Gateway API, Helm, Kustomize, CRDs, native sidecars, PriorityClass).
- **Repeatable.** `./cka start` always resets a lab first, so you can retry it until it's muscle memory.
- **Free and local.** No subscription and no time-limited sessions. It's just bash and `kubectl` on a cluster you control.
- **Reference solutions.** Every lab includes the solution, the key lesson, and a link to the official docs.

---

## Quick start (5 minutes)

**Requirements:** `bash` 4+, `kubectl`, `jq`, and a Kubernetes cluster. Lab 01 also needs `openssl`, lab 05 needs `helm`, and kind clusters need `docker`.

```bash
git clone https://github.com/adilansari488/cka-labs.git
cd cka-labs

# Laptop: create a 3-node kind cluster (1 control plane + 2 workers)
kind create cluster --name cka --config cluster/kind-config.yaml
cluster/addons.sh recommended        # metrics-server + Gateway API CRDs (+ storage if missing)

./cka env                            # detect environment, node access and add-ons
./cka list                           # list all 32 labs and your progress
./cka start 1                        # build lab 01 and print the task
./cka check 1                        # grade your work
./cka solution 1                     # show the reference solution
```

Example output of `./cka check`:

```
  ✔ PASS  CSR 'jane' uses signer kube-apiserver-client
  ✔ PASS  CSR 'jane' is Approved
  ✘ FAIL  jane cannot delete pods in cka-01  (got: 'yes', want: 'no')
  ...
  Score: 12/13 (92%)
  Time since start: 9 min (suggested: 10 min)
```

---

## CKA exam domains and lab coverage

The labs follow the official [CNCF CKA curriculum](https://github.com/cncf/curriculum) domain weights:

| CKA exam domain | Exam weight | Labs |
|---|---|---|
| Troubleshooting | **30%** | 27, 28, 29, 30, 31, 32 |
| Cluster Architecture, Installation & Configuration | **25%** | 01–08 |
| Services & Networking | **20%** | 16–22 |
| Workloads & Scheduling | **15%** | 09–15 |
| Storage | **10%** | 23–26 |

---

## Full lab list

🖥 = needs node access (kind or kubeadm) · ⚙ = kubeadm clusters only

### Cluster Architecture, Installation & Configuration
| # | Lab | What you practise |
|---|---|---|
| 01 | RBAC: user access via CSR | CertificateSigningRequest, approve a user certificate, Role, RoleBinding, build a kubeconfig |
| 02 | ServiceAccount + ClusterRole | ClusterRole bound per namespace, `kubectl auth can-i`, token automount |
| 03 | 🖥 etcd backup and restore | `etcdctl snapshot save`, `etcdutl snapshot restore`, editing the etcd static pod |
| 04 | ⚙ kubeadm upgrade | `kubeadm upgrade plan/apply`, drain, kubelet/kubectl upgrade, uncordon |
| 05 | Helm | install, upgrade, rollback, `helm template`, `helm get values` |
| 06 | Kustomize | base + overlay, namePrefix, images, configMapGenerator, `kubectl apply -k` |
| 07 | CRDs and custom resources | explore CRDs, `kubectl explain`, write a CRD with validation and printer columns |
| 08 | 🖥 Static pod | find `staticPodPath`, create a static pod on a worker node |

### Workloads & Scheduling
| # | Lab | What you practise |
|---|---|---|
| 09 | Deployment rollout and rollback | RollingUpdate strategy, change-cause, `kubectl rollout undo` |
| 10 | ConfigMaps and Secrets | env, envFrom, projected keys, file modes, immutable ConfigMaps |
| 11 | HorizontalPodAutoscaler | autoscaling/v2, CPU target, scaling `behavior` |
| 12 | ResourceQuota + LimitRange | requests/limits sized so replicas fit inside a quota |
| 13 | Taints, tolerations, affinity | nodeAffinity, podAntiAffinity, NoSchedule taints |
| 14 | PriorityClass | value relative to existing classes, preemption |
| 15 | Init containers + native sidecars | `initContainers` with `restartPolicy: Always` (Kubernetes 1.29+) |

### Services & Networking
| # | Lab | What you practise |
|---|---|---|
| 16 | Services | ClusterIP, NodePort, named target ports, `kubectl expose`, EndpointSlices |
| 17 | NetworkPolicy | choose the least-permissive policy, default deny ingress/egress, DNS egress |
| 18 | Gateway API | Gateway, HTTPRoute, TLS termination, path matching, weighted canary |
| 19 | Ingress → Gateway API migration | translate an Ingress to Gateway + HTTPRoute, HTTP→HTTPS redirect |
| 20 | Ingress | TLS secret, pathType Prefix/Exact, default backend, annotations |
| 21 | CoreDNS | fix broken cluster DNS, edit the Corefile, `hosts` plugin |
| 22 | Headless Service + StatefulSet | stable pod DNS names, headless lookups |

### Storage
| # | Lab | What you practise |
|---|---|---|
| 23 | Static PV and PVC | hostPath PV, node affinity, binding, read-only mounts |
| 24 | StorageClass and dynamic provisioning | default StorageClass, WaitForFirstConsumer, Retain, volume expansion |
| 25 | StatefulSet volumeClaimTemplates | per-pod PVCs, `persistentVolumeClaimRetentionPolicy` |
| 26 | Troubleshoot PVC Pending | access mode / size / class mismatch, re-binding a Released PV |

### Troubleshooting
| # | Lab | What you practise |
|---|---|---|
| 27 | CrashLoopBackOff | CreateContainerConfigError, wrong command, liveness probe, OOMKilled |
| 28 | Pending pods | insufficient CPU, nodeSelector, taints, missing PVC |
| 29 | Services without endpoints | selector mismatch, targetPort, readiness probe |
| 30 | 🖥 Worker node NotReady | kubelet stopped/disabled, broken kubelet config, `journalctl`, `systemctl` |
| 31 | 🖥 Broken kube-scheduler | static pod manifest errors, `crictl`, control-plane logs |
| 32 | Monitoring and logs | `kubectl top`, multi-container logs, `--previous` logs, events |

---

## Supported environments: kind, kubeadm, EKS

The runner detects the environment automatically. To override it, run `export CKA_ENV=kind|kubeadm|managed`.

| Environment | Detected by | Node-level labs (🖥) |
|---|---|---|
| **kind** (laptop / WSL2 / macOS) | node providerID `kind://` | ✅ through `docker exec` |
| **kubeadm** (cloud or local VMs) | `kube-apiserver` static pods | ✅ through `container exec` (kiac / Apple containers), `docker exec` (kubeadm-in-docker), `ssh <node> sudo`, or local sudo when run on the node |
| **Managed** (AWS EKS, GKE, AKS) | anything else | ⏭ skipped automatically (no node access) |

### kubeadm on cloud VMs (AWS EC2, GCP, Azure, Hetzner…)

Run `./cka` on the control-plane node, or on any machine with `kubectl` access plus SSH to the nodes. The nodes need passwordless `sudo`. If node names aren't resolvable SSH hosts, map them:

```bash
mkdir -p ~/.cka-labs
cat > ~/.cka-labs/hosts <<EOF
controlplane  ubuntu@10.0.1.10
worker-1      ubuntu@10.0.1.11
worker-2      ubuntu@10.0.1.12
EOF
# or: export CKA_SSH_USER=ubuntu
./cka env        # shows ✔/✘ reachability for every node
```

### kubeadm on a Mac with kiac (Apple containers)

Clusters created with kiac run each node as an Apple container. The runner detects this automatically: if a running container with the node's name exists (`container inspect <node>`), node-level labs use `container exec -i <node> bash`. No SSH setup is needed.

To force a transport for every node, set `export CKA_NODE_TRANSPORT=apple|docker|ssh|local`.

### AWS EKS

```bash
cluster/addons.sh metrics-server gateway-api
./cka list       # node-level labs show "SKIP"
```

> 💸 On EKS, the storage labs create real EBS volumes, and Gateway controllers can create load balancers. Run `./cka reset <lab>` when you're done.

---

## Commands

| Command | Description |
|---|---|
| `./cka list` | All labs with domain, status (PASS/FAIL/started) and requirements |
| `./cka env` | Detected environment, nodes, node access, add-ons |
| `./cka start <lab>` | Reset, build the scenario and print the task |
| `./cka task <lab>` | Print the task again |
| `./cka check <lab>` | Grade the lab: PASS/FAIL per item, score and time taken |
| `./cka solution <lab>` | Reference solution with explanation |
| `./cka reset <lab\|all>` | Clean up one lab or every started lab |
| `./cka progress` | Passed labs per CKA domain |

`<lab>` can be a number (`5`, `05`) or part of the name (`helm`, `etcd`).

---

## Optional add-ons

`cluster/addons.sh <name>` installs optional components:

| Add-on | Used by |
|---|---|
| `metrics-server` | 11 (HPA), 32 (`kubectl top`) |
| `gateway-api` | 18, 19 (setup also installs the CRDs automatically if they're missing) |
| `envoy-gateway` | 18, 19: a real Gateway controller, which adds live traffic checks (needs helm) |
| `ingress-nginx` | 20: live Ingress checks |
| `local-path` | Storage labs on clusters without a default StorageClass |
| `calico` | NetworkPolicy enforcement if your CNI doesn't provide it |
| `recommended` | metrics-server + Gateway API CRDs (+ local-path if needed) |

The labs never *require* an Ingress or Gateway controller. Without one, they validate the resource specs. With one, they also send real traffic.

---

## CKA exam tips

- Use only what the exam allows: `kubectl`, [kubernetes.io/docs](https://kubernetes.io/docs/), [helm.sh/docs](https://helm.sh/docs/) and [gateway-api.sigs.k8s.io](https://gateway-api.sigs.k8s.io/).
- Set up shortcuts first: `alias k=kubectl` and `export do="--dry-run=client -o yaml"`.
- Generate YAML imperatively (`k create deploy x --image=nginx $do > x.yaml`), then edit it.
- Troubleshooting is 30% of the exam. Practise labs 27–32 until you can find the root cause quickly.
- For node problems, check `systemctl status kubelet`, `journalctl -u kubelet`, `crictl ps -a`, and the manifests in `/etc/kubernetes/manifests/`.
- Keep an eye on the clock: `./cka check` shows how long you took against the suggested time.

---

## FAQ

**What is the CKA exam?**
The Certified Kubernetes Administrator (CKA) is a hands-on, performance-based certification from the Cloud Native Computing Foundation (CNCF) and The Linux Foundation. Candidates solve real tasks on live Kubernetes clusters from the command line, within 2 hours.

**What changed in the CKA curriculum in 2025?**
The February 2025 update added or emphasised the Gateway API, Helm, Kustomize, CRDs and operators, extension interfaces (CNI, CSI, CRI), native sidecar containers, PriorityClass, workload autoscaling and dynamic volume provisioning. Troubleshooting stays the largest domain at 30%. All of these are covered here.

**Are these labs free?**
Yes. They are open source and run on your own cluster: a free local kind cluster, your own VMs, or a cloud account.

**Can I practise for the CKA on a laptop?**
Yes. Use [kind](https://kind.sigs.k8s.io/) with the included `cluster/kind-config.yaml`. That works for all labs except the kubeadm upgrade (lab 04), including the node-level ones.

**Can I use AWS EKS, GKE or AKS?**
Yes, for every lab that works through the Kubernetes API (27 of 32). Managed clusters don't give you control-plane or node access, so etcd, kubeadm, static pod and kubelet labs are skipped automatically.

**How is a lab graded?**
`check.sh` inspects the live cluster: object specs, rollout history, pod placement, RBAC (`kubectl auth can-i`), files on nodes, and real HTTP/DNS traffic from temporary probe pods. Each item shows PASS or FAIL with the actual and expected values.

**Do I need to install an Ingress or Gateway controller?**
No. Without one, the labs check the resource specs. With one (`cluster/addons.sh envoy-gateway` or `ingress-nginx`), they also test live traffic.

**Are these labs safe to run?**
Most labs only touch their own `cka-NN` namespaces. Labs 03, 04, 21, 30 and 31 deliberately break or change the control plane, a node or cluster DNS. Use a practice cluster. `./cka reset` restores the original state, except for the kubeadm upgrade (lab 04), which can't be undone.

**Is this the same as the official exam simulator?**
No. This is an independent, community project that complements other preparation. See the [disclaimer](#disclaimer).

---

## How it works / write your own lab

```
cka                     # the CLI runner (bash)
lib/common.sh           # check helpers, environment detection, node_exec (docker / container exec / ssh)
cluster/                # kind configs + optional add-on installer
labs/NN-name/
  meta                  # TITLE, DOMAIN, REQUIRES (none|node|kubeadm|<cmd>), NAMESPACES, TIME, DIFFICULTY
  setup.sh              # builds the scenario (stores values with lab_state_set KEY VALUE)
  task.md               # task text; {{KEY}} and {{WORK}} placeholders are rendered
  check.sh              # check / check_eq / check_contains ... then `summary`
  solution.md           # reference solution
  reset.sh              # optional cleanup of cluster-scoped or node-level changes
```

- `node_exec <node> '<script>'` runs a script as root on any node: through `docker exec` on kind; on kubeadm through `container exec` (kiac), `docker exec`, SSH, or local sudo.
- State is kept in `~/.cka-labs/` (progress, per-lab state, SSH host map).
- Scratch files go in `~/cka-work/<lab>/`.

> Note: `labs/18-20/static-tls.*` are **throwaway self-signed certificates** for `*.cka.local`. They are used only when `openssl` isn't available, and they aren't secrets.

---

## Contributing

Issues and pull requests are welcome, especially:
- bug reports from different environments (kind, kubeadm versions, EKS/GKE/AKS, different CNIs)
- new exam-style labs (copy an existing `labs/NN-*` folder as a template)
- better checks or alternative solutions

See [CONTRIBUTING.md](CONTRIBUTING.md) for the lab format, guidelines and how to test a lab. AI coding agents should read [AGENTS.md](AGENTS.md).

If this project helps you prepare, please ⭐ **star the repo** so other CKA candidates can find it.

---

## Disclaimer

This is an independent community project and is **not affiliated with, endorsed by, or sponsored by the CNCF or The Linux Foundation**. CKA, Certified Kubernetes Administrator and Kubernetes are trademarks of The Linux Foundation. The labs contain no real exam questions. They are original practice tasks based on the public [CKA curriculum](https://github.com/cncf/curriculum).
