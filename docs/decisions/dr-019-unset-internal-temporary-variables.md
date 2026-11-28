---
id: dr-019
type: decision-log
status: active
title: "DR-019 — Unset internal/temporary variables to avoid leaking into the shell"
parent: index
decided: "2026-07"
---

# DR-019 — Unset internal/temporary variables to avoid leaking into the shell

**Status:** Accepted (applied) · **Decided:** 2026-07.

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
