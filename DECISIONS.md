---
id: decision-log
type: decision-log
status: active
title: "Dotfiles — decision records"
parent: index
references: [goal, system, design, execution-map]
---
# Dotfiles Decision Records

These are short decision records (ADR-lite) capturing the *surprising*,
non-obvious, or load-bearing choices in this dotfiles repo, plus a few
accidental artifacts that should be fixed. Format:

```
DR-### | Title | Status | Date (YYYY-MM-DD)
  Context    — why this exists / the constraints
  Decision   — what was chosen
  Consequences — what it buys, what it costs, and caveats
```

Status values: `Accepted` (deliberate), `Accidental` (mistake / tech debt),
`Proposed` (suggested change not yet applied).

---

## DR-001 | One `profile.d/` drop-in dir, numbered prefixes | Accepted | 2025-04-22

- **Context:** Bash and Zsh each have different login/non-login file names
  (`~/.bash_profile`, `~/.bashrc`, `~/.zprofile`, `~/.zshrc`). We want one place
  for the real config that every shell reads in a deterministic order.
- **Decision:** Put all logic in `profile.d/<NN>_name.{sh,bash,zsh}` and have the
  four entrypoints merely loop over that directory. Numeric prefixes enforce
  ordering (10 WSL2 → 20 core → 40 completion → … → 90 navigation).
- **Consequences:** Ordering is explicit and easy to reason about. The four
  entrypoints become trivial. Cost: a non-standard layout vs. editing the shell
  rc files directly.

## DR-002 | Three extensions: `.sh` / `.bash` / `.zsh` | Accepted | 2025-04-22

- **Context:** Some snippets are shell-agnostic POSIX; some need bashisms
  (process substitution, `source <(kubectl …)`); some need zshisms (`compinit`,
  `bindkey`).
- **Decision:** `.sh` = POSIX, sourced by *both* shells; `.bash`/`.zsh` = the
  shell-specific remainder. The entrypoint only sources the files whose
  extension matches the running shell (`.bash` skipped under zsh, `.zsh` skipped
  under bash).
- **Consequences:** Genuinely shared config lives once. **Constraint:** every
  `.sh` file MUST stay dash-clean (POSIX), because `/etc/profile` on Debian runs
  them under `dash` — no `[[`, no `<(…)`, no `local`, no `source`. Current
  `.sh` files satisfy this.

## DR-003 | Zsh sources POSIX `.sh` via `emulate -L ksh` (not `emulate sh`) | Accepted | 2025-12-06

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

## DR-004 | `bash_profile` and `bashrc` are byte-identical; `bash_profile` does NOT source `bashrc` | Accepted | 2025-04-22

- **Context:** Convention says `~/.bash_profile` should `. ~/.bashrc` so login
  shells inherit interactive setup. Here both files just loop `profile.d/`.
- **Decision:** Both entrypoints contain the identical loop, and `bash_profile`
  intentionally does *not* source `bashrc`. Because the loop is the entire
  content, login and non-login bash both get the same environment either way.
- **Consequences:** Simpler mental model (one loop, everywhere) at the cost of
  deviating from the "bash_profile sources bashrc" convention. If a user later
  adds personal lines to `~/.bashrc` they will *not* appear in login shells —
  acceptable here because all real config lives in `profile.d/`.

## DR-005 | "Dependency moratorium": a 3-day version cooldown | Accepted | 2025-12-02

- **Context:** Freshly-published package releases are the highest-risk window for
  supply-chain attacks and accidental breakage. We want to lag "latest" by a
  fixed horizon across every toolchain.
- **Decision:** `70_moratorium.sh` (POSIX, shared) sets a uniform **3-day** window
  (aligned with the coding-agent runtime environment as of 2026-07):
  - `MISE_MINIMUM_RELEASE_AGE="3d"`
  - `UV_EXCLUDE_NEWER="3 days"` and `PIP_*` variants (`PIP_UPLOADED_PRIOR_TO` is prepared as a commented-out computed form in `70_moratorium.sh` — not currently active; `UV_EXCLUDE_NEWER` carries the window)
  - `npm_config_min_release_age="3"`
  - `pnpm_config_minimum_release_age="4320"` (minutes = 3 days)
  - `PIP_REQUIRE_VIRTUALENV=true` (refuses installs outside a venv)
- **Consequences:** Uniform, tool-agnostic delay. Cost: you are ~3 days behind
  newest releases by design (faster fix pickup than the prior 7-day window, less
  protection against a same-day malicious release). `NPM_CONFIG_FROZEN_LOCKFILE`
  and the uppercase `NPM_CONFIG_MIN_RELEASE_AGE` / `NPM_CONFIG_MINIMUM_RELEASE_AGE`
  / `PNPM_CONFIG_MINIMUM_RELEASE_AGE` duplicates are kept **commented** (they work
  but are heavy-handed/redundant — npm/pnpm read the lowercase vars
  case-insensitively).
- **Status note (2026-11-18, DR-038):** the window is no longer uniform and no
  longer lives in one file. `MISE_MINIMUM_RELEASE_AGE=24h` (lowered from 3 d in
  commit 26060ee, 2026-11-07), while npm/pnpm/uv stay at 3 days; pip's
  `PIP_UPLOADED_PRIOR_TO` was dropped as dead. Release-age vars are now
  `70_moratorium.sh`, refusals `72_hardening.sh`, cosmetics `10_env.sh`.
- **Status note (2026-11-26):** npm/pnpm lowered to **1 day**
  (`npm_config_min_release_age=1`, `pnpm_config_minimum_release_age=1440`); uv
  stays 3 days and mise 24 h. Reason: a consuming repo's gate pins must reach
  the versions its second host already runs, and the 3-day npm window refused a
  release under two days old — 1 day keeps a cooldown and still lets a same-week
  pin bump land.

## DR-006 | `NPM_CONFIG_IGNORE_SCRIPTS=true` | Accepted | 2025-12-02

- **Context:** `npm install` runs arbitrary `preinstall`/`postinstall` scripts —
  a common supply-chain attack vector.
- **Decision:** Disable lifecycle scripts globally via env var in
  `70_moratorium.sh`.
- **Consequences:** Strong supply-chain hardening. Cost: packages that *require*
  install scripts (e.g. some native builds) need an explicit opt-in.
- **Status note (2026-11-18, DR-038):** moved to `profile.d/72_hardening.sh`
  together with `PIP_REQUIRE_VIRTUALENV` — the refusals are one file, the
  release-age windows another.

## DR-007 | WSL2 login hardening: fstrim, shared root, cross-distro bind, keyring | Accepted (hardening, applied) | 2025-07-08

- **Context:** WSL2 (a) defaults `/` to *private* mount propagation (breaks
  rootless Podman), (b) stores the root filesystem on a grow-only VHDX (needs
  periodic `fstrim`), and (c) normally routes inter-distro file access through
  the Windows filesystem. `10_wsl2.sh` (guarded by `WSL_DISTRO_NAME`) fixes
  these on login.
