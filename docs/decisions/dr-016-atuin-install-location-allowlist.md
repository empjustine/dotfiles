---
id: dr-016
type: decision-log
status: active
title: "DR-016 — Allowlist atuin install locations in `70_history.{bash,zsh}`"
parent: index
decided: "2026-07"
references: [dr-025, dr-050]
---

# DR-016 — Allowlist atuin install locations in `70_history.{bash,zsh}`

**Status:** Accepted (applied) · **Decided:** 2026-07.

- **Context:** atuin's shell-history hook intermittently failed to activate on
  SSH logins — symptom was missing history, with `bash-preexec.sh` suspected.
  The old `70_history.bash` used a 3-way `if/elif` over hardcoded atuin paths
  (`/home/linuxbrew/.../atuin`, termux `atuin`, `/usr/bin/atuin`) and gated the
  whole block on `[ -n "$PS1" ]`. A debugging draft broadened discovery to a
  candidate list ending in `command -v atuin` (mise shim, cargo, `~/.local/bin`,
  …), but trusting an *arbitrary* atuin from `$PATH` is undesirable.
- **Decision:** Discover atuin from an **ordered allowlist** of known install
  locations — never an arbitrary `command -v atuin` from `$PATH`. First `-x`
  match wins, in this priority (mise shims preferred, brew next, termux/local last):
  1. mise shim under a custom `XDG_DATA_HOME` —
     `${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims/atuin`
  2. mise user shim (full-string default) — `~/.local/share/mise/shims/atuin`
  3. system mise shim — `${MISE_SYSTEM_DATA_DIR:-/usr/local/share/mise}/shims/atuin` (env-var form)
  4. system mise shim (full-string default) — `/usr/local/share/mise/shims/atuin`
  5. brew — `/home/linuxbrew/.linuxbrew/bin/atuin`
  6. termux — `/data/data/com.termux/files/usr/bin/atuin` (**fallback**)
  7. local/system — `/usr/bin/atuin` (**fallback**)
  For discoverability the literal default paths are listed alongside their
  `XDG_DATA_HOME`/`MISE_SYSTEM_DATA_DIR` env-var forms (the mise user shim at
  `~/.local/share/mise/shims/atuin` is also the `XDG_DATA_HOME` default, and
  `/usr/local/share/mise/shims/atuin` is the `MISE_SYSTEM_DATA_DIR` default), so
  the default install locations are always searched even when those vars point
  elsewhere. Termux and the local/system atuin are deliberately last (fallback
  only). Each candidate is additionally validated by running `<cand> --version`
  (must exit 0); a mise shim that exists but has no version selected (`mise
  ERROR No version is set for shim: atuin`, exit 1) is auto-provisioned once via
  `mise use -g atuin` and then re-checked before it is trusted.
  Structural fixes retained: **always** run `atuin init bash` when found, source
  `bash-preexec.sh` **before** `atuin init` and treat a missing file as non-fatal
  (`[ -r … ]` guard — modern atuin bundles bash-preexec itself and auto-loads
  it when none is present, DR-025), and detect
  interactivity with `case "$-" in *i*)` instead of `$PS1`. The same
  allowlist/discovery mechanism is mirrored in `70_history.zsh` (using
  `atuin init zsh`); zsh has native `preexec`/`precmd` hooks, so the
  `bash-preexec.sh` step is omitted there.
- **Consequences:** atuin initializes wherever it is installed via brew, mise
  (user/system/XDG shim), the system package manager (`/usr/bin/atuin`), or
  Termux — in that priority. The old `/usr/bin/atuin` branch bug (it sourced
  `bash-preexec.sh` but never ran `atuin init bash`) is gone. An atuin that is
  only on `$PATH` but not at an allowlisted path is intentionally ignored (avoids
  trusting an arbitrary binary). A missing/absent `bash-preexec.sh` no longer
  breaks atuin initialization. A mise shim that exists but has no version
  selected is auto-provisioned with `mise use -g atuin` rather than silently
  skipped. `deploy.sh` was **intentionally left unchanged**:
  it only copies `src-dotfiles.sh`, and extending it to also deploy `profile.d/`
  and `bash-preexec.sh` would risk leaving stale copies of both lying around on
  previously-provisioned hosts; the full repo checkout remains the supported
  deployment path.

## Amendments

- **2026-11-22, DR-050.** The trusted list also includes atuin
  binaries under the mise install roots, for hosts where mise exposes the
  tool without creating a shim.

