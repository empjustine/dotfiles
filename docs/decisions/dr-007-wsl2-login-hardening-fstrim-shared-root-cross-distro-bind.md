---
id: dr-007
type: decision-log
status: active
title: "DR-007 — WSL2 login hardening: fstrim, shared root, cross-distro bind, keyring"
parent: index
decided: "2025-07-08"
references: [dr-038]
---

# DR-007 — WSL2 login hardening: fstrim, shared root, cross-distro bind, keyring

**Status:** Accepted (hardening, applied) · **Decided:** 2025-07-08.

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

## Amendments

- **2026-11-18, DR-038.** All privileged steps now share ONE
  per-boot stamp (`.dotfiles-wsl-<boot_id>-<uid>`), which subsumes the
  fstrim-only stamp; the interactive gate is the canonical `case "$-"` test
  (not `$PS1`) and also covers the keyring.

