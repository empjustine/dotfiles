---
id: dr-024
type: decision-log
status: deprecated
title: "DR-024 (superseded) — XDG_* vars stay at Unix-y defaults on Win32 (no remap)"
parent: index
decided: "2026-07"
references: [dr-022, dr-023, dr-038]
---

# DR-024 — XDG_* vars stay at Unix-y defaults on Win32 (no remap)

**Status:** Withdrawn (DR-038) · **Decided:** 2026-07. Superseded by [DR-038](../dr-038-prune-native-windows-support.md); this record is kept as history.

- **Context:** Windows keeps per-user data dirs in `%LOCALAPPDATA%`/`%APPDATA%`,
  and tools like mise use those instead of `XDG_DATA_HOME`. Remapping `XDG_*`
  to Windows dirs in `profile.d/` was tempting for "native" behavior.
- **Decision:** Leave `XDG_*` unset/unmodified on Windows — they keep their
  Unix-y defaults (`~/.local/...`). Platform-specific dirs are probed directly
  where they matter: `${LOCALAPPDATA:-$HOME/AppData/Local}/mise/...` in the
  cascades (DR-023) and `${SCOOP:-$HOME/scoop}/shims` for scoop (DR-022). No
  Windows-specific XDG assignment is emitted anywhere.
- **Consequences:** One set of XDG defaults across platforms, so behavior is
  predictable and diff-free vs. POSIX. Cost: msys programs that genuinely read
  `XDG_*` (rare — most use `LOCALAPPDATA`) will not find Windows-style paths;
