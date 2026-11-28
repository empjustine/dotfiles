---
id: dr-031
type: decision-log
status: deprecated
title: "DR-031 (superseded) — PowerShell kubectl completion: profile.d/40_completion.ps1"
parent: index
decided: "2026-07"
references: [dr-026, dr-028, dr-030, dr-038]
---

# DR-031 — PowerShell kubectl completion: profile.d/40_completion.ps1

**Status:** Withdrawn (DR-038) · **Decided:** 2026-07. Superseded by [DR-038](../dr-038-prune-native-windows-support.md); this record is kept as history.

- **Context:** The PowerShell flow (DR-030) shipped with only the atuin hook.
  kubectl needs the same treatment on native PowerShell: roughly
  `kubectl completion powershell | Out-String | Invoke-Expression`, and the
  kubectl branch of `_dotfiles_tool` in `40_completion.{bash,zsh}` is the
  POSIX precedent.
- **Decision:** Add `profile.d/40_completion.ps1`, mirroring `70_history.ps1`
  rather than the bash completion function: kubectl is resolved from the same
  ordered allowlist of Windows locations (`%LOCALAPPDATA%\mise\shims`,
  `$USERPROFILE\.local\share\mise\shims`, scoop shims — `.exe` spelling
  embedded per DR-028), each candidate smoke-tested with `--version` (a mise
  shim with no version selected fails this, so the DR-026 gate is subsumed),
  and the `completion powershell` blob is evaluated in a `try/catch` so a
  PSReadLine-less host does not break the session. Windows-gated
  (`$env:OS -eq 'Windows_NT'`) like `70_history.ps1`.
- **Consequences:** kubectl tab-completion works in native PowerShell for
  scoop- and mise-managed installs, without trusting an arbitrary `kubectl`
  from `$PATH` (winget/choco installs are out of scope — add a candidate if
  you use one). The bash/zsh sides are unchanged.
