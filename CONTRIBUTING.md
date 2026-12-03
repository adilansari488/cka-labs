# Contributing to CKA Practice Labs

Thanks for helping. Bug reports, new labs, better checks and alternative solutions are all welcome.

## Ways to help

- **Report a bug.** Open an issue with the lab number, the output of `./cka env`, and the full output of the failing `./cka start` / `./cka check`. Mention your environment (kind / kubeadm version / EKS, GKE, AKS) and CNI.
- **Fix a check.** A check that fails a correct solution, or passes a wrong one, is a bug. Say which solution you used.
- **Add a lab.** See [Writing a new lab](#writing-a-new-lab).
- **Improve a solution.** Shorter, more exam-like or alternative approaches are welcome in `solution.md`.

## Development setup

Requirements: `bash` 4+, `kubectl`, `jq`, and a **throwaway** practice cluster. Some labs also need `openssl`, `helm`, or `docker`.

```bash
kind create cluster --name cka --config cluster/kind-config.yaml
cluster/addons.sh recommended
./cka env
```

> ⚠ Labs 03, 04, 21, 30 and 31 deliberately break the control plane, a node or cluster DNS. Never develop against a cluster you care about.

## Writing a new lab

1. Copy an existing lab with a similar shape (e.g. `labs/09-deployment-rollout`) to `labs/NN-short-name/`. `NN` is the next free two-digit number.
2. Fill in the files:

   | File | Purpose |
   |---|---|
   | `meta` | `TITLE`, `DOMAIN` (one of the five CKA domains, spelled exactly as in other labs), `REQUIRES` (`none`, `node`, `kubeadm`, or a command name such as `helm`), `NAMESPACES` (deleted on reset), `TIME` (minutes), `DIFFICULTY` (`easy`/`medium`/`hard`) |
   | `setup.sh` | Builds the scenario. Must be **idempotent**. Save values the task needs with `lab_state_set KEY VALUE` |
   | `task.md` | The task, written like a real exam question. `{{KEY}}` is replaced from lab state, `{{WORK}}` with the scratch dir |
   | `check.sh` | Grades the live cluster with `check`, `check_eq`, `check_contains`, and ends with `summary` |
   | `solution.md` | Reference solution, "Key lessons", and a link to the official docs |
   | `reset.sh` | Optional. Undo anything outside `NAMESPACES` (node labels, taints, node files, cluster-scoped objects). Should exit 0 |

3. Every script starts with:

   ```bash
   #!/usr/bin/env bash
   source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"
   ```

   Use the helpers in [`lib/common.sh`](lib/common.sh) instead of re-implementing them: `ensure_ns`, `kget`, `exists`, `wait_pods_ready`, `wait_until`, `http_check`, `dns_check`, `node_exec`, `first_worker`, `require_node_access`, `require_cmd`, `die`, `warn`, `info`.

4. Update `README.md`: the lab tables, the domain coverage table, and the lab count (title line, badge, quick start, FAQ).

### Lab guidelines

- **Grade cluster state, not YAML files.** Check what a candidate would be graded on: object specs, pod placement, `kubectl auth can-i`, real traffic.
- **One fact per check**, with a description that says what is expected. Prefer `check_eq` so failures show `got` / `want`.
- **Accept every valid solution.** Don't depend on resource names, field order or tools the task didn't specify.
- **Don't hard-code values from the environment** (node names, images, versions). Detect them in `setup.sh` and store them with `lab_state_set`. Use `IMG_*` variables for images.
- **Stay inside your namespaces** (`cka-NN`). Anything cluster-scoped or node-level must be cleaned up by `reset.sh`.
- **Node-level labs** use `node_exec` so they work on kind, kubeadm over SSH, and kiac. Add `REQUIRES="node"` and call `require_node_access` in `setup.sh`.
- Don't commit secrets. The only certificates in the repo are the throwaway `static-tls.*` files for `*.cka.local`.

## Testing your change

Run the full cycle on a fresh cluster, ideally kind **and** one other environment:

```bash
./cka start NN     # setup succeeds, task renders with no leftover {{...}}
./cka check NN     # an untouched lab FAILS
# apply solution.md
./cka check NN     # now PASSES 100%
./cka start NN     # running setup again works (idempotent)
./cka reset NN     # leaves no namespaces, labels, taints or node changes behind
```

If `shellcheck` is available, run it on the scripts you changed.

## Pull requests

- Keep each PR focused: one lab, or one fix.
- Describe what you changed and which environments you tested on.
- Don't include real exam questions. Labs must be original tasks based on the public [CKA curriculum](https://github.com/cncf/curriculum).
