---
id: dr-025
type: decision-log
status: deprecated
title: "DR-025 (superseded) — bash-preexec: superseded by atuin's bundled copy (≥ 18.18.x)"
parent: index
decided: "2026-07"
references: [dr-010, dr-037]
---

# DR-025 — bash-preexec: superseded by atuin's bundled copy (≥ 18.18.x)

**Status:** Resolved (deleted — see DR-037) · **Decided:** 2026-07. Superseded by [DR-037](../dr-037-drop-vendored-bash-preexec-sh-atuin-18-18-floor.md); this record is kept as history.

- **Context:** DR-010 vendored rcaloras' `bash-preexec.sh` (374 lines) at the
  repo root, sourced by `70_history.bash` before `atuin init`, because atuin's
  bash integration hooks `preexec_functions`/`precmd_functions` and
  historically required an external bash-preexec or ble.sh. Verification
  against the atuin source (`/references/github/atuinsh/atuin`) shows that is
  no longer true for current atuin.
- **Evidence (atuin source):**
  - `crates/atuin/src/shell.rs` — `BASH.preexec` embeds the vendored
    `vendor/bash-preexec/bash-preexec.sh` (566 lines) into the binary.
  - `crates/atuin/src/command/client/init/bash.rs` — `atuin init bash` emits
    `__atuin_load_builtin_preexec() { … }` containing that whole script, unless
    `ATUIN_NO_BUILTIN_PREEXEC` is set.
  - `crates/atuin/src/shell/atuin.bash` (end of script) — if no other preexec
    backend is detected (`BLE_ATTACHED`, `bash_preexec_imported`,
    `__bp_imported`), it calls `__atuin_load_builtin_preexec` to install the
    hooks, then unsets the function.
  - Landed in commit f1ed2e0be "feat(bash): bundle bash-preexec with Atuin;
    automatically load if no other preexec backend is loaded (#3650)",
    2026-07-16; present in the 18.18.x line (HEAD v18.18.0-beta.2-36,
    Cargo.toml 18.18.0-beta.3).
  - atuin's `install.sh` also has a legacy bash path that downloads
    `~/.bash-preexec.sh` and sources it — for older atuin.
- **Decision:** For atuin ≥ 18.18.x the dotfiles' vendored `bash-preexec.sh` is
  redundant: atuin preloads its own bundled copy automatically, and if the
  dotfiles load the external copy first atuin detects it and skips its builtin
  (identical behavior either way). Keep the vendored copy as the fallback for
  atuin < 18.18.x (which still requires an external bash-preexec or ble.sh).
  The `70_history.bash` comment was corrected — the modern fallback is the
  bundled bash-preexec, not PROMPT_COMMAND. DR-010 is thereby resolved as
  superseded.
- **Consequences:** No behavior change on current atuin; old-atuin users keep
  working via the vendored copy. If/when the atuin floor moves to ≥ 18.18.x,
  delete `bash-preexec.sh` and the sourcing block and flip DR-010 to
  "Resolved (deleted)". The frozen-snapshot concern in DR-010 is moot — the
  bundled copy tracks atuin releases.
