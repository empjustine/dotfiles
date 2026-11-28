---
id: dr-029
type: decision-log
status: deprecated
title: "DR-029 (superseded) — Win32 PATH gains mise's Windows dirs (bin + shims)"
parent: index
decided: "2026-07"
references: [dr-014, dr-022, dr-038]
---

# DR-029 — Win32 PATH gains mise's Windows dirs (bin + shims)

**Status:** Withdrawn (DR-038) · **Decided:** 2026-07. Superseded by [DR-038](../dr-038-prune-native-windows-support.md); this record is kept as history.

- **Context:** The `80_path.sh` Win32 branch appended only scoop's shim dir
  (DR-022.2), on the theory that Windows PATH is owned by Windows. But mise on
  Windows installs into `%LOCALAPPDATA%\mise` and does not reliably put its
  own dirs on PATH in a Git Bash/MSYS2 inherited environment, so `mise` itself
  and its per-tool shims could be unreachable from Git Bash.
- **Decision:** Extend the append-only block (still never a reset) to also add
  `${LOCALAPPDATA:-$HOME/AppData/Local}/mise/bin` (the `mise` binary) and
  `${LOCALAPPDATA:-$HOME/AppData/Local}/mise/shims` (per-tool shims) when they
  exist, each gated on `[ -d ]` and on not already being in PATH. Same shape
  as the existing scoop block; the fallback `$HOME/AppData/Local` covers an
  unset `LOCALAPPDATA`.
- **Consequences:** `mise`, `mise use`, and tools with mise shims become
  callable from Git Bash without manual PATH edits. The invariant holds: the
  Windows-owned PATH is only ever appended to, and only with existing dirs, so
  nothing becomes unreachable. Mirrors the POSIX branch's mise-shims-on-PATH
  behavior (DR-014) without its wholesale reset.
