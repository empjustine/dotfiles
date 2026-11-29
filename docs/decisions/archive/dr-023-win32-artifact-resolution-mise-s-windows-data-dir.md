---
id: dr-023
type: decision-log
status: deprecated
title: "DR-023 (superseded) — Win32 artifact resolution: mise's Windows data dir (`%LOCALAPPDATA%\\mise`)"
parent: index
decided: "2026-07"
references: [dr-022, dr-038]
---

# DR-023 — Win32 artifact resolution: mise's Windows data dir (`%LOCALAPPDATA%\mise`)

**Status:** Withdrawn (DR-038) · **Decided:** 2026-07. Superseded by [DR-038](../dr-038-prune-native-windows-support.md); this record is kept as history.

- **Context:** Scoop shims only cover scoop-installed apps. Tools installed via
  mise (`mise use -g atuin`) get their shims in mise's own data dir, which on
  Windows is `%LOCALAPPDATA%\mise\shims` — mise does not use the Unix
  `~/.local/share/mise` default there, so the allowlists' XDG/`$HOME` mise
  candidates could never match a mise-managed tool under Git Bash. Separately,
  a standalone (non-scoop) Windows mise install places the binary itself at
  `%LOCALAPPDATA%\mise\bin\mise.exe`.
- **Decision:**
  1. **`LOCALAPPDATA` joins each cascade** — the atuin allowlist
     (`70_history.{bash,zsh}`) and `_dotfiles_tool` (`40_completion.bash`)
     gain `"${LOCALAPPDATA:-$HOME/AppData/Local}/mise/shims/<tool>"`; `_dotfiles_mise`
     gains `"${LOCALAPPDATA:-$HOME/AppData/Local}/mise/bin/mise"` for the
     standalone binary. Entries sit with the other per-user data-dir
     candidates; the `.exe` fallback (DR-022.1) resolves the PE spelling.
  2. **Auto-provision pattern still matches** — the mise-shim `case` pattern
     (`*/mise/shims/atuin*`) matches the new candidate unchanged, since `*`
     crosses the backslashes of a Windows-style `$LOCALAPPDATA`.
- **Consequences:** Mise-managed tools resolve and wire up (atuin hook,
  completions, `mise activate`) under Git Bash even with no scoop install of
  the tool; the standalone mise binary's shell hook works. On POSIX the
  candidates resolve to `$HOME/AppData/Local/...`, which does not exist, so
  they are inert (same cost model as DR-022). Caveat (shared with DR-022): if
  `LOCALAPPDATA`/`SCOOP` are exported Windows-style (`C:\...`), the `-x` probes
  rely on msys path conversion; leaving them unset gives POSIX paths
  (`$HOME/AppData/Local`).
