---
id: dr-053
type: decision-log
status: active
title: "DR-053 — All four systemd/tmux backend states are first-class"
parent: index
decided: "2026-11-23"
references: [dr-052]
---

# DR-053 — All four systemd/tmux backend states are first-class

**Status:** Accepted (applied) · **Decided:** 2026-11-23.

- **Context:** DR-052 covered systemd with an optional journal-follow pane,
  but the remaining fallback still ran local subprocesses in parallel with
  their output discarded. That missed the tmux-only state (GUI terminal panes
  are the observability) and the no-service state (the current terminal is the
  only observability). The manifest also still asked jobs to spell out empty
  `after`, empty `resources` and repeated identical `timeout`/`retries`.
- **Decision:** the allocator picks one of four composed backends:
  systemd+tmux (transient units plus journal-follow panes), systemd only
  (journal logs, no pane), tmux only (marker runner in 30-second panes), and
  neither (serial execution in the current terminal). `--local` forces the
  last state. Console mode starts one job at a time regardless of tokens and
  inherits stdout/stderr; it has no hold and no marker file. The manifest gets
  a top-level `defaults` object with `timeout` and `retries`; `after`,
  `resources`, `timeout` and `retries` may be omitted per job.
- **Consequences:** the same DAG and command shape works on every host, with
  observability degrading predictably instead of disappearing into
  `/dev/null`. The tmux-only fallback keeps the old pane hold; console mode
  trades concurrency for direct visibility. Shorter manifests state only what
  differs from the defaults. Unknown default keys and invalid values are
  manifest errors at `plan` time.
