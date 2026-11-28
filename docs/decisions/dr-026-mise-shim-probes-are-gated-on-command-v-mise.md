---
id: dr-026
type: decision-log
status: active
title: "DR-026 — Mise-shim probes are gated on `command -v mise`"
parent: index
decided: "2026-07"
references: [dr-034, dr-038]
---

# DR-026 — Mise-shim probes are gated on `command -v mise`

**Status:** Accepted (applied) · **Decided:** 2026-07.

- **Context:** `$LOCALAPPDATA/mise/shims/*.exe` (and the POSIX shim dirs) are
  runtime shims: they only work while the `mise` binary itself is resolvable
  from `$PATH` (scoop-installed mise → `~/scoop/shims/mise.exe`; standalone →
  a user-added dir). If mise isn't reachable — e.g. a fresh install where the
  inherited Windows PATH predates scoop — the shim files still exist and pass
  `-x`, so probes that trust `-x` alone would select a shim that fails when
  executed, and it shadows later candidates.
- **Decision:** In `_dotfiles_tool` (`40_completion.bash`), candidates under
  `*/mise/shims/*` are only trusted when `command -v mise` succeeds; otherwise
  the cascade continues. The atuin loop (`70_history.{bash,zsh}`) already had
  this property via its `--version` runtime verification (and its auto-provision
  branch explicitly requires `command -v mise`). `_dotfiles_mise` is untouched —
  it probes the mise binary itself (standalone `bin/mise.exe` or the scoop
  shim), which needs no mise on PATH.
- **Consequences:** A mise shim is never selected (or executed) while its mise
  binary is unreachable; the cascade falls through to scoop/system candidates.
  POSIX behavior unchanged (mise is on PATH whenever its shims exist and work).
  **Status note (2026-11-18, DR-038):** the gate now also lives in
  `40_completion.zsh`, which had silently never had it; the two cascades are
  byte-identical.
  The pre-existing POSIX PATH reset in `80_path.sh` still prepends mise shim
  dirs unconditionally — harmless there since the dirs only exist after mise has
  run; a stale-shims-after-uninstall case would be caught by the same probes
  skipping them.

## Amendments

- **2026-09, DR-034.** The "mise is on PATH whenever its shims
  exist" assumption does not hold at 40/70 snippet time — snippets run before
  `80_path.sh`, so a fresh login with a script-installed mise (no brew/system
  mise on PATH) failed the `command -v mise` gate and skipped all mise-shim
  completions. The gate now also accepts a mise binary found by the
  allowlisted `_dotfiles_mise` probe (which gained the standalone POSIX
  locations `~/.local/bin/mise` and `$XDG_DATA_HOME/mise/bin/mise`).