- **Decision:** `10_wsl2.sh` applies, only while `WSL_DISTRO_NAME` is set:
  1. **Normalize `XDG_RUNTIME_DIR`** — strip a spurious trailing slash
     (`${XDG_RUNTIME_DIR%/}`). WSL2 reports it as `/run/user/1000/` (with the
     slash) versus `/run/user/1000` on real Linux; the extra `/` would otherwise
     double up in later path joins (e.g. the fstrim stamp path).
  2. **`sudo fstrim /`, once per session** — throttled by a stamp file
     (`$XDG_RUNTIME_DIR/.dotfiles-fstrim-$(id -u)`); runs at most once per WSL2
     session, not on every login (systemd timers already trim — this just tops
     it up). Skipped when the stamp already exists.
  3. **`sudo mount --make-shared /`** — only if `/` is currently `private`
     (`findmnt --noheadings -o PROPAGATION /`). Rootless Podman needs a *shared*
     root propagation mount to operate reliably; without it, image/container
     mounts fail or leak.
  4. **Cross-distro bind mount** — bind `/` to `/mnt/wsl/$WSL_DISTRO_NAME`
     (WSL2's shared `/mnt/wsl` namespace). This gives other WSL2 distros a
     direct path to this distro's filesystem so wsl2→wsl2 file operations don't
     have to round-trip through the Windows filesystem (DrvFS/9p).
  5. **`/usr/bin/gnome-keyring-daemon --start --components=secrets`** — a
     bootstrap hack to stand up a Secret Service (libsecret) provider in the
     environment, so apps expecting `org.freedesktop.Secret`/libsecret work
     without a full desktop session. Started only if `GNOME_KEYRING_CONTROL`
     is unset.
- **Consequences:** All fixes are idempotent and gated on `[ -n "$PS1" ]`
  (interactive shells only) since the **Applied (2026-07)** update; the `fstrim`
  throttle additionally makes it once-per-session. Caveats:
  - The owner runs WSL2 Fedora-44 as a **passwordless sudoer**, so the `sudo`
    prompts are a non-issue there (acknowledged 2026-07).
  - `fstrim` is still somewhat redundant with systemd timers.
  - On **Silverblue** / immutable hosts `sudo` + these mounts behave
    differently and may not persist as expected.
- **Status note (2026-11-18, DR-038):** all privileged steps now share ONE
  per-boot stamp (`.dotfiles-wsl-<boot_id>-<uid>`), which subsumes the
  fstrim-only stamp; the interactive gate is the canonical `case "$-"` test
  (not `$PS1`) and also covers the keyring.

## DR-008 | Hardcoded OCI user OCID and Steam Deck volume UUID in tracked files | Accepted (risk accepted) | 2025-12-18

- **Context:** `60_containers.sh` points at a specific OCI config file; `80_path.sh`
  appends a specific Steam Deck mount path.
- **Decision (mistake, risk accepted):** Both paths are hardcoded with personal identifiers:
  - `ocid1.user.oc1..aaaaaaaaf3sb2fio74htiy5qs367vrcwl5fpxkwlw46r6xuurffdxfhoygba`
  - `/run/media/deck/a95e1c63-2126-4d6c-b682-7dfbc2d1b631/…/bin`
- **Risk acceptance (2026-07):** The owner judges the OCID disclosure acceptable — an
  OCID alone cannot recover tenant data without Oracle "Insider" access or a
  government-grade judicial mandate, and both scenarios already imply broader PII
  exposure regardless of this file. The Steam Deck UUID is likewise a non-secret device
  identifier. Residual risk is accepted for a stable, explicit config path.
- **Status note (2026-09):** the OCI config block (OCID hardcode) is currently
  **commented out** in `60_containers.sh`; only the Steam Deck path in
  `80_path.sh` remains active.
- **Status note (2026-11-28):** the block is gone. `60_containers.sh` was
  reduced to `60_kubeconfig.sh` (no identifiers), so the Steam Deck UUID in
  `80_path.sh` is the only one of the two left in tracked files.
- **Consequences:** Not a *secret* (OCIDs/UUIDs are identifiers, not
  credentials), but it is **PII** that uniquely fingerprints the owner's Oracle
  tenancy and a specific physical device, and it is brittle (breaks on any other
  machine). It remains brittle, so generalizing is still *technically* nicer, but it is
  **no longer flagged as a must-fix**. If portability ever matters, derive instead of hardcode:
  `default_oci="$(ls -1 "$HOME"/.oci/config.d/ocid1.user.*.config 2>/dev/null | head -n1)"`,
  and glob the Deck path: `"/run/media/deck"/*/var/home/deck/projects/bin`.

## DR-009 | `50_ip.sh` writes local IP addressing into a shared Android Documents folder | Accepted (risk accepted) | 2026-01-31

- **Context:** On Termux the LAN IP is dumped to
  `~/storage/shared/Documents/markor/ip.json` for an external app to read.
- **Consequences:** That folder is typically **synced/shared** (and world- or
  app-readable), so every interface/IP of every host you log into gets copied
  into a shared location.
- **Risk acceptance (2026-07):** On Android, any app holding the network/
  `INTERNET` permission can already read the device's own IP(s) directly via the
  OS networking APIs — the stale copy in a shared Documents folder adds no new
  capability an on-device app doesn't already have, and the data is local-only
  (LAN addresses, not credentials or remote identifiers). The disclosure surface
  is therefore effectively unchanged, so writing to the synced folder is
  **accepted** as low-risk. If it ever matters, writing to `$XDG_STATE_HOME`
  instead keeps the data off any synced/shareable location.
- **Status note (2026-11-18, DR-038):** the producer changed. `profile.d/50_ip.sh`
  was deleted; `ip.json` is now written only by the user-initiated Termux:Widget
  task `shortcuts/tasks/ip.sh`, so no shell startup touches the synced folder.

## DR-010 | Vendoring `bash-preexec.sh` (third-party, MIT) | Resolved (deleted — see DR-025, DR-037) | 2025-04-22

- **Context:** Need zsh-like `preexec`/`precmd` hooks in bash for atuin.
- **Decision:** The upstream `bash-preexec` (rcaloras, MIT) is vendored
  wholesale and sourced by `70_history.bash` (interactive bash only).
- **Consequences:** Works, but it is 374 lines of foreign code committed to the
  repo. **Recommend:** track it as a git submodule or fetch on demand so updates
  are trivial and the diff stays clean.

## DR-011 | Replace imperative tool-config mutation with env-var config | Accepted | 2026-05-17

- **Context:** Earlier `deploy.sh` wrote tool state directly
  (`mise settings set …`, `npm config --global set …`, appended to `uv.toml`).
- **Decision:** Those settings moved into `70_moratorium.sh` as environment
  variables (`MISE_MINIMUM_RELEASE_AGE`, `NPM_CONFIG_*`, `UV_EXCLUDE_NEWER`,
  `PIP_*`, `PNPM_*`). `deploy.sh` no longer mutates other tools' config files.
- **Consequences:** Much safer — no clobbering of user/tool-owned config, and the
  policy travels with the shell, not with the install host. Good simplification.
- **Status note (2026-11-18, DR-038):** still env-var-only, but split by intent
  into `70_moratorium.sh` (delay), `72_hardening.sh` (refusal) and `10_env.sh`
  (cosmetics) so no file mixes two policies again.
- **Status note:** narrow exception: `deploy.sh` now runs the allowlisted
  `atuin config set search.shells all` so Atuin's interactive search does not
  hide bash history from zsh and vice versa. The dotfiles still never rewrite
  tool config directly; Atuin edits its own file with its comment-preserving
  CLI, and no other tool config is mutated at deploy time.

## DR-012 | `VIRTUAL_ENV_DISABLE_PROMPT=1` | Accepted, not applied | 2025-12-02

- **Context:** Python venvs prepend `(venv)` to the prompt automatically.
- **Decision:** Disable that so the prompt stays under our control.
- **Status note (2026-09):** the variable is currently **commented out** in
  `70_moratorium.sh`, so venv prompts are shown by the tool. Re-enable there
  if the prompt should own it.
- **Consequences:** Cosmetic; fine if you render the venv yourself.

## DR-013 | Duplicate `profile.d/70_moratorium (1).sh` | Resolved (deleted) | 2025-06-06

- **Context:** A Windows-style "copy (1)" duplicate of `70_moratorium.sh` was
  present untracked in the tree.
- **Consequences:** The entrypoint glob (`profile.d/*`) **also sourced this
  file**, setting the moratorium env vars twice (idempotent, but clutter, and the
  space-in-filename is ugly/fragile for tooling).
- **Resolution (2026-07):** Deleted. The real `70_moratorium.sh` remains the only
  source.

## DR-014 | `80_path.sh` replaces `PATH` wholesale on non-cloud hosts | Accepted | 2025-04-23

- **Context:** Cloud shells (Google/AWS Cloudshell, Termux) pre-build a correct
  `PATH` we must not disturb ("don't mangle cursed $PATH").
- **Decision:** When *not* in a known cloud/termux environment, `PATH` is reset
  to a fixed, explicit list (`mise/shims` first, then `/usr/local/...`,
  `/usr/...`) plus a handful of optional dirs.
- **Consequences:** Predictable, minimal `PATH` on desktops/servers — but it
  **drops** entries added elsewhere (e.g. `/snap/bin`, `/usr/games`, distro
  additions, GUI session PATH). The stock per-user dirs (`~/.local/bin`,
  `~/bin`, `~/.bin`, `~/.shortcuts`) are deliberately never re-added — see
  DR-033. Usually fine for a dev CLI user; worth noting that it is a hard
  reset, not a merge.
- **Status note (2026-11-18, DR-038):** `ANDROID_HOME` moved out of this file
  into `10_env.sh`; `80_path.sh` now owns PATH and nothing else.

## DR-015 | Single unified entrypoint `src-dotfiles.sh` | Accepted (applied) | 2026-07

- **Context:** The four shell rc files (`bash_profile.bash`, `bashrc.bash`,
  `zprofile.zsh`, `zshrc.zsh`) were byte-identical in pairs and only looped
  `profile.d/`. Maintaining four copies is needless duplication.
- **Decision (applied):** Replaced them with one POSIX entrypoint,
  `src-dotfiles.sh`, copied to all four rc targets by `deploy.sh`/`README`. It
  loops `profile.d/` and, under zsh, wraps each `*.sh` source in `emulate -L ksh`
  so POSIX snippets keep working while their exports still escape into the shell.
- **Consequences:** One source of truth for startup. The `*.sh`/`*.bash`/`*.zsh`
  split (DR-002) is unchanged. The entrypoint is dash-clean, so it can later be
  dropped into `/etc/profile.d` if native packaging is revisited. Because it is
  *copied* (not symlinked) to the home targets, each rc file stays self-contained.

---

## DR-016 | Allowlist atuin install locations in `70_history.{bash,zsh}` | Accepted (applied) | 2026-07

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
- **Status note (2026-11-22, DR-050):** the trusted list also includes atuin
  binaries under the mise install roots, for hosts where mise exposes the
  tool without creating a shim.

## DR-017 | Canonical interactive guard (`$-`) for shell-specific snippets | Accepted (applied) | 2026-07

- **Context:** Shell-specific snippets (atuin in `70_history.{bash,zsh}`, keybinds
  in `90_navigation.zsh`) must only run in interactive shells. The atuin snippets
  already used the canonical `case "$-" in *i*)` test; `90_navigation.zsh`
  instead gated on `[ -n "$PS1" ]` (a weaker proxy).
- **Decision:** Rewrite `90_navigation.zsh` to use the same pattern as the atuin
  snippets — `if [ -n "$ZSH_VERSION" ]; then case "$-" in *i*)`, keeping its
  existing `TERM = xterm-256color` restriction (the keybinds are only meaningful
  on that terminal type).
- **Consequences:** All shell-specific snippets now use one uniform, robust
  interactivity test (`$-` contains `i`), so none fire in non-interactive sessions
  (`ssh host command`, `scp`, CI). The `TERM` filter on the navigation binds is
  retained.
- **Status note (2026-09):** applied to `40_completion.{bash,zsh}` as well
  (they still gated on `$PS1`); `90_navigation.zsh` also got its shell
  exclusivity `else` split from the TERM check — under zsh with a non-xterm
  TERM it must not print the wrong-shell warning (DR-034).

## DR-018 | Defense-in-depth for shell-exclusive snippets | Accepted (applied) | 2026-07

- **Context:** `profile.d/` mixes POSIX `.sh` snippets (sourced by every shell)
  with shell-exclusive `.bash` and `.zsh` snippets. A `.bash` file must never
  run under zsh (and vice-versa): its body uses bashisms/zshisms (`source <(…)`,
  `compinit`, `bindkey`, `atuin init bash/zsh`, …) that error or misbehave in the
  wrong interpreter.
- **Decision:** Enforce shell exclusivity in **two layers**, plus a warning:
  1. **Entrypoint extension filter** — `src-dotfiles.sh` only sources `.bash`
     files when `BASH_VERSION` is set and `.zsh` files when `ZSH_VERSION` is set,
     so a shell-exclusive file is never even *read* by the wrong shell.
  2. **Per-file shell guard** — every `.bash` file wraps its body in
     `if [ -n "$BASH_VERSION" ]; then …`, and every `.zsh` file in
     `if [ -n "$ZSH_VERSION" ]; then …`, as a second, independent check.
  3. **Wrong-shell warning** — each shell-exclusive file adds an `else` branch
     that does `printf '%s\n' "dotfiles: <shell>-only snippet sourced under a
     non-<shell> shell; skipping" >&2`, surfacing accidental wrong-shell
     sourcing on stderr instead of failing silently.
- **Consequences:** Three independent safeguards; the body executes only when
  both the entrypoint and the file's own guard agree the shell is correct, and
  any violation is reported on stderr. `.sh` files are intentionally exempt
  (they are POSIX and must run everywhere). The per-file guard and warning
  remain correct even if `src-dotfiles.sh`'s filtering changes or the file is
  sourced manually — true defense-in-depth.

## DR-019 | Unset internal/temporary variables to avoid leaking into the shell | Accepted (applied) | 2026-07

- **Context:** Several `profile.d` snippets assign helper variables while
  running (loop counters, discovered binary paths, function parameters — which
  are global in POSIX `sh`/`dash` — `mise use` attempt flags, …). Sourced at
  login, these would otherwise persist in the interactive shell environment.
- **Decision:** Every snippet `unset`s its internal temporaries before leaving
  its scope: `cand`/`mise_attempted`/`atuin_bin` in the atuin loops
  (`70_history.{bash,zsh}`), `default`/`target` and the `merge_history` function
  in `70_history.sh`, `gnome_env` in `10_wsl2.sh`, `dir` in `80_path.sh`,
  `default_oci` in `60_containers.sh`, `bash_completion` in `40_completion.bash`,
  and `rc`/`_src_one` in `src-dotfiles.sh`. Intentional environment exports
  (`PATH`, `*_HISTORY`, `OCI_*`, `KUBECONFIG`, `NPM_CONFIG_*`, `PIP_*`, `UV_*`,
  `MISE_*`, `GNOME_KEYRING_CONTROL`, `ANDROID_HOME`, …) are deliberately left
  set.
- **Consequences:** No internal scratch variable leaks into the interactive
  shell. The cleanup is idempotent and cheap, and does not affect the exported
  configuration the snippets exist to establish.

## DR-020 | Source distro/system bashrc in `20_core.bash` | Accepted | 2026-07

- **Context:** Our dotfiles own the rc flow (DR-004/DR-015), replacing the
  stock `~/.bashrc`, which on most distros sources `/etc/bashrc` (and distro
  completion/`profile.d`) and cloud shells inject their own rc. Without
  re-sourcing those, distro-provided setup (prompt, completions, PATH extensions,
  cloud-shell hooks) would be silently lost.
- **Decision:** `20_core.bash` (guarded on `BASH_VERSION`, DR-018) sources the
  relevant system-wide rc files when readable:
  - `/etc/bashrc` (Fedora/RHEL and friends),
  - Termux's `$PREFIX/etc/bash.bashrc`,
  - Google Cloud Shell's `/google/devshell/bashrc.google`,
  - Oracle Cloud Shell's `/etc/bashrc.cloudshell`.
  Each is `-r`-guarded so absent files are skipped.
- **Consequences:** Distro and cloud-shell environment setup is inherited even
  though the dotfiles supply the rc. Safe and idempotent; no-op on systems
  lacking those files. The file is bash-only, so the body never runs under zsh
  (DR-018).

## DR-021 | Programmable completion setup in `40_completion.{bash,zsh}` | Accepted | 2026-07

- **Context:** Interactive shells want tab-completion for the CLI tools in use
  (kubectl, mise, uv/uvx, brew). Each tool ships its own completion
  script, but since the dotfiles own the rc flow these must be wired up
  explicitly. (atuin's advanced command-history management is the related
  facility but lives in `70_history.{bash,zsh}` — see DR-016.)
- **Decision:** `40_completion.bash`/`40_completion.zsh` (guarded on
  `BASH_VERSION`/`ZSH_VERSION`, interactive-only, DR-017/DR-018) discover each
  tool via an allowlist cascade and wire up its completion:
  - **Cascade order** (mirrors DR-016's atuin allowlist — no arbitrary `$PATH`):
    per tool, `mise` user shim -> system `mise` shim (`MISE_SYSTEM_DATA_DIR` /
    `/usr/local/share/mise`) -> `brew` -> system (`/usr/bin`); `mise` itself
    uses the shorter `brew` -> system cascade.
  - `brew shellenv` (bash/zsh) puts brew's completions on `PATH`.
  - the bash-completion framework (`/etc/profile.d/bash_completion.sh` and
    linuxbrew's `bash_completion.sh`, else sourcing linuxbrew's
    `bash_completion.d/*`).
  - `mise activate bash/zsh`, `uv`/`uvx` shell-completion (bash/zsh) via
    the discovered binaries.
  - kubectl completion via `source <(kubectl completion bash/zsh)` (process
    substitution — the reason this file is shell-specific, DR-002).
- **Consequences:** Tab-completion works for those tools in interactive bash and
  zsh. The `source <(…)` step is a bashism/zshism, so this stays in `.bash`/`.zsh`
  rather than `.sh`; it is interactive-gated and defended by DR-018. atuin
  history (search/stats/sync) is configured separately under DR-016.

## DR-022 | Git Bash / MSYS2 (Win32) coverage: `.exe` shims, Windows-owned PATH | Withdrawn (DR-038) | 2026-07

> Part 1 (`.exe` fallback) superseded by DR-028 — the fallback was simplified
> to embedding the `.exe` spelling in the Windows-only candidates.

- **Context:** The dotfiles now run in Git Bash / MSYS2 bash on Win32, with
  scoop as the userland package manager. Two Windows facts break the naive
  port: (1) scoop shims are PE binaries — `~/scoop/shims/atuin.exe` exists but
  `~/scoop/shims/atuin` does not, so the allowlists' `[ -x ]` probes silently
  miss atuin, uv, kubectl, mise, …; (2) PATH is owned by Windows (System32,
  per-user dirs, scoop), so the DR-014 wholesale reset would make native
  executables unreachable. Three more differences matter: native tools read
  `;`-separated lists (kubectl's `KUBECONFIG`) not `:`, msys2/Git Bash ship
  their system bashrc as `/etc/bash.bashrc` (not Fedora's `/etc/bashrc`), and
  there is usually no zsh, so the `.zshrc`/`.zprofile` deploy targets would
  litter the Windows profile.
- **Decision:**
  1. **`.exe` fallback everywhere** — the atuin allowlist
     (`70_history.{bash,zsh}`) and the completion cascade (`40_completion.bash`)
     first probe the candidate, then `$cand.exe` (a no-op on POSIX where no
     such files exist); the mise-shim auto-provision pattern became
     `*/mise/shims/atuin*` so a normalized `atuin.exe` still matches. Scoop's
     shim dir (`"${SCOOP:-$HOME/scoop}/shims"`) and mise's Windows data dir
     (`"${LOCALAPPDATA:-$HOME/AppData/Local}/mise"` — `shims/` for per-tool
     shims, `bin/mise.exe` for the standalone binary) join each cascade.
  2. **PATH ownership** — `80_path.sh` detects Win32 (`uname -s` →
     `*MINGW*|*MSYS*|*CYGWIN*`) and never resets PATH; it only appends
     `${SCOOP:-$HOME/scoop}/shims` when missing and exports `SCOOP`.
  3. **System bashrc** — `20_core.bash` also sources `/etc/bash.bashrc`
     (msys2 / Git Bash; on Debian/Ubuntu this closes the DR-020 gap where the
     distro bashrc was never sourced because the dotfiles own `~/.bashrc`).
  4. **KUBECONFIG separator** — `60_containers.sh` joins config paths with
     `;` on Win32 (kubectl.exe is a native binary).
  5. **deploy** — `deploy.sh` writes the zsh entrypoints only when
     `command -v zsh` succeeds and uses `$HOME` expansions instead of `~`.
- **Consequences:** The same `profile.d/` flow runs unmodified in Git Bash:
  scoop-installed tools are discovered and their completions/atuin hook wired
  up, Windows PATH (and thus native executables) survives, and no stray zsh
  files appear in `%USERPROFILE%`. Cost: a few extra `uname -s` calls per
  snippet and one extra `-x` stat per candidate on every platform (cheap).
  Windows-specific branches are all `case`/`-d`/`-r`-guarded and inert on
  POSIX. Caveat: if `SCOOP` or `LOCALAPPDATA` is exported in Windows style
  (`C:\...`), the `-x` probes assume msys path conversion; leaving them
  unset (the default) avoids that entirely.

## Cross-cutting note for packaging (feeds DR-001/DR-002)

`/etc/profile` on Debian/Fedora loops `/etc/profile.d/*.sh` **under dash**, and
only for **login** shells. Critically, **Debian's `/etc/zsh/zprofile` does NOT
source `/etc/profile`** (Fedora/Silverblue's does). So a pure `/etc/profile.d`
drop-in covers bash/ksh login everywhere and zsh login on Fedora, but **not zsh
on Debian**, and **never non-login interactive shells**. Any packaging plan must
therefore still install per-user entrypoints (`~/.bashrc`, `~/.zshrc`, …) —
`/etc/profile.d` is a bonus for login shells, not a complete replacement.

## DR-023 | Win32 artifact resolution: mise's Windows data dir (`%LOCALAPPDATA%\mise`) | Withdrawn (DR-038) | 2026-07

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

## DR-024 | XDG_* vars stay at Unix-y defaults on Win32 (no remap) | Withdrawn (DR-038) | 2026-07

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
## DR-025 | bash-preexec: superseded by atuin's bundled copy (≥ 18.18.x) | Resolved (deleted — see DR-037) | 2026-07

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

## DR-026 | Mise-shim probes are gated on `command -v mise` | Accepted (applied) | 2026-07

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
- **Status note (2026-09, DR-034):** the "mise is on PATH whenever its shims
  exist" assumption does not hold at 40/70 snippet time — snippets run before
  `80_path.sh`, so a fresh login with a script-installed mise (no brew/system
  mise on PATH) failed the `command -v mise` gate and skipped all mise-shim
  completions. The gate now also accepts a mise binary found by the
  allowlisted `_dotfiles_mise` probe (which gained the standalone POSIX
  locations `~/.local/bin/mise` and `$XDG_DATA_HOME/mise/bin/mise`).

## DR-027 | Termux startup chain: idempotency guard in src-dotfiles.sh | Accepted (applied) | 2026-07

- **Context:** On Termux, `bash --login` reads `$PREFIX/etc/profile`, which
  sources `~/.bashrc` when the shell is interactive and not in posix/sh mode.
  The dotfiles flow then re-enters the chain twice: `20_core.bash` sources that
  same profile (to get Termux env in non-login shells), and the profile sources
  `~/.bashrc` again → unbounded recursion; separately, bash (login) also reads
  `~/.bash_profile` after `/etc/profile` → every snippet would run twice.
- **Decision:** Add an idempotency guard at the top of `src-dotfiles.sh` —
  `DOTFILES_SOURCED=1` after an early `return` on re-entry (POSIX; works when
  sourced by bash/dash/zsh, `|| exit 0` covers accidental direct execution).
  The variable is deliberately not unset so it survives across the rc files
  sourced in one shell process. Keep deploying `~/.bash_profile` on Termux: it
  is the only entrypoint for non-interactive login shells (ssh 'cmd'), and the
  guard makes the login double-read a no-op. `20_core.bash` keeps sourcing
  `$PREFIX/etc/profile` — with the guard, the profile's own re-entry into
  `~/.bashrc` stops at the first hop.
- **Consequences:** No behavior change elsewhere — login shells read exactly
  one of `.bash_profile`/`.bashrc` on normal platforms, so the guard never
  fires there. A manual `source ~/.bashrc` in an already-loaded shell is now a
  no-op until `unset DOTFILES_SOURCED`. Recursion is broken at the first
  re-entry hop, so snippet side effects (PATH, eval'd `atuin init`, …) happen
  exactly once per shell.

## DR-028 | Win32 `.exe` spelling embedded in Windows-only candidates | Withdrawn (DR-038) | 2026-07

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

## DR-029 | Win32 PATH gains mise's Windows dirs (bin + shims) | Withdrawn (DR-038) | 2026-07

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

## DR-030 | PowerShell entrypoint: src-dotfiles.ps1 + profile.d/*.ps1 | Withdrawn (DR-038) | 2026-07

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

## DR-031 | PowerShell kubectl completion: profile.d/40_completion.ps1 | Withdrawn (DR-038) | 2026-07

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

## DR-032 | Dynamic KUBECONFIG in PowerShell: profile.d/60_containers.ps1 | Withdrawn (sh rule kept, DR-038) | 2026-07

- **Context:** `60_containers.sh` builds KUBECONFIG from
  `$HOME/.kube/config.d` and already handles the Win32 list separator (`;`
  for native kubectl.exe, `:` elsewhere). Native PowerShell had no equivalent.
- **Decision:** Add `profile.d/60_containers.ps1` with the same rule: if
  `$HOME\.kube\config.d` exists (container check), `$env:KUBECONFIG` is the
  list of its files joined by `;` on Windows_NT, `:` otherwise; never unset or
  clobbered when the directory is missing. Two deliberate deltas from the sh
  version, documented in the file: the list is `Sort-Object Name`-sorted
  (deterministic, unlike `find`'s directory-entry order) and has no trailing
  separator (kubectl treats empty entries as "no file" either way — the sh
  version's trailing separator is harmless but noisy). `$HOME` (the automatic
  variable) is used instead of `$env:USERPROFILE` so the snippet is
  cross-platform like its sh counterpart.
- **Consequences:** Git Bash and native PowerShell produce the same KUBECONFIG
  set from the same config.d; order is now deterministic on both flows
  (sh side remains as-is). No other behavior change.

## DR-033 | Stock per-user extension points intentionally not honored (`~/.bashrc.d`, `~/.local/bin`, `~/bin`, `~/.bin`, `~/.shortcuts`) | Accepted (applied) | 2026-08

- **Context:** `deploy.sh` copies `src-dotfiles.sh` over the skel
  `~/.bashrc` (and the other three rc targets). The Fedora-family skel
  `.bashrc` (verified against the Bazzite dump) then does two things the
  dotfiles never do: it sources `~/.bashrc.d/*` as a per-user extension
  point, and it prepends `$HOME/.local/bin` + `$HOME/bin` to PATH. Termux
  setups commonly extend the same idea with `~/.bin`; `~/.shortcuts` and
  `~/.shortcuts/tasks` are Termux:Widget's script dirs (foreground
  shortcuts / background tasks — see `docs/requirements.md` §2.1 and
  `docs/system.md` §3) and are
  likewise never on PATH.
- **Decision:** Both are intentionally dropped, not oversights. The single
  supported extension point is `~/dotfiles/profile.d/` — every `*.sh`,
  `*.bash`, `*.zsh` and `*.ps1` snippet there is sourced by every shell
  behind the DR-027 guard, regardless of distro. Honoring `~/.bashrc.d` in
  addition would create a second, distro-specific extension mechanism that
  only some platforms have; anything that would have lived in `~/.bashrc.d`
  belongs in `profile.d/` instead. Likewise `80_path.sh`'s DR-014 reset
  deliberately keeps `~/.local/bin`, `~/bin`, `~/.bin`, `~/.shortcuts` (and
  installer dirs like `.dotnet/tools`) out of its candidate list — see the
  commented-out entries in `80_path.sh`. Tools that drop binaries into
  `~/.local/bin` are still reachable at their own level: the atuin
  allowlist probes known install locations (mise shims, brew, Termux,
  `/usr/bin`), never the bare `~/.local/bin` dir.
- **Consequences:** On the first deploy, skel snippets that relied on
  `~/.bashrc.d` stop loading (their effects vanish until migrated into
  `profile.d/`), and the skel's PATH entries are gone on DR-014 hosts
  (Silverblue, WSL2, Debian, …). On Termux and cloud shells the reset is
  skipped, so nothing is dropped there. This is a deliberate trade for one
  predictable extension point and one predictable PATH.

## DR-034 | Consistency fix batch: history leak, completion gating, lint, PS hygiene | Accepted (applied) | 2026-09-17

- **Context:** An audit found (a) `merge_history` echoed legacy history files
  to the terminal at login (`tee` mirrors stdin to stdout), (b) the
  bash-completion framework was probed with `-x` although it is *sourced* —
  distro packages install `/etc/profile.d/bash_completion.sh` 0644, so it
  never loaded on Silverblue/Bazzite, (c) `90_navigation.zsh` printed the
  wrong-shell warning under zsh whenever TERM was not xterm-256color, (d)
  `lint.sh` globbed `*sh`, so shellcheck errored (SC1071) on every `.zsh`
  file and lint could never pass, (e) `60_containers.{sh,ps1}` clobbered an
  inherited `KUBECONFIG` with an empty string when `~/.kube/config.d` existed
  but was empty, and (f) `50_ip.sh` ran on every non-interactive shell
  (`ssh host cmd`), writing to shared storage.
- **Decision:**
  1. `merge_history` uses `tee -a -- "$target" >/dev/null`.
  2. Framework probe is `-r` (the adjacent linuxbrew check already was).
  3. The shell-exclusivity `else` in `90_navigation.zsh` is separated from
     the TERM check; a non-xterm TERM under zsh is a silent no-op.
  4. `lint.sh` checks only `*.sh`/`*.bash` with shfmt/shellcheck, runs
     `zsh -n` over `*.zsh`, truncates `report.txt` per run, uses portable
     `date +%F`, and propagates tool failures as its exit status. Default
     `*) : ;;` cases were added where shellcheck wanted them (SC2249).
  5. `KUBECONFIG` is only set when the config.d listing is non-empty.
  6. `50_ip.sh` is interactive-only (`case "$-" in *i*)`).
  7. PowerShell scratch variables are removed after use
     (`src-dotfiles.ps1`, `40_completion.ps1`, `70_history.ps1`,
     `60_containers.ps1`) — extending DR-019's hygiene to the PowerShell
     flow.
  8. `40_completion.bash` and `40_completion.zsh` moved to the canonical
     `case "$-" in *i*)` guard (completing DR-017), and the mise-shim trust
     gate now also accepts a mise binary found by `_dotfiles_mise`, which
     gained the standalone POSIX locations (`~/.local/bin/mise`,
     `$XDG_DATA_HOME/mise/bin/mise`) — fixing the DR-026 first-login gap.
- **Consequences:** First-login completion discovery works for
  script-installed mise; no history dump, no false warnings, no empty
  KUBECONFIG clobber; lint is deterministic and able to pass (exit 0).
  Costs: `50_ip.sh` no longer refreshes `ip.json` from non-interactive
  shells (acceptable — the consumer reads it from interactive sessions);
  the KUBECONFIG no-trailing-separator/sorted-sh side now matches DR-032's
  documented PowerShell behavior more closely, except the sh side keeps its
  unsorted `find` order.

## DR-035 | Documentation set: BRD / SRD / TDD plus the decision log | Accepted (applied) | 2026-09-17

- **Context:** `README.md` had grown into a monolith mixing three document
  types: requirements material (scope, supported environments, accepted
  limitations and risks), systems-reference material (startup chains,
  component inventory, runtime behavior) and design material (mechanisms,
  install/lint procedures). The DR log carried the rationale but nothing
  stated the documentation architecture itself.
- **Decision:** the documentation is split by audience into three types in
  `docs/`, plus the decision log:
  - `docs/requirements.md` (BRD) — *what* the dotfiles must achieve and
    where: scope matrix, accepted limitations per environment, functional
    and non-functional requirements, non-goals, accepted risks;
  - `docs/system.md` (SRD) — *how* the system works: components, startup
    chains per environment, the `profile.d/` contract, tool wiring, data
    and side effects, deploy/lint/embed procedures;
  - `docs/design.md` (TDD) — *why* it is built this way: mechanisms,
    constraints, invariants, gotchas, grouped by DR-###;
  - `DECISIONS.md` — the dated decision log (ADR-lite); the single source
    for every DR-### reference.
  `README.md` is an index into these, not a content home. Documentation
  drift is tracked in `docs/known-issues.md`.
- **Boundary looseness (deliberate):** the types are kept as guidance, not
  straitjackets. The BRD may cite DR numbers, env vars and file names, and
  the SRD may cover repo tooling (`lint.sh`, `embed.mjs`/`unembed.mjs`) —
  with a single owner-developer as the only stakeholder, a purist BRD would
  be empty formalism and the whole repo *is* the system. If the audience
  ever broadens, tighten the boundaries then.
- **Consequences:** three content files can drift from each other and from
  the code; mitigated by `docs/known-issues.md` (working list of
  discrepancies, entries removed once fixed and recorded in a DR). The
  decision log remains the single authoritative record; the three types are
  views over it, not alternative sources of truth.

## DR-036 | Termux `shortcuts/tasks/*.sh` maintained as real files, deployed via `cp` | Accepted (applied) | 2026-09-19

- **Context:** The two Termux:Widget background tasks (sshd restart, ip.json
  refresh) shipped as un-lintable heredoc copies inside `deploy.sh` — the
  bodies were invisible to `lint.sh`, drift-prone, and duplicated the logic of
  `profile.d/50_ip.sh`. The doc chain still claimed the Termux scaffolding was
  "empty dirs, nothing is populated", and the DR-016 invariant said
  `deploy.sh` only ever copies `src-dotfiles.sh`.
- **Decision:** Maintain the tasks as real, lintable script files under
  `shortcuts/tasks/` (`sshd.sh`, `ip.sh`) and have `deploy.sh` copy them
  verbatim into `~/.shortcuts/tasks/` (chmod 700) on Termux only. `ip.sh`
  bundles `profile.d/50_ip.sh`'s Markor JSON write (minus the interactive-only
  guard — widget tasks are non-interactive) plus an IPv4 toast (jq preferred,
  awk fallback). The tasks source `src-dotfiles.sh` like any Termux entrypoint
  so PATH/PREFIX are available. `lint.sh`'s existing `*.sh` glob already
  covers the new directory, so the tasks are linted with the rest of the repo
  (SC1090 on the dynamic source suppressed with `source=/dev/null`, SC2312 on
  the toast handled with `|| true`).
- **Consequences:** The heredoc copies (and the `termux-shortcuts.html`
  embedding) are gone — one source of truth, real diffs, linted. The stale
  "nothing is populated" doc claims and the DR-016 invariant wording were
  updated accordingly. `deploy.sh` remains idempotent (cp over identical
  content is a no-op); non-Termux hosts still skip the branch entirely.

## DR-037 | Drop vendored `bash-preexec.sh` (atuin ≥ 18.18 floor) | Accepted (applied) | 2026-09-19

- **Context:** The repo vendored rcaloras' `bash-preexec.sh` (V0.6.0, MIT) at
  the root as the preexec backend for `70_history.bash`, with DR-025 keeping it
  as a fallback for atuin < 18.18.x. Termux — the oldest environment in scope —
  ships atuin 18.19.0; everywhere else atuin is ≥ 18.18.x by construction. Two
  problems surfaced:
  1. The vendored V0.6.0 is functionally an old snapshot; atuin ≥ 18.18 bundles
     its own V0.7.0 bash-preexec (compiled in, `BASH.preexec`) and auto-loads
     it **only when no other preexec backend is present**. Sourcing the vendored
     copy first set `bash_preexec_imported`, so atuin skipped its newer,
     history-reliable builtin — leaving Termux on the old, fragile path.
  2. The file was third-party foreign code (DR-010) now redundant everywhere in
     scope.
- **Decision:** Delete `bash-preexec.sh` and the sourcing block in
  `70_history.bash`. With no external backend loaded, atuin ≥ 18.18 auto-loads
  its bundled V0.7.0 at `atuin init` time — the only, correct backend. DR-010
  flips to "Resolved (deleted)", DR-025 to "Resolved (deleted — see DR-037)".
- **Consequences:** One fewer vendored dependency; history capture on Termux
  (and everywhere) now uses atuin's bundled, history-reliable bash-preexec
  V0.7.0 instead of a stale external copy. The 18.18 floor is now a hard
  requirement for the atuin path (already true in every supported environment);
  anyone on an older atuin gets `atuin init bash`'s legacy fallback (or should
  upgrade). Docs (`docs/system.md` §7 atuin wiring, `docs/design.md` §5
  tool-discovery, README credits, REQ-2/REQ-7 scope) were updated to remove
  the vendored-file mentions.

## DR-038 | Prune native-Windows support; one caching/trottling story; gating + startup-cost batch | Accepted (applied) | 2026-11-18

- **Context:** An audit of the whole startup system found (a) *asymmetry* —
  four near-copies of the allowlist cascade that had silently **diverged**
  (the zsh cascade had lost every Windows candidate and the DR-026
  mise-shim trust gate), plus a PowerShell flow that wired only kubectl
  where bash/zsh wired five things; (b) *cost* — an interactive bash login
  measured **106–114 ms** against a 3 ms bare-shell baseline, of which
  ~22 ms was privileged WSL2 work repeated on every interactive shell and
  ~85 ms was three tool-generated completion blobs; (c) *scope drift* — a
  supported-environment matrix with Git Bash/MSYS2/Cygwin and two
  PowerShell generations, none of it exercised by the owner, all of it
  duplicated per shell.
- **Decision:**
  1. **Native Windows shells are out of scope.** Deleted
     `src-dotfiles.ps1`, `profile.d/{40_completion,60_containers,
     70_history}.ps1`, every `.exe` candidate, every `%LOCALAPPDATA%` /
     `scoop` candidate, the Win32 PATH branch in `80_path.sh` (and with it
     the only `uname` call), and the Win32 `;` KUBECONFIG separator.
     DR-022/023/024/028/029/030/031/032 are withdrawn. **WSL2 is
     unaffected** — it is a Linux guest and still first-class.
  2. **The mise-shim trust gate (DR-026) now exists in both completion
     snippets.** `40_completion.bash` and `40_completion.zsh` carry a
     byte-identical cascade + gate; `kubectl` is wired with
     `eval "$(…)"` in both (no process substitution, one less bashism).
  3. **One interactivity test.** `10_wsl2.sh` moved from `$PS1` to the
     canonical `case "$-"` guard (completing DR-017); the gate now covers
     the keyring bootstrap too, and everything privileged sits inside it.
  4. **One per-boot stamp for the whole WSL2 privileged block** —
     `.dotfiles-wsl-<boot_id>-<uid>` in `XDG_RUNTIME_DIR` (or `/tmp`;
     `boot_id` keeps a `/tmp` fallback from surviving a reboot). It
     subsumes the old fstrim-only stamp (one artifact instead of two) and
     removes ~22 ms of `sudo`/`findmnt` forks per interactive shell:
     measured 2×`sudo` ≈ 9 ms each, 2×`findmnt` ≈ 2 ms each.
  5. **`70_history.sh` no longer forks `mkdir` every shell** — two
     in-shell `-d` tests instead (≈1.5 ms saved, and still self-healing;
     no throttle stamp, which would have stopped repairing a deleted dir).
  6. **`50_ip.sh` is deleted.** `ip.json` is written only by the
     Termux:Widget background task `shortcuts/tasks/ip.sh` (DR-036), so no
     shell startup writes to synced storage any more (DR-009 unchanged as a
     risk statement; DR-034's interactive guard for that snippet is moot).
- **Consequences:** line count and shell-specific surface both shrink
  (five snippets and one entrypoint deleted; the two cascade copies are now
  provably identical — but they are deliberately **not** merged, see DR-040). Startup is measurably cheaper on WSL2 and slightly
  cheaper elsewhere. Cost: native Windows users lose support entirely —
  WSL2 is the supported path there; and the WSL2 privileged self-repair
  window widens from "every interactive shell" to "once per boot", which is
  the right granularity for mounts/tmpfs ownership that cannot drift
  between boots. The remaining (b)/(c) findings from the audit — cascades
  duplicated between bash and zsh, `70_moratorium.sh` muxing policy areas,
  platform detection repeated in three files, kubectl split between
  `40_completion.*` and `60_containers.sh` — are deliberately deferred, not
  forgotten.
- **Status note (2026-11-18, follow-up):** the clarity half of that list is now
  applied — `70_moratorium.sh` split into delay / refusal / cosmetics
  (`70_moratorium.sh`, `72_hardening.sh`, `10_env.sh`), `ANDROID_HOME` moved
  out of `80_path.sh`, and `60_containers.sh` renamed to `60_kubeconfig.sh`.
  Still deferred: the discovery cascade duplicated between bash and zsh (now
  cheap to share, DR-043), and platform detection in `20_core.bash` vs
  `80_path.sh`. Hoisting the per-file shell/interactivity gates into
  `src-dotfiles.sh` via a filename convention is *researched only*; see
  [docs/execution-map.md](docs/execution-map.md).

## DR-039 | Hoist per-snippet shell/interactivity gates into `src-dotfiles.sh` via a filename convention | Proposed | 2026-11-18

- **Context:** after DR-038 the gating boilerplate is 6 `case "$-" in *i*)`
  blocks and 6 shell-exclusivity blocks (3 file pairs) spread over 9 snippets,
  each of which therefore starts with plumbing instead of content. The
  entrypoint already filters by extension, so it is the natural single
  gatekeeper.
- **Proposal:** name-encode the gate — `NN_name.int.sh` / `.int.bash` /
  `.int.zsh` — and let `src-dotfiles.sh` decide, from `$-` and
  `$BASH_VERSION`/`$ZSH_VERSION`, whether to source a file at all. Keep one
  `df_wrong_shell` helper for the manual-sourcing case. Alternatives assessed
  and dismissed: directory split (`profile.d/always/` + `profile.d/interactive/`
  breaks the single numeric ordering that is DR-001's whole scheme); header
  manifest (a `read`/`case` per file per shell *and* still per-file
  boilerplate). Full analysis and trade-offs:
  [docs/execution-map.md](docs/execution-map.md) §8.
- **Consequences if applied:** ~25 lines of boilerplate gone, one place to
  change gate semantics, and the interactive set becomes greppable
  (`ls profile.d/*.int.*`). Cost: DR-018's second defence layer disappears
  (a manually sourced file runs ungated) and NFR-4 must be amended; `lint.sh`
  needs no change (`*.int.sh` still ends in `.sh`). **Not applied:** the gates
  cost nothing measurable at runtime, so the only argument is authoring
  hygiene, and the risk lands exactly on the defence-in-depth edge.

## DR-040 | Keep bash and zsh snippets separate — no merge into `.sh` | Accepted (merge rejected) | 2026-11-18

- **Context:** DR-038 made `40_completion.{bash,zsh}` and
  `70_history.{bash,zsh}` byte-identical apart from the framework block and the
  shell word in the generated blob, which made a merge into a single `.sh`
  snippet look mechanical (and it was proposed as such).
- **Decision:** do not merge. `.sh` = POSIX-only logic; `.bash`/`.zsh` =
  shell-generated wiring (`compinit`/`bindkey`, `eval "$(<tool> init|activate
  <shell>)"`). Any future merge must first pass the probe in
  [docs/execution-map.md](docs/execution-map.md) §9.
- **Evidence (measured 2026-11-18, zsh 5.9):** a `.sh` snippet is sourced under
  `emulate -L ksh` in zsh (DR-003). Evaluating `uv generate-shell-completion
  zsh` inside that scope emits `bad output format specification` once per
  completion function — the blob guards itself with
  `(( $+functions[_uv_commands] ))`, and `KSH_ARRAYS` turns `$+functions[x]`
  into `${+functions}` plus a literal `[x]` (`(( 1[x] ))`). The completion still
  registers via `compdef`, so the breakage is silent until tab completion is
  used. The same class of failure applies to `atuin init zsh` and
  `mise activate zsh`.
- **Second reason:** the two history paths are not equivalent. Bash has no
  native `preexec`, so atuin's bash integration installs `PROMPT_COMMAND`/
  preexec machinery, while zsh has native `precmd`/`preexec`. The bash path is
  the one whose failure history is documented in
  [docs/execution-map.md](docs/execution-map.md) §10 (now diagnosed in DR-044 as
  a hook-time resolution problem, not init ordering) — a merged body would
  conflate two different hook mechanisms.
- **Consequences:** the duplicate *cascades* remain duplicated. The shareable
  part is the pure discovery cascade (a POSIX function), which depends on the
  deferred helper-lib decision (b/c) and does not require a merge.

## DR-041 | Lazy completions: `$fpath` autoload for zsh, a self-replacing stub for bash, one throttled refresh | Accepted (applied) | 2026-11-18

- **Context:** after DR-038 the startup budget is dominated by generated
completion blobs. Measured 2026-11-18: bash chain 106–114 ms (bare 3 ms),
zsh chain **196 ms** (bare 8 ms); on zsh `eval "$(uv
generate-shell-completion zsh)"` alone is 103 ms, of which ~85 ms is the
eval — the spawn is the smaller half.
- **Proposal:** zsh — write the generated `#compdef` files once into
  `$XDG_DATA_HOME/zsh/site-functions/` and let `compinit` autoload them on
  first completion (measured: 25 ms, identical to bare `compinit`, with
  `_comps[uv]=_uv` verified). Refresh that directory behind the run-guard the
  task asked for at the start of this work — at most once per T *or* every N
  startups, invalidated by binary mtime/version. bash — no lazy autoload
  exists, so keep `eval` and optionally source a cached blob file (removes the
  spawn, keeps the parse).
- **Consequences if applied:** ~150 ms off an interactive zsh startup and
  ~35–40 ms off bash, with completions still available on first TAB (later
  instead of eagerly). Cost: a cache directory and an invalidation rule to
  get right, and completion changes made by a tool upgrade become visible on
  the next refresh rather than immediately.
- **Applied (2026-11-18, same day):** `40_completion.{bash,zsh}` no longer eval
  a blob at startup. zsh writes `#compdef` files into
  `$XDG_DATA_HOME/zsh/site-functions/` (`_uv`, `_uvx`, `_kubectl`) before
  `compinit` runs, which autoloads them on first completion; bash writes blobs
  into `$XDG_CACHE_HOME/dotfiles/completions/` and registers
  `complete -F _df_lazy_comp <tool>`, a stub that sources the blob (which
  replaces its own registration with the real completer) and dispatches to it.
  The refresh is gated by `df_due` (DR-043: every 50 startups or 86400 s,
  overridable) and additionally forced when a tool binary is newer than its
  blob. `mise activate`, `brew shellenv` and `atuin init` stay eager — hooks
  and PATH, not completions. Measured after: interactive bash 106-114 ms →
  **51 ms** warm (108 ms on the one-in-50 refresh), interactive zsh 196 ms →
  **83 ms** warm (148 ms when refreshing); the zsh autoload state was verified
  (`functions[_uv]` is the unloaded `autoload -XU` stub, `_comps[uv]=_uv`), and
  the bash stub was verified to flip `complete -p uv` from `-F _df_lazy_comp`
  to the blob's own `-F _uv` on the first call.

- **Status note (2026-11-28, DR-058):** the run-guard half is gone, and so are
  the two cache paths above. bash now generates its blob on the first TAB
  instead of on a refresh, and both shells write into
  `$XDG_RUNTIME_DIR/dotfiles/completions/` (tmpfs, invalidated by tool mtime
  rather than by a clock). The lazy mechanisms themselves — `$fpath` +
  `compinit` for zsh, the self-replacing bash stub — are unchanged.

## DR-042 | Adopt an adapted spec-graph contract and a documentation gate | Accepted (applied) | 2026-11-18

- **Context:** the doc set (BRD / SRD / TDD / execution map / known-issues /
  decision log) is a set of hand-maintained views over one system, and every
  prune leaves the same debris: an inventory row for a deleted file, a citation
  to a record that moved, a path named in a requirement that no longer exists.
  DR-038's prune produced exactly that, and it was found by reading, not by a
  check. The owner's `agentcontainer` repository solves the same problem with a
  spec-graph standard plus a mechanical gate; this record is the assessment of
  whether to bring it here, and the answer: yes, reduced.
- **Decision:**
  1. **Adopt the mechanism, not the whole standard.** Every Markdown file here
     is a node with frontmatter (`id`, `type`, `status`, `title`, `parent`,
     `references`); five types (`index`, `goal-and-requirements`,
     `architecture-design`, `decision-log`, `working-list`) and the five
     lifecycle words. Contract in [docs/spec-standard.md](docs/spec-standard.md).
  2. **One gate, no new dependencies** — [docs/spec-check.mjs](docs/spec-check.mjs),
     node-only, exit 0/1/2, findings as `path[:line]: [code] sentence`, run as
     the last leg of `./lint.sh` (and fatal if node is missing, so the leg
     cannot silently disappear).
  3. **Repo-specific checks carry the value:** the component inventory vs the
     files that exist, every `DR-NNN` citation vs the log, the log's own record
     shape/numbering/status vocabulary, relative links and `#anchor`s, `§N`
     section citations, and "every document opens with what it is".
  4. **Dropped deliberately:** module/submodule nesting (this tree has no
     module folders), the vendored-spec and `.agents/` exemptions, `covers`,
     task specs, the archive rules, and the vendored writing guides.
- **Drift the first run found, all fixed here:** DR-027 was filed after DR-028
  and DR-032 after DR-033 (the log is append-only; both blocks moved), DR-033
  and DR-037 cited sections by prose name instead of path (now
  `docs/requirements.md` §2.1, `docs/system.md` §3/§7, `docs/design.md` §5),
  `docs/system.md` had lost the `70_history.sh` inventory row, and
  `docs/requirements.md` still named a file that DR-038 deleted.
- **Consequences:** doc drift now fails `./lint.sh` instead of surviving
  review, and the README became what DR-035 always claimed it was — an index
  with links, not a second copy of the install instructions. Cost: one more
  frontmatter block per document, node required for the lint leg, and a class of
  edits that previously passed silently now fail (by design). What the gate
  cannot judge — whether a `status` is honest, whether a claim is still true —
  stays reading work; `docs/known-issues.md` is where a reader records it.

## DR-043 | One shared helper lib and a run-guard (`df_due`) for throttled work | Accepted (applied) | 2026-11-18

- **Context:** the very first requirement of this review — "only run where
  running matters, but still run every N startups / every X time elapsed" — has
  no home in the current shape: the only throttle in the tree was the WSL2
  per-boot stamp, hand-rolled inline, and DR-041 needs the same decision in two
  shell-specific snippets. Two copies of a stateful guard would be the same
  divergence trap DR-038 catalogued.
- **Decision:** `lib/dotfiles.sh`, a POSIX/dash-clean helper sourced once by
  `src-dotfiles.sh` before the snippet loop (optional: every caller guards on
  the helper existing), exposing three functions: `df_startup` (count this
  interactive shell once per process), `df_due NAME [runs] [secs]`
  (0 = due now, 0 disables a leg) and `df_stamp NAME`. State is
  `$XDG_STATE_HOME/dotfiles/{startups,stamps/<name>}` holding
  `<startup-count> <epoch>`; defaults are `DOTFILES_RUN_EVERY=50` and
  `DOTFILES_RUN_AGE=86400`, overridable per call site. Time comes from
  builtins where they exist (zsh `EPOCHSECONDS` after `zmodload zsh/datetime`,
  bash `printf -v '%(%s)T'`), so the guard forks nothing; only a dash caller
  (the `/etc/profile.d` case, which never calls it) would need `date`.
- **Consequences:** one mechanism instead of one per caller, and the first user
  is the completion cache (DR-041). Cost: one small file write per interactive
  shell (the counter) — the only unconditional world write left in the startup
  path, kept deliberately because "every N" cannot be answered without a
  counter. It is called only by interactive, in-shell consumers, never by the
  non-interactive path. The guard is *not* for work that must self-heal (the
  REPL `mkdir` pre-check stays a `-d` test) and *not* for in-shell state
  (completions, hooks, PATH) — those must run every shell, which is NFR-7.
- **Status note (2026-11-18, same day):** the helper set was folded *into*
  `src-dotfiles.sh` instead of living in `lib/dotfiles.sh`. The entrypoint is
  copied verbatim onto four rc targets (DR-015) and `deploy.sh` copies nothing
  else (DR-016), so a separate library made the deployed copy depend on a file
  it does not install. Same functions, same semantics, one fewer resolution
  step; `lib/` no longer exists.

- **Status note (2026-11-28, DR-058):** the guard is deleted. Its only consumer
  was the completion cache, which now invalidates on tool mtime; the WSL2
  per-boot stamp (DR-038) was always its own implementation and stays. The
  question DR-038 left open — what else deserves throttling — is answered by
  the tree: nothing, and a future consumer should have to justify a counter
  rather than inherit one.

## DR-044 | atuin history loss under bash: diagnosed, and made visible | Accepted (applied) | 2026-11-18

- **Context:** bash was losing history entries at random, on a tree where the
  vendored bash-preexec is already gone (DR-037) and atuin ≥ 18.18 supplies its
  own. Diagnosed here against atuin 18.24.8 in a pty harness (`script -qec`)
  rather than by reading: the hooks themselves are installed correctly by this
  repo in every configuration tried — plain `atuin init`, the full chain,
  `mise activate` before or after `atuin init` — each recording 3–4 of 3–4
  commands. So the loss is *not* init ordering, and not mise/atuin hook
  interference.
- **Findings, both reproduced:**
  1. **A failing hook binary loses commands silently.** `__atuin_preexec` does
     `id=$(atuin history start --hook -- "$1" 2>/dev/null)`; when that fails,
     `ATUIN_HISTORY_ID` stays empty and `__atuin_precmd` returns early — the
     command is never recorded and nothing is printed. Reproduced by breaking
     the mise shim mid-session (`export MISE_DATA_DIR=/nonexistent`): three
     commands before, zero after, no message, shell otherwise healthy.
  2. **Init-time and hook-time resolution can disagree.** `atuin init` runs
     from the binary this repo's allowlist picked, but the generated hook calls
     bare `atuin` from `$PATH`. Reproduced with a second atuin earlier on
     `$PATH`: every entry went to that one's database (main DB delta 0), again
     silently. Inside this chain `mise activate` normally normalizes PATH
     toward mise's own copy, which is exactly why the failure looks random.
  3. **Our own `|| true` hid a third variant:** when the resolved binary could
     not run at init at all, the `eval` received an empty string — no hooks,
     no message.
- **Decision:** stop swallowing. `70_history.{bash,zsh}` now (a) run the init
  capturing its output and report a non-zero exit *or* an empty script, (b) after
  a successful init check that `atuin` resolves on `$PATH` and to the same tool
  (mise shim vs mise bin counts as the same tool; anything else warns), and
  (c) warn when atuin is on `$PATH` but in no allowlisted location (DR-016),
  because "hooks quietly off" looks identical to "history randomly lost".
  Zero forks: `command -v` and `case` are builtins.
- **Consequences:** a failure costs one stderr line at login instead of months
  of silent loss. Not fixed, by construction: finding 2 can only be closed by
  making the hook call a stable absolute path — a wrapper directory on `PATH`
  (a PATH-policy change, DR-014/DR-033) or an atuin-side fix — and finding 1
  cannot be fixed from here at all, since the hook discards its own stderr.
- **Side note:** the DR-016 auto-provision (`mise use -g atuin`) writes
  `~/.config/mise/config.toml` from a *login shell*. Deliberate, but it is a
  tool-config mutation outside `deploy.sh`, which NFR-5's spirit dislikes.

## DR-045 | `mise activate` profiled: the cost is its inline `hook-env`, not parsing | Accepted (applied, opt-in) | 2026-11-18

- **Context:** after DR-041 the eager remainder of an interactive start was
  dominated by `mise activate` (29 ms bash / 34 ms zsh, measured inside the
  chain). Question asked: can it be profiled? Yes — by splitting the spawn from
  the eval and by comparing its own flags.
- **Method and findings** (bash 5.2, mise 2026.11.9, baseline `bash -ic true`
  3–4 ms):

  | variant | cost |
  |---|---|
  | `mise activate bash` (spawn only, output discarded) | 8–9 ms |
  | eval of the emitted blob from a file (no spawn) | 22–27 ms |
  | spawn + eval — what the chain does | 30–32 ms |
  | `--no-hook-env` | 12–13 ms |
  | `--shims` (blob = one `export PATH` line) | 10–11 ms |
  | `mise hook-env` alone | 15–17 ms |

  The blob is identical in both bash modes except one line
  (`__MISE_HOOK_ENABLED=1` vs `0`), and that line makes the *eval itself* call
  `mise hook-env … --reason precmd` (lines 104/116 of the emitted script) — the
  same call the prompt runs before **every** command. So of the ~27 ms net:
  ~5 ms spawn, ~5 ms parsing 201 lines, **~16 ms an inline hook-env**. zsh has
  the same shape (28 ms net: 9 ms spawn, a 77–121 line blob).
- **Decision:** keep hook mode as the default — per-directory tool switching is
  the reason mise is here — and add `DOTFILES_MISE_SHIMS=1`, which asks
  `mise activate <shell> --shims` instead: ~20 ms off startup in bash (56 → 37
  ms with atuin excluded) and ~16 ms off *every prompt*. Tool resolution is
  unaffected because `80_path.sh` already puts mise's shims on PATH.
- **Also measured and rejected:** caching the `atuin init <shell>` blob behind
  the run-guard, the way DR-041 caches completions. Its blob is 1468 lines /
  62 KB and must be *executed* every shell (hooks + `ATUIN_SESSION`), so
  sourcing a cached copy saves only the 6 ms spawn and keeps the ~30 ms parse.
  Not applied: completions could be deferred because a completer body is only
  needed at TAB time; history hooks are needed at every prompt.
- **Consequences:** with atuin installed, a warm interactive bash start is
  ~120 ms (~100 ms in shims mode) and zsh ~150 ms (~144 ms); atuin's own init
  is ~40 ms of that and mise's hook ~30 ms. That is the floor for this design
  without dropping features, and it is now recorded rather than guessed.

## DR-046 | Two tmux profiles owned by user units, driven by one repo-owned command | Accepted (applied) | 2026-11-22

- **Context:** `KillUserProcesses=true` puts terminal-launched tmux in the
  session scope logind kills at logout. `systemd-run --scope --user` gets a
  process out of that scope, but only lingering keeps `user@.service` alive
  after the last logout. Starting the servers from `profile.d/` would put
  world-state work in every shell of the execution map's shapes 1–5 and give
  no boot-time trigger after a logout; aliases would bury the same mechanism
  in each interactive shell.
- **Decision:** keep two servers — `fgtmux`/`main` for interactive work and
  `bgtmux`/`jobs` for maintenance windows — as `Type=oneshot` +
  `RemainAfterExit=yes` user services, so the daemonised server and every pane
  it forks stay in the unit's cgroup. `config/systemd/user/tmux-fg.service`,
  `tmux-bg.service`, `tmux-upkeep.service` and `tmux-upkeep.timer` are
  versioned here and copied by `deploy.sh` only when tmux and a user bus
  exist; `loginctl enable-linger` stays a prerequisite outside the repo.
  `bin/tmux-profiles` is the only interface (`start`, `stop`, `status`, `fg`,
  `bg`, `upkeep`), falling back to direct tmux where there is no systemd;
  `80_path.sh` puts the repo's `bin/` on PATH so it is a command, not an
  alias. Upkeep kills maintenance windows older than a day except
  `keepalive`, and deletes bgterm logs older than a week.
- **Consequences:** both servers exist before login after boot and survive
  logout; stopping a unit kills its whole tree. Shell startup pays one
  versioned PATH entry and no world-state write. `deploy.sh` gains a third
  copy class, amending DR-016's invariant the way DR-036 did for Termux
  tasks. The upkeep unit hard-codes `%h/dotfiles/bin/...`, so a relocated
  checkout needs that unit edited; non-systemd hosts run the same command by
  hand.
- **Status note (2026-11-22, DR-047):** the units supervise a foreground
  loop instead of exiting after spawn, so a dead server is restarted; the
  attach commands are now `bin/fgtmux` and `bin/bgtmux`, which warn when
  lingering is off.

## DR-047 | Supervised tmux services and linger-aware attach commands | Accepted (applied) | 2026-11-22

- **Context:** DR-046's `Type=oneshot` + `RemainAfterExit` units keep the
  server's cgroup but cannot supervise it: the tracked process is the short
  launcher, which exits cleanly, so `Restart=` never fires when the tmux
  server dies. Attaching also hid a prerequisite: with lingering off the
  user manager is stopped at the last logout and both servers go with it,
  even though the attach itself succeeds.
- **Decision:** each profile unit is now `Type=simple` with
  `Restart=on-failure` and `RestartSec=5s`, running
  `tmux-profiles service fg|bg`. That command creates the session if needed
  and keeps a foreground loop alive while it exists; when the server or the
  session dies, the loop exits non-zero and systemd recreates it. Detection
  lags by one five-second poll. `bin/fgtmux` and `bin/bgtmux` replace aliases:
  they warn on stderr when `loginctl show-user -p Linger` says `no`, then
  delegate to `tmux-profiles fg`/`bg`. Hosts without `loginctl` (Termux) stay
  silent.
- **Consequences:** an interrupted or crashed server comes back on its own;
  `systemctl --user stop` still wins because systemd does not restart a
  service it is stopping. The warning is informational — nothing enables
  lingering from a shell, and the units remain inert without it after the
  last logout.
- **Status note (2026-11-22, corrected 2026-11-23):** the wrappers and the
  `fg`/`bg` paths distinguish attach options from tmux commands. With no argv
  or a leading attach flag such as `-c`, `-d` or `-r`, they start the profile
  and attach to its session; with a command word they run it on the profile's
  socket (`bgtmux source-file ~/.config/tmux/tmux.conf` is `tmux -L bgtmux
  source-file ...`), without an implicit `attach`.

## DR-048 | A versioned tmux config refreshes the session environment on attach | Accepted (applied) | 2026-11-22

- **Context:** both servers are created by systemd before a graphical or SSH
  client exists, so their global environment lacks `DISPLAY`,
  `WAYLAND_DISPLAY`, `XAUTHORITY`, `DBUS_SESSION_BUS_ADDRESS` and
  `SSH_AUTH_SOCK`. The attach commands forwarded argv (DR-047) but did
  nothing about that environment; tmux only copies variables listed in
  `update-environment` from the attaching client into the session
  environment.
- **Decision:** `config/tmux/tmux.conf` sets that list, and every server
  creation in `tmux-profiles` passes it with `tmux -f`. Being a server config,
  it is read once when the server starts — including after a DR-047 restart —
  with no per-attach call and no race against a just-started unit.
- **Consequences:** attaching refreshes the session environment; windows and
  panes created after the attach inherit it. Processes in panes that already
  exist keep their original environment — tmux does not rewrite a running
  process's env, so a boot-time pane still needs a fresh shell or an explicit
  `tmux set-environment` plus restart to see a newly available display.
  The dedicated sockets mean this config replaces, rather than merges with,
  any personal `~/.tmux.conf` for these two profiles.

## DR-049 | A resource-constrained DAG replaces `wait` barriers in upkeep | Accepted (applied) | 2026-11-22

- **Context:** `-upkeep-everything.sh` used two global `wait` barriers, while
  several of its children spawned their own concurrency. Exit statuses were
  swallowed by the trailing `sleep 29`, and there was no way to say "one disk
  job, two network jobs at a time" or to separate a tool's download phase
  from its disk phase.
- **Decision:** `config/upkeep/jobs.json` declares leaf jobs with dependencies,
  resource demands, timeouts and retries. `bin/upkeep-everything-2.py` sorts
  the graph, starts a ready job only when every resource token is free, and
  releases tokens when `bin/upkeep-run-one` writes its `.done` file. Each job
  is a `bgtmux` window when that profile is available, otherwise a local
  subprocess; `plan`, `run NAME`, `--local`, `--hold` and `--retry-delay` cover
  inspection, selection and testing. `rpm-ostree` is split into
  `update --download-only` (net) → `update --cache-only` (disk) → cleanup;
  Homebrew into update → upgrade → clean; flatpak into per-scope update →
  clean; each Termux host into `pkg autoclean` → `pkg update -y` →
  `pkg upgrade --assume-yes`; each Oracle host into services → swap → dnf →
  reapply → network → containers via `bin/oracle-step`. The old scripts stay
  in the checkout as rollback material.
- **Consequences:** concurrency is a property of declared resources, not of
  shell shape; a failure skips its descendants instead of being hidden by a
  `wait`, and retries/timeouts are explicit. The manifest is trusted input
  executed through `sh -c`. Resource tokens are local to one allocator run —
  two concurrent `upkeep-everything-2.py` invocations do not coordinate; a
  follow-up can add a run-level lock if that becomes a problem.
- **Status note (2026-11-22):** capacities retuned — only the four host
  tokens stay at 1; `disk`, `net` and `extdisk` are 2. The `podman-build` leaf
  is now `podman-pull` → `podman-build`, followed by the `extdisk` chain
  `syncthing` → `transmission`. Remote Termux and Oracle jobs no longer claim
  local `net` or `remote-disk`: their per-host token is the only constraint.
  The two fast VPN steps (`warp-off`, `globalping-stop`) declare no resources.
- **Status note (2026-11-23, DR-051):** the string commands, local host aliases
  and immediate retry policy described here are superseded by DR-051. The DAG
  with weighted resource tokens remains the scheduler model.

## DR-050 | Trust mise install-tree atuin binaries as well as shims | Accepted (applied) | 2026-11-22

- **Context:** an interactive shell reported "atuin is on `$PATH` but in no
  allowlisted location — history hooks are off". `command -v atuin` resolved
  to `~/.local/share/mise/installs/atuin/latest/atuin-<target>/atuin`: mise's
  hook-env can put a standalone tool's install directory on `$PATH` without
  creating a shim. DR-016's allowlist only named shims, brew, Termux and
  `/usr/bin`, so the loop skipped every candidate and silently disabled the
  history hooks.
- **Decision:** both `70_history.{bash,zsh}` add globbed candidates under the
  XDG/user and system mise install roots, after the shim slots and before
  brew. They pass the same `--version` smoke test; there is still no bare
  `command -v atuin` discovery. The generated hooks keep calling bare `atuin`,
  which on these hosts resolves to the same mise path, so the existing
  init-vs-hook comparison stays quiet.
- **Consequences:** history hooks install for mise-managed standalone atuin
  builds. If several builds exist under one root, the first glob match wins;
  the version-pinned shim slots still take precedence. Nothing outside the
  two trusted mise roots is newly trusted.
- **Status note (2026-11-22):** zsh expands unmatched globs with an error by
  default, so the install-tree patterns in `70_history.zsh` carry the `(N)`
  glob qualifier — a missing tree contributes no candidate instead of
  breaking the shell startup.

## DR-051 | The upkeep allocator gets structured jobs, explicit hosts and FIFO retries | Accepted (applied) | 2026-11-23

- **Context:** DR-049 replaced the shell's `wait` barriers with a DAG, but its
  manifest still stored whole commands as shell strings, used local aliases
  such as `host:moto` next to commands naming `_moto_x4._termux`, and retried a
  failed job before other jobs waiting on the same resources. A failed parent
  with a pending child could also make the scheduler report a false deadlock
  before the retry delay elapsed. The Oracle split was half-done: the new jobs
  called `bin/oracle-step`, while the monolith stayed live in the old script.
  The pane hold was recorded before the hold finished, and the marker
  directory lived on persistent state with no cleanup on the stuck path.
- **Decision:** `config/upkeep/jobs.json` now declares `argv` arrays, never
  shell command strings. String fields use a tiny substitution language:
  `${NAME}` from a fixed env/builtin map, `$$` for a literal dollar, and a hard
  error for any other `$`. A bare `~` is an ordinary character. Entries may
  carry `hosts: [...]`, which fans the entry out into one concrete job per
  full SSH host; `${host}` is expanded in `name` and `after` so each host keeps
  its own chain. `host:` tokens are derived from the full SSH host, not from a
  second alias vocabulary. Resources are weighted (`{"extdisk": 2}`);
  `transmission` has no dependency and consumes both `extdisk` tokens while it
  starts. Failures release their tokens, receive a new FIFO ticket plus a
  short retry delay, and are considered only after jobs already queued on
  their resources; descendants are skipped only after retries are exhausted.
  Jobs with `host` are executed by the updater itself via `ssh -o BatchMode=yes
  -- <host> <shlex.join(argv)>`; jobs with `script` pipe a local POSIX script
  to `ssh <host> sh -s -- ...`. Composite Oracle steps live in
  `bin/upkeep-remote/`, the one local composite build lives in
  `bin/upkeep-local/`, and neither `bin/oracle-step` nor the old monolith is
  part of the new flow. Port 3322 setup is deprecated and is not carried over.
  Run markers move to `$XDG_RUNTIME_DIR/bgterm/run-*` with a state-home
  fallback; tmux panes are tracked by window ID, not by truncated name.
- **Consequences:** the manifest is data, not a shell program; quoting and
  word-splitting problems disappear, and `plan` can validate every reference
  before anything starts. Full SSH targets in the manifest must match
  `~/.ssh/config`. `~` in a path is literal — use `${HOME}` when home is
  meant. Retries can no longer starve ready jobs or falsely deadlock a graph.
  Local globalping-probe needs interactive sudo, so `warp-up`/`warp-down` stay
  manual helpers: automatic `warp-off` only disconnects, the old
  `globalping-stop` leaf is gone from the DAG, and neither gates transmission
  or syncthing. The old scripts remain as rollback material and
  keep their existing noise until removed.
- **Status note (2026-11-23):** journald gives a bounded per-UID user journal
  (`Storage=volatile` plus `RuntimeMaxUse` for a RAM ring) and a per-unit
  *view* via `journalctl --user -u`, but no per-user-unit storage buffer;
  `LogNamespace=` is system-manager-only. Moving jobs to transient
  `systemd-run --user` units with journal-follow panes remains an attractive
  follow-up, but it needs host-level journald policy and is not applied here.
- **Status note (2026-11-23, DR-052):** the systemd executor and journal
  follower are now applied. The marker runner is a fallback, and scripts are
  embedded with `sh -c` rather than piped to `sh -s`.

## DR-052 | Transient user units and journal followers become composable modules | Accepted (applied) | 2026-11-23

- **Context:** DR-051 left the systemd migration deferred: journald gives a
  bounded per-UID journal and a per-unit *view*, but no per-user-unit storage
  buffer (`LogNamespace=` is system-manager-only). The allocator still had one
  monolithic path, and `bin/upkeep-run-one` parsed its own options by hand.
  Piping a script to `ssh host sh -s` also needed `systemd-run --pipe`,
  which would take the service's stdout away from the journal.
- **Decision:** command construction moves to `bin/upkeep_cmd.py`, shared by
  both executors; `bin/upkeep_systemd_exec.py` runs one prepared argv as a
  transient user unit with `--collect --wait`, `RuntimeMaxSec`, session
  env passthrough and propagated exit status; `bin/upkeep_journal_follow.py`
  follows `journalctl --user -u UNIT --follow --no-tail` and exits shortly
  after the unit goes inactive. The allocator composes the two when a user bus
  exists: journal logs replace `.done`, and a tmux pane is only a follower —
  it never owns the unit. Without systemd, `--local` and the marker runner
  remain. Scripts are embedded as POSIX shell bodies via `sh -c` rather than
  piped over stdin, so journal capture stays intact. `upkeep-run-one` now
  uses `argparse` with options before STATE/JOB and `--` before ARGV.
- **Consequences:** each run gets unique unit names containing the run id and
  attempt; retries and fan-out no longer mix logs. Journal access is
  `journalctl --user -u upkeep-...`; the previous log/.done run directory
  is only used by the fallback. The follower's short settle grace exists to
  drain the last journal lines, not to hold a finished job open. The per-user
  journal is still one bounded ring, not a per-unit buffer.
- **Status note (2026-11-23):** DR-051's "pipe a local POSIX script to
  `sh -s`" wording is superseded by the embedded `sh -c` transport above;
  the manifest stays shell-free either way.

## DR-053 | All four systemd/tmux backend states are first-class | Accepted (applied) | 2026-11-23

- **Context:** DR-052 covered systemd with an optional journal-follow pane,
  but the remaining fallback still ran local subprocesses in parallel with
  their output discarded. That missed the tmux-only state (GUI terminal panes
  are the observability) and the no-service state (the current terminal is the
  only observability). The manifest also still asked jobs to spell out empty
  `after`, empty `resources` and repeated identical `timeout`/`retries`.
- **Decision:** the allocator picks one of four composed backends:
  systemd+tmux (transient units plus journal-follow panes), systemd only
  (journal logs, no pane), tmux only (marker runner in 30-second panes), and
  neither (serial execution in the current terminal). `--local` forces the
  last state. Console mode starts one job at a time regardless of tokens and
  inherits stdout/stderr; it has no hold and no marker file. The manifest gets
  a top-level `defaults` object with `timeout` and `retries`; `after`,
  `resources`, `timeout` and `retries` may be omitted per job.
- **Consequences:** the same DAG and command shape works on every host, with
  observability degrading predictably instead of disappearing into
  `/dev/null`. The tmux-only fallback keeps the old pane hold; console mode
  trades concurrency for direct visibility. Shorter manifests state only what
  differs from the defaults. Unknown default keys and invalid values are
  manifest errors at `plan` time.
## DR-054 | The pool is named `quadro-negro`; `unraid` only in the `X-at-home` meme | Accepted (applied) | 2026-11-25

- **Context:** the declarative pool work named units, jobs and paths with
  `unraid` unqualified (`unraid-pool.target`, `config/upkeep/unraid.json`,
  `/var/mnt/unraid`). That reads as a claim that this host runs an Unraid
  array, which it is not: one Btrfs filesystem over LUKS members on mismatched
  transports is a worse, partly non-functional version of an array. The only
  place that claim is a joke is the repository name `~/unraid-at-home`, where
  `X-at-home` already says "strictly worse and not really X".
- **Decision:** component names use `quadro-negro` — "the persistence board":
  persistent, not necessarily hot or fast, not necessarily all writable,
  intended to be correct rather than guaranteed error-free. `unraid-at-home`
  stays as the repository name and as a literal path; bare `unraid` is not used
  for a unit, job, mount point, spec id or document name.
- **Consequences:** `config/quadro-negro/`, `config/upkeep/quadro-negro.json`,
  the `quadro-negro-*` jobs, `/var/mnt/quadro-negro`, and the three research
  notes with their ids all move in one step; the examples stay uninstalled, so
  the rename is a documentation change. The meme keeps working where it
  belongs, and a future component cannot inherit the product name by accident.
- **Status note (2026-11-25):** the spelling is **`quadronegro`**, no hyphen.
  The hyphenated form breaks every path-derived unit name — systemd escapes
  `-` as `\x2d` in unit names, so `/var/mnt/quadro-negro` is
  `var-mnt-quadro\x2dnegro.mount`: the pool target referenced a unit that does
  not exist and the fstab drop-in directory was never read. The decision above
  stands (component name, meme reserved for the repository); the token is
  `quadronegro`, the mount point `/var/mnt/quadronegro`, and any future name
  must stay hyphen-free for the same reason. Verify with
  `systemd-escape -p --suffix=mount <path>` before naming a mount unit in a
  unit file.

## DR-055 | Idmapped views are root-owned and map subids onto the usable ranges | Proposed | 2026-11-26

- **Context:** the transmission workload runs the image's `transmission-daemon`
  as uid 0. Under rootless Podman that uid is the caller's subuid block, so the
  bytes it writes are owned by an id with no passwd entry, are unreadable to the
  host identities that also touch the pool, and `:U` re-chowns the whole volume
  on every start to paper over it. Idmapped mounts are the purpose-built fix —
  one stored owner, a different owner per view — but Podman documents `idmap`
  as rootful-only, and `mount_setattr(2)` needs `CAP_SYS_ADMIN` in the user
  namespace that owns the filesystem's superblock, which for the Btrfs pool is
  the initial namespace. Neither a rootless runtime nor an
  `unshare -mr --keep-caps` shell can create the view.
- **Decision:** idmapped mounts are adopted as a **root-owned view layer**,
  never as a rootless container feature. The system manager creates a bind
  mount and attaches a uid/gid map that names the workload's unprivileged block
  from `/etc/subuid`/`/etc/subgid` and translates it onto the usable host ids —
  1000 for the system identity, 2000 for the adb/shell user, 10200 for the
  workload itself — so consumers of the view see ordinary ids and no
  `podman unshare` is involved. Views live where the system manager owns them
  (`/var/mnt/quadronegro/views/<name>/` on the pool). The identity layer stays
  what [multi-uid access](docs/research/multi-uid-data-access.md) already
  recommends: one real host uid per workload plus `UserNS=keep-id`, and an
  image that can be de-rooted is de-rooted rather than given a view. This
  record therefore adds no `idmap` option to `config/quadlet/*.container` and
  leaves `bin/-start-transmission.sh` as it is.
- **Consequences:** the data keeps one stored owner, and the view is a
  presentation — backup, quota, audit and any reader outside the mount still
  see the subuid block. A view is fixed at creation (an idmap cannot be
  changed, and cannot be stacked on an already idmapped mount), so it is
  recreated rather than edited, and it names `/etc/subuid`: change the block
  and the view silently maps the wrong ids, which is why `stat -c '%u:%g'` on
  both sides of the mount is the assertion to keep. The map changes ownership,
  not mode — write access still needs the workload's umask, a setgid directory
  or a default ACL. Hosts that create views need kernel ≥ 5.12 (5.15 for Btrfs)
  and util-linux ≥ 2.39 for `X-mount.idmap` (≥ 2.40 for `mount --map-users`).
  SELinux is untouched: one label per view, `:Z` still wrong, `:ro,z` still the
  shared-media rule. A network filesystem cannot be given a local view; its
  uid translation belongs to NFSv4 or SMB.
- **Untested:** no host has created a view yet. The argument order is
  documented as `id-type:id-mount:id-host:id-range` but reported mirrored on
  2.42.3 (util-linux#4608), so the first adopter records the order that worked
  together with the `stat` output. The agent workspace is itself a rootless
  Podman user namespace, where `chown` to an unmapped id and the idmapped bind
  both fail, so the test cannot run from here.

## DR-056 | Every workload launcher applies a Landlock domain and fails closed | Proposed | 2026-11-26

- **Context:** the host enables `landlock` at boot (ABI 11, measured from inside
  a rootless container), SELinux targeted policy leaves `deck`'s own session
  `unconfined_t`, and none of the root-managed hooks fit the workload path:
  Quadlet has no Landlock setting, systemd has none either, and the BPF-LSM
  `RestrictFileSystems=` allow-lists filesystem *types*, not paths. Landlock is
  the only per-workload containment that needs no root, no policy and no
  module, that a container can apply for itself, and that cannot be removed
  from inside — not even as uid 0 in its own user namespace. What decides
  whether it is worth anything is the failure mode. The kernel keeps the three
  states apart and checks initialisation *before* the ABI probe
  (`security/landlock/syscalls.c`): `ENOSYS` when built without
  `CONFIG_SECURITY_LANDLOCK`, `EOPNOTSUPP` when built but absent from
  `CONFIG_LSM`/`lsm=` — so even the version query fails — and an ABI number
  otherwise, with `EINVAL` for rights the ABI does not know. Nothing in the
  kernel requires that a domain exist, and neither audit records nor
  tracepoints can report the *absence* of one: a launcher that swallows the
  error produces a workload that looks confined and is not.
- **Decision:** every workload launcher applies one Landlock ruleset before
  `exec`, and "cannot apply" is a startup failure, not a warning: `ENOSYS`,
  `EOPNOTSUPP` and an ABI older than the rights used are all errors, each
  reported by name with its fix (build `CONFIG_SECURITY_LANDLOCK=y`; prepend
  `landlock,` to `CONFIG_LSM` or to `lsm=`). Handled rights are masked to the
  probed ABI, never assumed. The ruleset handles the whole filesystem surface
  and grants only the workload's own state directory, its view, and the media
  it must read; TCP bind/connect only for the ports it serves or uses; unix
  socket connect only for the sockets it needs, never the session bus by
  default; signals scoped; device `ioctl` only where required. Capability and
  namespace restriction are not claimed, because they are ABI 12 and absent
  from this 7.3 kernel. The domain wraps the workload process — a unit
  `ExecStart=` prefix or the container entrypoint — and never `podman`/`runc`,
  because sandboxed threads may not call `mount(2)` or `pivot_root(2)`.
- **Consequences:** a host that drops `landlock` from `lsm=` now fails its
  workloads visibly instead of silently relaxing them; the failure is the
  feature. The domain costs nothing at start-up and stacks under SELinux MCS
  and the `bpf` LSM, and it is inherited by the whole process tree, so the
  workload's own children cannot shed it. The cost is a per-workload allowlist
  that will be wrong the first time: each unit therefore carries a start-up
  self-test (an access that must be denied, checked before the real work
  starts) and one deliberate denial recorded at install time, because absence
  of audit records is not evidence of a domain and `LANDLOCK_ADD_RULE_QUIET`
  (ABI 10) can hide a real one. `auditd` being enabled and its backlog not
  full is a prerequisite for trusting the record stream at all.
- **Untested:** no launcher exists yet. The ABI 11 probe and the errno
  behaviour were measured in this workspace, but the wrapper is still an open
  choice (`landlock-restrict`, `landrun`, or a small helper around the
  `landlock_create_ruleset`/`add_rule`/`restrict_self` calls the kernel
  documents), and applying a domain to `podman` itself is explicitly out of
  scope. Do not read this record as a claim that any workload is confined
  today.

## DR-057 | Storage core: gocryptfs wire format, straight copies, degraded domains, S3 facade | Proposed | 2026-11-28

- **Context:** the storage research had converged on a gocryptfs-shaped crypto
  layer but still carried two incompatible object formats, per-copy nonces
  justified by anti-dedupe, HA-style failure domains, a SQLar metadata record,
  and an rclone-backend facade. The pool is one host with a Btrfs filesystem,
  not a set of independent Garage nodes.
- **Decision:** the crypto layer is gocryptfs wire-compatible: 18-byte header,
  4 KiB blocks with stored per-block nonces, AAD binding block number and file
  id, a volume-level cipher, and the gocryptfs name transform. Version, Merkle
  root, signature and policy live in a sidecar manifest. Durability takes
  opaque bytes, makes straight verified copies counted by distinct declared
  domain, and uses Garage-style primary/secondary rebalance: keep surplus
  copies, delete only after the destination is acked and named, and let the
  scrub own too few, too many and unbalanced. Domains are S3-compatible
  endpoints: one per single-disk device, or per-disk for direct sync plus a
  combined endpoint for consumers, as two separate S3 services: an internal
  sync/repair service for peers and an external consumer service for workloads.
  The current Btrfs pool stays as-is and is slowly drained into the new schema;
  the Btrfs drain mechanics are out of scope. Separated hosts are being
  provisioned but do not exist yet. Independence is graded by an operator tag
  rule: shared tags between selected `data_dir`s multiply each locator by
  `0.75 ^ shared_tag_count`, so two disks in one hub count 1.5 effective
  copies, not 2. Production expects that 1.5 tier today; fake `data_dir`s on
  lesser devices are for tests and are tagged `test`. This is a permanently
  degraded Garage: a single device loss must not lose data when K >= 2;
  `-single` and `-ack1` are the explicit exceptions; host loss is not covered.
  Metadata, if
  enabled, is a composefs-shaped object committed through the same ack barrier,
  deliberately slow, with POSIX metadata compatibility intentionally
  discouraged. The facade is S3 over durability, with rclone as the mature
  client; `rclone serve s3` is Experimental, so the small SigV4 subset is ours.
- **Consequences:** the K-of-N engine and scrub become the first build target;
  crypto, archive and metadata can be bolted on later only if the manifest
  already reserves version, root, signature, domain, endpoint, medium,
  weight/effective count, digest, parity, ack, complete, surplus and epoch
  fields. `effective_target` may be declared below `copies`; 1.5 is a degraded
  tier, not `-c2`. No HA is claimed. Two directories in the current Btrfs pool
  are one domain, and reaching 2.0 effective copies needs a provisioned host
  or remote provider.
- **Untested:** no daemon, scrub, domain map or facade exists. The gocryptfs
  format, PAR2 limits, Garage rebalance behaviour, composefs shape and rclone
  command statuses were checked against upstream sources; no host was queried.

## DR-058 | Tool discovery moves into the entrypoint; completions generate on demand into a tmpfs | Accepted (applied) | 2026-11-28

- **Context:** DR-043's run-guard was built for throttled *world* work, and by
  2026-11-28 its only consumer was the completion cache. It cost 80 lines of
  POSIX in the entrypoint, a state directory (`startups`, `stamps/*`), a
  counter write on every interactive shell and a `df_due` call in both
  completion snippets — to skip about 2.4 ms of work nothing else wanted.
  Separately, both completion snippets carried the same 44-line allowlist
  cascade (`mise`/`uv`/`uvx`/`kubectl`/`atuin`): two copies of one
  discovery rule, and the artifacts they wrote lived under `$XDG_CACHE_HOME`
  and `$XDG_DATA_HOME` — persistent, so a stale or half-written blob outlived
  the conditions that produced it.
- **Decision:**
  1. **Delete the run-guard.** `df_startup`/`df_due`/`df_stamp` and
     `$XDG_STATE_HOME/dotfiles/{startups,stamps}` are gone. The one stamp that
     survives is the WSL2 per-boot one (DR-038), which a boot id already
     answers. If a future consumer needs "every N startups", it can bring its
     own twenty lines and its own justification.
  2. **One discovery authority.** `src-dotfiles.sh` defines `_dotfiles_mise`
     and `_dotfiles_tool NAME`: the allowlist probe, in POSIX, once. Snippets
     call them instead of re-probing, and `_dotfiles_tool` stays defined
     because the TAB-time stub calls it long after startup. A mise-shim
     candidate is still gated on mise being resolvable (DR-026, DR-034); the
     gate now asks `_dotfiles_mise` rather than caching a resolved path in a
     variable a third file has to know about (DR-044's stale-path failure).
  3. **Generate on demand, into tmpfs.** bash registers
     `complete -F _df_lazy_comp` for the three tools and generates the blob on
     the TAB that needs it. zsh writes `#compdef` files into the same
     directory, because `compinit` scans `$fpath` at startup and cannot be
     taught to wait. The directory is `$XDG_RUNTIME_DIR/dotfiles/completions`
     (`$XDG_STATE_HOME` when the runtime dir is unset), overridable with
     `DOTFILES_COMPLETION_DIR`. An artifact is invalidated by the tool binary
     (`-nt`), never by a clock, and a `$$`-suffixed temp name is renamed into
     place, so a half-written blob is never read.
- **Consequences:** measured in this tree, `bash -ic` sourcing the entrypoint,
  best of 20: shell start **29.0 ms → 26.5 ms**; the first TAB on `uv` pays
  **+24.6 ms** (483 KB blob) and the next one reuses it; three builtins register
  the stubs and nothing is generated at start. The entrypoint gained the
  helpers and lost the guard (149 → 124 lines), and both completion snippets
  lost the cascade (175 → 107 bash, 144 → 78 zsh). Cost: the first
  `uv`/`uvx`/`kubectl` TAB after a login pays the generation (~25 / ~20 /
  ~15 ms), and zsh pays it at startup for a missing or stale file.
  `bin/tmux-profiles` was rewritten in the same pass — one `load_profile`,
  one `ensure_session`, one cached `has_systemd` answer: `status` 2.2 ms →
  1.1 ms on a host with no tmux server, no behaviour change.
- **Untested:** zsh was not installed in the verification environment, so
  `./lint.sh` skipped its `zsh -n` leg; the zsh snippet was proxy-parsed with
  `bash -n` and its `compinit` contract is unchanged from DR-041, but the
  runtime-dir write path under zsh was not exercised.
