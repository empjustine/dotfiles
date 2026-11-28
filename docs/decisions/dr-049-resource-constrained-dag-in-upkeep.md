---
id: dr-049
type: decision-log
status: active
title: "DR-049 — A resource-constrained DAG replaces `wait` barriers in upkeep"
parent: index
decided: "2026-11-22"
references: [dr-051]
---

# DR-049 — A resource-constrained DAG replaces `wait` barriers in upkeep

**Status:** Accepted (applied) · **Decided:** 2026-11-22.

- **Context:** `-upkeep-everything.sh` used two global `wait` barriers, while
  several of its children spawned their own concurrency. Exit statuses were
  swallowed by the trailing `sleep 29`, and there was no way to say "one disk
  job, two network jobs at a time" or to separate a tool's download phase
  from its disk phase.
- **Decision:** `config/upkeep/jobs.json` declares leaf jobs with dependencies,
  resource demands, timeouts and retries. `bin/upkeep-everything-2.py` sorts
  the graph, starts a ready job only when every resource token is free, and
  releases tokens when `bin/upkeep-run-one` writes its `.done` file. Each job
  is a `bgtmux` window when that profile is available, otherwise a local
  subprocess; `plan`, `run NAME`, `--local`, `--hold` and `--retry-delay` cover
  inspection, selection and testing. `rpm-ostree` is split into
  `update --download-only` (net) → `update --cache-only` (disk) → cleanup;
  Homebrew into update → upgrade → clean; flatpak into per-scope update →
  clean; each Termux host into `pkg autoclean` → `pkg update -y` →
  `pkg upgrade --assume-yes`; each Oracle host into services → swap → dnf →
  reapply → network → containers via `bin/oracle-step`. The old scripts stay
  in the checkout as rollback material.
- **Consequences:** concurrency is a property of declared resources, not of
  shell shape; a failure skips its descendants instead of being hidden by a
  `wait`, and retries/timeouts are explicit. The manifest is trusted input
  executed through `sh -c`. Resource tokens are local to one allocator run —
  two concurrent `upkeep-everything-2.py` invocations do not coordinate; a
  follow-up can add a run-level lock if that becomes a problem.

## Amendments

- **2026-11-22.** Capacities retuned — only the four host
  tokens stay at 1; `disk`, `net` and `extdisk` are 2. The `podman-build` leaf
  is now `podman-pull` → `podman-build`, followed by the `extdisk` chain
  `syncthing` → `transmission`. Remote Termux and Oracle jobs no longer claim
  local `net` or `remote-disk`: their per-host token is the only constraint.
  The two fast VPN steps (`warp-off`, `globalping-stop`) declare no resources.

- **2026-11-23, DR-051.** The string commands, local host aliases
  and immediate retry policy described here are superseded by DR-051. The DAG
  with weighted resource tokens remains the scheduler model.

