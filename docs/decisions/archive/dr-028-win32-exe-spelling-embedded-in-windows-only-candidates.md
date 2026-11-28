---
id: dr-028
type: decision-log
status: deprecated
title: "DR-028 (superseded) — Win32 `.exe` spelling embedded in Windows-only candidates"
parent: index
decided: "2026-07"
references: [dr-016, dr-022, dr-026, dr-038]
---

# DR-028 — Win32 `.exe` spelling embedded in Windows-only candidates

**Status:** Withdrawn (DR-038) · **Decided:** 2026-07. Superseded by [DR-038](../dr-038-prune-native-windows-support.md); this record is kept as history.

- **Context:** DR-022.1's `.exe` fallback probed every candidate twice
  (`[ -x "$cand" ]` then `[ -x "$cand.exe" ]`) in the atuin allowlist
  (`70_history.{bash,zsh}`) and the completion cascade
  (`40_completion.bash`). Most platforms are not Git Bash, so each probe
  paid an extra `-x` stat per candidate for a fallback that only ever fires
  on Win32 — and only for the Windows-only path prefixes.
- **Decision:** Drop the fallback branches entirely. The Windows-only
  candidates now embed the `.exe` spelling directly in the candidate list:
  `"${LOCALAPPDATA:-$HOME/AppData/Local}/mise/shims/<tool>.exe"`,
  `"${LOCALAPPDATA:-$HOME/AppData/Local}/mise/bin/mise.exe"`, and
  `"${SCOOP:-$HOME/scoop}/shims/<tool>.exe"`. All POSIX candidates
  (`$XDG_DATA_HOME`/`$HOME/.local`/`MISE_SYSTEM_DATA_DIR`/linuxbrew/`/usr/bin`)
  stay extensionless. Every probe is again a single `[ -x ]` (DR-016's
  allowlist shape).
- **Consequences:** On POSIX nothing changes — the Windows-only paths are
  inert, `.exe`-suffixed or not. On Win32, mise and scoop shims are PE
  binaries (`atuin.exe`, `mise.exe`, …) so the `.exe` spelling is the only
  correct one; there is no extensionless twin that the old fallback could
  have found that the new spelling misses. Case patterns keyed on the
  `*/mise/shims/*` shape (the DR-026 gate in `_dotfiles_tool`, the
  auto-provision branch in `70_history`) match both `atuin` and `atuin.exe`,
  so they are unaffected. Removes one `-x` stat per candidate per shell on
  every platform (DR-022's documented cost).
