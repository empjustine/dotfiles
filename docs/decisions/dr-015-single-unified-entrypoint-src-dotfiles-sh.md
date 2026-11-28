---
id: dr-015
type: decision-log
status: active
title: "DR-015 — Single unified entrypoint `src-dotfiles.sh`"
parent: index
decided: "2026-07"
references: [dr-002]
---

# DR-015 — Single unified entrypoint `src-dotfiles.sh`

**Status:** Accepted (applied) · **Decided:** 2026-07.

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
