---
id: dr-002
type: decision-log
status: active
title: "DR-002 — Three extensions: `.sh` / `.bash` / `.zsh`"
parent: index
decided: "2025-04-22"
---

# DR-002 — Three extensions: `.sh` / `.bash` / `.zsh`

**Status:** Accepted · **Decided:** 2025-04-22.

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
