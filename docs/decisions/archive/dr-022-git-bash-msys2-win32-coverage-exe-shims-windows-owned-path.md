---
id: dr-022
type: decision-log
status: deprecated
title: "DR-022 (superseded) — Git Bash / MSYS2 (Win32) coverage: `.exe` shims, Windows-owned PATH"
parent: index
decided: "2026-07"
references: [dr-001, dr-002, dr-014, dr-020, dr-028, dr-038]
---

# DR-022 — Git Bash / MSYS2 (Win32) coverage: `.exe` shims, Windows-owned PATH

**Status:** Withdrawn (DR-038) · **Decided:** 2026-07. Superseded by [DR-038](../dr-038-prune-native-windows-support.md); this record is kept as history.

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
