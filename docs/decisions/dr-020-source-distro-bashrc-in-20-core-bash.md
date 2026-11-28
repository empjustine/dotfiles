---
id: dr-020
type: decision-log
status: active
title: "DR-020 — Source distro/system bashrc in `20_core.bash`"
parent: index
decided: "2026-07"
references: [dr-004, dr-015, dr-018]
---

# DR-020 — Source distro/system bashrc in `20_core.bash`

**Status:** Accepted · **Decided:** 2026-07.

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
