# AGENTS.md

Guidance for AI coding agents working in this repo. Human contributors: see [CONTRIBUTING.md](CONTRIBUTING.md).

## What this is

32 auto-graded CKA exam practice labs, written in plain bash. There is no build step, package manager or test suite. `./cka` is the runner; each lab lives in `labs/NN-name/`.

```
cka                 # CLI runner: list, env, start, task, check, solution, reset, progress
lib/common.sh       # shared helpers, sourced by the runner and every lab script
cluster/            # kind configs + addons.sh (optional cluster components)
labs/NN-name/       # meta, setup.sh, task.md, check.sh, solution.md, [reset.sh]
```

## Safety rules

- **Don't run `./cka start/check/reset` or `cluster/addons.sh` unless the user asks.** They change the live cluster in the current kubectl context. Labs 03, 04, 21, 30 and 31 break the control plane, a node or CoreDNS. Lab 04 (kubeadm upgrade) can't be undone.
- Check `kubectl config current-context` before any cluster command, and confirm it's a practice cluster.
- Don't commit kubeconfigs, keys or `.env` files (see `.gitignore`). The `labs/18-20/static-tls.*` files are intentional throwaway certs.
- Runtime state lives outside the repo, in `~/.cka-labs/` and `~/cka-work/`. Don't create it in the repo.

## How the runner works

- `./cka start` → `run_reset` (runs `reset.sh`, deletes `NAMESPACES`, wipes state) → `setup.sh` → renders `task.md`.
- The runner exports `CKA_ROOT`, `CKA_ENV` (`kind|kubeadm|managed|unknown`), `LAB_ID`, `LAB_DIR`, `LAB_WORK`, `LAB_STATE` to lab scripts.
- `task.md` and `solution.md` placeholders: `{{WORK}}` → `$LAB_WORK`, `{{KEY}}` → values saved with `lab_state_set KEY VALUE`.
- Exit code `3` from a script means "skipped" (`skip` / `require_node_access` / `require_env`). Any other non-zero setup exit is a failure.
- `summary` exits 0 only if every check passed. It must be the last line of `check.sh`.

## Conventions when editing labs

- Start every lab script with `source "${CKA_ROOT:?run this via ./cka}/lib/common.sh"`.
- Reuse the `lib/common.sh` helpers (`kget`, `exists`, `ensure_ns`, `check`, `check_eq`, `check_contains`, `node_exec`, `probe_pod`, `http_check`, `dns_check`, `wait_until`, `die`/`warn`/`info`). Read that file before adding a new helper.
- `setup.sh` must be idempotent and must not hard-code node names, images or versions. Detect them and store them in lab state. Images come from the `IMG_*` variables.
- Checks grade live cluster state and must accept any valid solution. Use one fact per check, and prefer `check_eq` for got/want output.
- `check "desc" 'expr'` with one argument is `eval`'d, and pipes work. With several arguments the command runs directly. Pipefail is off inside `check`.
- Anything outside the lab's `cka-NN` namespaces (node labels, taints, node files, cluster-scoped objects) is undone in `reset.sh`, which should `exit 0`.
- Node access always goes through `node_exec <node> '<script>'` (it handles docker, Apple `container`, SSH and local sudo). Never call `docker exec` or `ssh` directly.
- Keep `meta` `DOMAIN` values to the five exact strings already used. `./cka progress` groups by them.

## When adding or removing a lab

Update `README.md` in the same change. The lab count appears in the intro line, the `labs-NN` badge, the quick start comment, the domain coverage table, the lab tables and the FAQ.

## Verifying changes

- Always: `bash -n` on every changed script, and `shellcheck` if it's installed.
- Static review: every `{{KEY}}` in `task.md`/`solution.md` has a matching `lab_state_set` in `setup.sh`, and every namespace the lab creates is listed in `meta` `NAMESPACES`.
- Live test (only with the user's go-ahead, on a practice cluster): `start` → `check` fails → apply `solution.md` → `check` passes → `start` again → `reset` leaves nothing behind.
