---
id: dr-052
type: decision-log
status: active
title: "DR-052 — Transient user units and journal followers become composable modules"
parent: index
decided: "2026-11-23"
references: [dr-051]
---

# DR-052 — Transient user units and journal followers become composable modules

**Status:** Accepted (applied) · **Decided:** 2026-11-23.

- **Context:** DR-051 left the systemd migration deferred: journald gives a
  bounded per-UID journal and a per-unit *view*, but no per-user-unit storage
  buffer (`LogNamespace=` is system-manager-only). The allocator still had one
  monolithic path, and `bin/upkeep-run-one` parsed its own options by hand.
  Piping a script to `ssh host sh -s` also needed `systemd-run --pipe`,
  which would take the service's stdout away from the journal.
- **Decision:** command construction moves to `bin/upkeep_cmd.py`, shared by
  both executors; `bin/upkeep_systemd_exec.py` runs one prepared argv as a
  transient user unit with `--collect --wait`, `RuntimeMaxSec`, session
  env passthrough and propagated exit status; `bin/upkeep_journal_follow.py`
  follows `journalctl --user -u UNIT --follow --no-tail` and exits shortly
  after the unit goes inactive. The allocator composes the two when a user bus
  exists: journal logs replace `.done`, and a tmux pane is only a follower —
  it never owns the unit. Without systemd, `--local` and the marker runner
  remain. Scripts are embedded as POSIX shell bodies via `sh -c` rather than
  piped over stdin, so journal capture stays intact. `upkeep-run-one` now
  uses `argparse` with options before STATE/JOB and `--` before ARGV.
- **Consequences:** each run gets unique unit names containing the run id and
  attempt; retries and fan-out no longer mix logs. Journal access is
  `journalctl --user -u upkeep-...`; the previous log/.done run directory
  is only used by the fallback. The follower's short settle grace exists to
  drain the last journal lines, not to hold a finished job open. The per-user
  journal is still one bounded ring, not a per-unit buffer.

## Amendments

- **2026-11-23.** DR-051's "pipe a local POSIX script to
  `sh -s`" wording is superseded by the embedded `sh -c` transport above;
  the manifest stays shell-free either way.

