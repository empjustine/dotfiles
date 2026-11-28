---
id: dr-051
type: decision-log
status: active
title: "DR-051 — The upkeep allocator gets structured jobs, explicit hosts and FIFO retries"
parent: index
decided: "2026-11-23"
references: [dr-049, dr-052]
---

# DR-051 — The upkeep allocator gets structured jobs, explicit hosts and FIFO retries

**Status:** Accepted (applied) · **Decided:** 2026-11-23.

- **Context:** DR-049 replaced the shell's `wait` barriers with a DAG, but its
  manifest still stored whole commands as shell strings, used local aliases
  such as `host:moto` next to commands naming `_moto_x4._termux`, and retried a
  failed job before other jobs waiting on the same resources. A failed parent
  with a pending child could also make the scheduler report a false deadlock
  before the retry delay elapsed. The Oracle split was half-done: the new jobs
  called `bin/oracle-step`, while the monolith stayed live in the old script.
  The pane hold was recorded before the hold finished, and the marker
  directory lived on persistent state with no cleanup on the stuck path.
- **Decision:** `config/upkeep/jobs.json` now declares `argv` arrays, never
  shell command strings. String fields use a tiny substitution language:
  `${NAME}` from a fixed env/builtin map, `$$` for a literal dollar, and a hard
  error for any other `$`. A bare `~` is an ordinary character. Entries may
  carry `hosts: [...]`, which fans the entry out into one concrete job per
  full SSH host; `${host}` is expanded in `name` and `after` so each host keeps
  its own chain. `host:` tokens are derived from the full SSH host, not from a
  second alias vocabulary. Resources are weighted (`{"extdisk": 2}`);
  `transmission` has no dependency and consumes both `extdisk` tokens while it
  starts. Failures release their tokens, receive a new FIFO ticket plus a
  short retry delay, and are considered only after jobs already queued on
  their resources; descendants are skipped only after retries are exhausted.
  Jobs with `host` are executed by the updater itself via `ssh -o BatchMode=yes
  -- <host> <shlex.join(argv)>`; jobs with `script` pipe a local POSIX script
  to `ssh <host> sh -s -- ...`. Composite Oracle steps live in
  `bin/upkeep-remote/`, the one local composite build lives in
  `bin/upkeep-local/`, and neither `bin/oracle-step` nor the old monolith is
  part of the new flow. Port 3322 setup is deprecated and is not carried over.
  Run markers move to `$XDG_RUNTIME_DIR/bgterm/run-*` with a state-home
  fallback; tmux panes are tracked by window ID, not by truncated name.
- **Consequences:** the manifest is data, not a shell program; quoting and
  word-splitting problems disappear, and `plan` can validate every reference
  before anything starts. Full SSH targets in the manifest must match
  `~/.ssh/config`. `~` in a path is literal — use `${HOME}` when home is
  meant. Retries can no longer starve ready jobs or falsely deadlock a graph.
  Local globalping-probe needs interactive sudo, so `warp-up`/`warp-down` stay
  manual helpers: automatic `warp-off` only disconnects, the old
  `globalping-stop` leaf is gone from the DAG, and neither gates transmission
  or syncthing. The old scripts remain as rollback material and
  keep their existing noise until removed.

## Amendments

- **2026-11-23.** Journald gives a bounded per-UID user journal
  (`Storage=volatile` plus `RuntimeMaxUse` for a RAM ring) and a per-unit
  *view* via `journalctl --user -u`, but no per-user-unit storage buffer;
  `LogNamespace=` is system-manager-only. Moving jobs to transient
  `systemd-run --user` units with journal-follow panes remains an attractive
  follow-up, but it needs host-level journald policy and is not applied here.

- **2026-11-23, DR-052.** The systemd executor and journal
  follower are now applied. The marker runner is a fallback, and scripts are
  embedded with `sh -c` rather than piped to `sh -s`.

