---
id: dr-003
type: decision-log
status: active
title: "DR-003 — Zsh sources POSIX `.sh` via `emulate -L ksh` (not `emulate sh`)"
parent: index
decided: "2025-12-06"
---

# DR-003 — Zsh sources POSIX `.sh` via `emulate -L ksh` (not `emulate sh`)

**Status:** Accepted · **Decided:** 2025-12-06.

- **Context:** Sourcing a POSIX file directly in zsh is unsafe (no word
  splitting, different glob/array semantics). We also need variables/exports
  set by those files to *escape* into the interactive shell.
- **Decision:** Wrap each `.sh` source in a function that does `emulate -L ksh`
  first:
  ```zsh
  _src_ksh() { emulate -L ksh; . "$1"; }
  ```
  The function wrapper is essential: `emulate -L` scopes the option change to the
  function so it does not leak ksh behaviour into the rest of the shell, while
  ksh-style (non-function-local) assignment lets the sourced file's `export`s
  propagate. Verified empirically: `FOO`, `PATH`, `export`-ed vars set inside the
  sourced file are visible after the function returns.
- **Consequences:** Works, but `ksh` is broader than strictly needed — `emulate
  sh` also propagates exports and is closer to POSIX. `ksh` was likely chosen for
  extra tolerance of bash-ish idioms. Low risk either way; documented so it is
  not "cleaned up" to `emulate sh` and accidentally regressed.
