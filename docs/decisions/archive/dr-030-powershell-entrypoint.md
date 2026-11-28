---
id: dr-030
type: decision-log
status: deprecated
title: "DR-030 (superseded) — PowerShell entrypoint: src-dotfiles.ps1 + profile.d/*.ps1"
parent: index
decided: "2026-07"
references: [dr-016, dr-028, dr-038]
---

# DR-030 — PowerShell entrypoint: src-dotfiles.ps1 + profile.d/*.ps1

**Status:** Withdrawn (DR-038) · **Decided:** 2026-07. Superseded by [DR-038](../dr-038-prune-native-windows-support.md); this record is kept as history.

- **Context:** The bash/zsh flows cover Git Bash, MSYS2 and Termux, but a
  native PowerShell session (5.1 "Windows PowerShell" or 7.x Core) has no
  dotfiles entrypoint at all. The profile.d snippets are POSIX/bash/zsh and
  cannot be sourced by PowerShell.
- **Decision:** Add `src-dotfiles.ps1`, a PowerShell analog of
  `src-dotfiles.sh`: the same `DOTFILES_SOURCED` idempotency guard (kept as a
  session-local `$global:` variable, deliberately not an env var — same
  process-locality semantics as the bash guard), the same `$DOTFILES`-or-script-
  dir root resolution, and the same sorted `profile.d/` loop — but it only
  sources `*.ps1` snippets. Compatible with 5.1 and 7.x: no 7-only syntax,
  `$PSScriptRoot` (3.0+), `$env:OS -eq 'Windows_NT'` for the Windows gate, and
  `return`-based guard (valid when dot-sourced or invoked). The single snippet
  so far is `profile.d/70_history.ps1`, roughly
  `atuin init powershell | Out-String | Invoke-Expression`: atuin is resolved
  from the allowlisted Windows locations (`%LOCALAPPDATA%\mise\shims`,
  `$USERPROFILE\.local\share\mise\shims`, scoop shims — `.exe` spelling
  embedded per DR-028), smoke-tested with `--version` (DR-016), and only then
  is its init blob evaluated, in a `try/catch` so a PSReadLine-less host does
  not break the session. No PATH changes are made from the entrypoint or the
  snippet — that stays in `80_path.sh` for the bash flow.
- **Consequences:** PowerShell sessions get the atuin history hook; the
  infrastructure is in place for further `*.ps1` snippets (the 10_..90_ prefix
  order applies). Wire-up is one line in `$PROFILE` (documented in README).
  Cost: `src-dotfiles.ps1` runs `Get-ChildItem` once per session (cheap; no
  snippets yet means an empty loop). Not verified against a real 5.1 host in
  CI — compatibility is by construction (feature set used is 3.0+).
